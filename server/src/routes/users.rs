use crate::auth::{self, Admin, CurrentUser};
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, State};
use axum::http::StatusCode;
use serde::{Deserialize, Serialize};
use sqlx::SqlitePool;

#[derive(Serialize, sqlx::FromRow)]
pub struct User {
    id: i64,
    username: String,
    display_name: String,
    is_admin: bool,
    can_change_password: bool,
    created_at: i64,
}

async fn load(db: &SqlitePool, id: i64) -> ApiResult<User> {
    sqlx::query_as(
        "SELECT id, username, display_name, is_admin, can_change_password, created_at FROM users WHERE id = ?",
    )
    .bind(id)
    .fetch_optional(db)
    .await?
    .ok_or(ApiError::not_found("user_not_found"))
}

#[derive(Deserialize)]
pub struct ProfileInput {
    display_name: Option<String>,
}

/// Eigenen Anzeigenamen ändern
pub async fn update_me(
    State(state): State<AppState>,
    user: CurrentUser,
    Json(req): Json<ProfileInput>,
) -> ApiResult<Json<User>> {
    let display = req
        .display_name
        .as_deref()
        .map(|d| auth::display_name_or(d, ""))
        .transpose()?
        .filter(|d| !d.is_empty());
    sqlx::query("UPDATE users SET display_name = COALESCE(?, display_name) WHERE id = ?")
        .bind(display)
        .bind(user.id)
        .execute(&state.db)
        .await?;
    Ok(Json(load(&state.db, user.id).await?))
}

pub async fn me(State(state): State<AppState>, user: CurrentUser) -> ApiResult<Json<User>> {
    Ok(Json(load(&state.db, user.id).await?))
}

#[derive(Deserialize)]
pub struct ChangePassword {
    current_password: String,
    new_password: String,
}

