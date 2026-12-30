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
    /// Jugendschutz: höchste Altersfreigabe, `null` ohne Grenze
    max_age: Option<i64>,
    hide_unrated: bool,
    blocked_libraries: sqlx::types::Json<Vec<i64>>,
    /// Kontobild: `null` Initialen, `file` eigenes Foto, sonst ein Bild der Auswahl
    avatar: Option<String>,
    can_download: bool,
}

async fn load(db: &SqlitePool, id: i64) -> ApiResult<User> {
    sqlx::query_as(
        "SELECT id, username, display_name, is_admin, can_change_password, created_at,
                max_age, hide_unrated, avatar, can_download,
                (SELECT json_group_array(library_id) FROM user_blocked_libraries
                 WHERE user_id = users.id) AS blocked_libraries
         FROM users WHERE id = ?",
    )
    .bind(id)
    .fetch_optional(db)
    .await?
    .ok_or(ApiError::not_found("user_not_found"))
}

/// Unterscheidet „nicht gesendet“ (`None`) von „`null` gesendet“ (`Some(None)`).
fn sent<'de, D: serde::Deserializer<'de>>(d: D) -> Result<Option<Option<i64>>, D::Error> {
    Option::<i64>::deserialize(d).map(Some)
}

/// Schreibt die gesendeten Rechte und Werte des Jugendschutzes; nicht gesendete bleiben.
async fn set_rights(tx: &mut sqlx::SqliteConnection, id: i64, req: &UserInput) -> ApiResult<()> {
    if let Some(age) = req.max_age {
        if age.is_some_and(|a| !crate::access::AGES.contains(&a)) {
            return Err(ApiError::bad_request("invalid_age"));
        }
        sqlx::query("UPDATE users SET max_age = ? WHERE id = ?")
            .bind(age)
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }
    if let Some(allowed) = req.can_download {
        sqlx::query("UPDATE users SET can_download = ? WHERE id = ?")
            .bind(allowed)
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }
    if let Some(hide) = req.hide_unrated {
        sqlx::query("UPDATE users SET hide_unrated = ? WHERE id = ?")
            .bind(hide)
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }
    if let Some(blocked) = &req.blocked_libraries {
        sqlx::query("DELETE FROM user_blocked_libraries WHERE user_id = ?")
            .bind(id)
            .execute(&mut *tx)
            .await?;
        for library in blocked {
            // Unbekannte Bibliotheken fallen still weg
            sqlx::query(
                "INSERT OR IGNORE INTO user_blocked_libraries (user_id, library_id)
                 SELECT ?, id FROM libraries WHERE id = ?",
            )
            .bind(id)
            .bind(library)
            .execute(&mut *tx)
            .await?;
        }
    }
    Ok(())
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
    #[serde(default, deserialize_with = "sent")]
    max_age: Option<Option<i64>>,
    hide_unrated: Option<bool>,
    blocked_libraries: Option<Vec<i64>>,
    can_download: Option<bool>,
}

const DEFAULTS_KEY: &str = "user_defaults";

/// Vorgaben für neue Konten; jedes Konto lässt sich danach einzeln ändern.
#[derive(Serialize, Deserialize, Clone, Debug)]
#[serde(default, deny_unknown_fields)]
pub struct UserDefaults {
    max_age: Option<i64>,
    hide_unrated: bool,
    blocked_libraries: Vec<i64>,
    can_change_password: bool,
    can_download: bool,
    /// Bevorzugte Sprachen, wie die App sie speichert; leer: keine Vorgabe
    audio_language: String,
    subtitle_language: String,
}

impl Default for UserDefaults {
    fn default() -> Self {
        Self {
            max_age: None,
            hide_unrated: false,
            blocked_libraries: Vec::new(),
            can_change_password: true,
            can_download: true,
            audio_language: String::new(),
            subtitle_language: String::new(),
        }
    }
}

async fn defaults(db: &SqlitePool) -> ApiResult<UserDefaults> {
    Ok(super::system::setting(db, DEFAULTS_KEY)
        .await?
        .and_then(|v| serde_json::from_str(&v).ok())
        .unwrap_or_default())
}

pub async fn get_defaults(
    State(state): State<AppState>,
    _: Admin,
) -> ApiResult<Json<UserDefaults>> {
    Ok(Json(defaults(&state.db).await?))
}

pub async fn put_defaults(
    State(state): State<AppState>,
    _: Admin,
    Json(new): Json<UserDefaults>,
) -> ApiResult<Json<UserDefaults>> {
    let language = |l: &str| l.len() <= 8 && l.chars().all(|c| c.is_ascii_alphabetic() || c == '-');
    if new
        .max_age
        .is_some_and(|a| !crate::access::AGES.contains(&a))
        || !language(&new.audio_language)
        || !language(&new.subtitle_language)
        || new.blocked_libraries.len() > 1000
    {
        return Err(ApiError::bad_request("invalid_setting"));
    }
    let value = serde_json::to_string(&new).map_err(|_| ApiError::INTERNAL)?;
    sqlx::query(
        "INSERT INTO settings (key, value) VALUES (?, ?)
         ON CONFLICT(key) DO UPDATE SET value = excluded.value",
    )
    .bind(DEFAULTS_KEY)
    .bind(value)
    .execute(&state.db)
    .await?;
    Ok(Json(new))
}

pub async fn create(
    State(state): State<AppState>,
    _: Admin,
    Json(req): Json<UserInput>,
) -> ApiResult<(StatusCode, Json<User>)> {
    // Was die Anfrage nicht nennt, kommt aus den Vorgaben
    let preset = defaults(&state.db).await?;
    let req = UserInput {
        max_age: req.max_age.or(Some(preset.max_age)),
        hide_unrated: req.hide_unrated.or(Some(preset.hide_unrated)),
        blocked_libraries: req.blocked_libraries.or(Some(preset.blocked_libraries)),
        can_change_password: req.can_change_password.or(Some(preset.can_change_password)),
        can_download: req.can_download.or(Some(preset.can_download)),
        ..req
    };
    let username = auth::check_username(req.username.as_deref().unwrap_or_default())?;
    let password = req
        .password
        .clone()
        .ok_or(ApiError::bad_request("password_too_short"))?;
    auth::check_password_rules(&password)?;
    let hash = auth::hash_password(password).await?;
    let display = auth::display_name_or(req.display_name.as_deref().unwrap_or_default(), username)?;

    let mut tx = state.db.begin().await?;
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
    .fetch_one(&mut *tx)
    .await?;
    set_rights(&mut tx, id, &req).await?;
    let languages: serde_json::Map<String, serde_json::Value> = [
        ("audio_language", preset.audio_language),
        ("subtitle_language", preset.subtitle_language),
    ]
    .into_iter()
    .filter(|(_, v)| !v.is_empty())
    .map(|(k, v)| (k.to_owned(), v.into()))
    .collect();
    if !languages.is_empty() {
        sqlx::query("INSERT INTO user_preferences (user_id, data) VALUES (?, ?)")
            .bind(id)
            .bind(serde_json::Value::Object(languages).to_string())
            .execute(&mut *tx)
            .await?;
    }
    tx.commit().await?;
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
    let hash = match req.password.clone() {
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
    set_rights(&mut tx, id, &req).await?;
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
    super::own_images::forget_user(&state, id).await;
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