/// Neues Passwort; alle anderen Anmeldungen dieses Benutzers werden beendet.
pub async fn change_password(
    State(state): State<AppState>,
    user: CurrentUser,
    parts: axum::http::request::Parts,
    Json(req): Json<ChangePassword>,
) -> ApiResult<StatusCode> {
    let (name, hash, allowed): (String, String, bool) = sqlx::query_as(
        "SELECT username, password_hash, is_admin OR can_change_password FROM users WHERE id = ?",
    )
    .bind(user.id)
    .fetch_one(&state.db)
    .await?;
    if !allowed {
        return Err(ApiError::new(
            StatusCode::FORBIDDEN,
            "password_change_disabled",
        ));
    }
    auth::check_password_rules(&req.new_password)?;
    let headers = &parts.headers;
    auth::guarded(
        &state,
        &parts,
        "Passwort ändern",
        &name,
        auth::verify_password(req.current_password, hash),
    )
    .await
    .map_err(|e| match e.code {
        "invalid_credentials" => ApiError::new(StatusCode::FORBIDDEN, "wrong_password"),
        _ => e,
    })?;
    let new_hash = auth::hash_password(req.new_password).await?;
    let mut tx = state.db.begin().await?;
    sqlx::query("UPDATE users SET password_hash = ? WHERE id = ?")
        .bind(new_hash)
        .bind(user.id)
        .execute(&mut *tx)
        .await?;
    sqlx::query("DELETE FROM sessions WHERE user_id = ? AND access_hash != ?")
        .bind(user.id)
        .bind(auth::access_digest(headers))
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn list(State(state): State<AppState>, _: Admin) -> ApiResult<Json<Vec<User>>> {
    let ids: Vec<i64> = sqlx::query_scalar("SELECT id FROM users ORDER BY username")
        .fetch_all(&state.db)
        .await?;
    let mut users = Vec::with_capacity(ids.len());
    for id in ids {
        users.push(load(&state.db, id).await?);
    }
    Ok(Json(users))
}

pub async fn get_one(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
) -> ApiResult<Json<User>> {
    Ok(Json(load(&state.db, id).await?))
}

#[derive(Deserialize)]
pub struct UserInput {
    username: Option<String>,
    password: Option<String>,
    display_name: Option<String>,
    is_admin: Option<bool>,
    can_change_password: Option<bool>,
}

pub async fn create(
    State(state): State<AppState>,
    _: Admin,
    Json(req): Json<UserInput>,
) -> ApiResult<(StatusCode, Json<User>)> {
    let username = auth::check_username(req.username.as_deref().unwrap_or_default())?;
    let password = req
        .password
        .clone()
        .ok_or(ApiError::bad_request("password_too_short"))?;
    auth::check_password_rules(&password)?;
    let hash = auth::hash_password(password).await?;
    let display = auth::display_name_or(req.display_name.as_deref().unwrap_or_default(), username)?;

    let id: i64 = sqlx::query_scalar(
        "INSERT INTO users (username, display_name, password_hash, is_admin, can_change_password, created_at)
         VALUES (?, ?, ?, ?, ?, ?) RETURNING id",
    )
    .bind(username)
    .bind(display)
    .bind(hash)
    .bind(req.is_admin.unwrap_or(false))
    .bind(req.can_change_password.unwrap_or(true))
    .bind(now())
    .fetch_one(&state.db)
    .await?;
    Ok((StatusCode::CREATED, Json(load(&state.db, id).await?)))
}

pub async fn update(
    State(state): State<AppState>,
    Admin(me): Admin,
    Path(id): Path<i64>,
    Json(req): Json<UserInput>,
) -> ApiResult<Json<User>> {
    load(&state.db, id).await?;
    if id == me.id && req.is_admin == Some(false) {
        return Err(ApiError::bad_request("cannot_demote_self"));
    }
    let hash = match req.password {
        Some(p) => {
            auth::check_password_rules(&p)?;
            Some(auth::hash_password(p).await?)
        }
        None => None,
    };
    let username = req
        .username
        .as_deref()
        .map(auth::check_username)
        .transpose()?;
    let display = req
        .display_name
        .as_deref()
        .map(|d| auth::display_name_or(d, ""))
        .transpose()?
        .filter(|d| !d.is_empty());

    let mut tx = state.db.begin().await?;
    sqlx::query(
        "UPDATE users SET username = COALESCE(?, username), display_name = COALESCE(?, display_name),
         password_hash = COALESCE(?, password_hash), is_admin = COALESCE(?, is_admin),
         can_change_password = COALESCE(?, can_change_password) WHERE id = ?",
    )
    .bind(username)
    .bind(display)
    .bind(&hash)
    .bind(req.is_admin)
    .bind(req.can_change_password)
    .bind(id)
    .execute(&mut *tx)
    .await?;
    if hash.is_some() {
        sqlx::query("DELETE FROM sessions WHERE user_id = ?")
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }
    tx.commit().await?;
    Ok(Json(load(&state.db, id).await?))
}

pub async fn delete(
    State(state): State<AppState>,
    Admin(me): Admin,
    Path(id): Path<i64>,
) -> ApiResult<StatusCode> {
    if id == me.id {
        return Err(ApiError::bad_request("cannot_delete_self"));
    }
    let done = sqlx::query("DELETE FROM users WHERE id = ?")
        .bind(id)
        .execute(&state.db)
        .await?;
    if done.rows_affected() == 0 {
        return Err(ApiError::not_found("user_not_found"));
    }
    Ok(StatusCode::NO_CONTENT)
}

/// Größte erlaubte Einstellungsdatei je Benutzer (Darstellung, Leser-Einstellungen usw.)
const MAX_PREFERENCES_BYTES: usize = 64 * 1024;

pub async fn get_preferences(
    State(state): State<AppState>,
    user: CurrentUser,
) -> ApiResult<Json<serde_json::Value>> {
    let raw: Option<String> =
        sqlx::query_scalar("SELECT data FROM user_preferences WHERE user_id = ?")
            .bind(user.id)
            .fetch_optional(&state.db)
            .await?;
    Ok(Json(
        raw.and_then(|r| serde_json::from_str(&r).ok())
            .unwrap_or_else(|| serde_json::json!({})),
    ))
}

pub async fn put_preferences(
    State(state): State<AppState>,
    user: CurrentUser,
    Json(value): Json<serde_json::Value>,
) -> ApiResult<StatusCode> {
    let raw = value.to_string();
    if !value.is_object() || raw.len() > MAX_PREFERENCES_BYTES {
        return Err(ApiError::bad_request("invalid_preferences"));
    }
    sqlx::query("INSERT INTO user_preferences (user_id, data) VALUES (?, ?) ON CONFLICT(user_id) DO UPDATE SET data = excluded.data")
        .bind(user.id)
        .bind(raw)
        .execute(&state.db)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Ändert nur die gesendeten Schlüssel (JSON Merge Patch, `null` löscht einen Schlüssel).
/// So überschreiben sich Geräte nicht gegenseitig, die gleichzeitig verschiedene Einstellungen ändern.
pub async fn patch_preferences(
    State(state): State<AppState>,
    user: CurrentUser,
    Json(value): Json<serde_json::Value>,
) -> ApiResult<StatusCode> {
    let raw = value.to_string();
    if !value.is_object() || raw.len() > MAX_PREFERENCES_BYTES {
        return Err(ApiError::bad_request("invalid_preferences"));
    }
    let mut tx = state.db.begin().await?;
    let merged: String = sqlx::query_scalar(
        "INSERT INTO user_preferences (user_id, data) VALUES (?, json_patch('{}', ?))
         ON CONFLICT(user_id) DO UPDATE SET data = json_patch(user_preferences.data, ?)
         RETURNING data",
    )
    .bind(user.id)
    .bind(&raw)
    .bind(&raw)
    .fetch_one(&mut *tx)
    .await?;
    if merged.len() > MAX_PREFERENCES_BYTES {
        return Err(ApiError::bad_request("invalid_preferences"));
    }
    tx.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}
