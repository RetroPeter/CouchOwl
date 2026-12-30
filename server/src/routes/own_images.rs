//! Eigene Bilder: Kontobild, Hintergrund der Startseite je Konto und Hintergrund der
//! Anmeldeseite. Sie liegen im Ordner `own/` neben der Datenbank, getrennt von den
//! geladenen Bildern der Titel, die `images::sweep` aufräumt. Die Sicherung des Servers
//! enthält nur die Datenbank; die Bilder sichert, wer den ganzen Konfig-Ordner sichert.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::meta::images;
use crate::state::AppState;
use axum::Json;
use axum::body::Bytes;
use axum::extract::{Path, Request, State};
use axum::http::StatusCode;
use axum::response::Response;
use image::imageops::FilterType;
use serde::Deserialize;
use std::path::PathBuf;

/// Bilder aus der Auswahl, die die App selbst zeichnet
pub const PRESETS: [&str; 7] = ["owl", "fox", "frog", "lion", "whale", "alien", "cat"];
/// Kantenlänge des Kontobilds
const AVATAR: u32 = 512;
/// Längste Kante eines Hintergrunds
const BACKGROUND: u32 = 2560;
/// Größte angenommene Datei
pub const MAX_UPLOAD: usize = 25 * 1024 * 1024;

pub fn dir(state: &AppState) -> PathBuf {
    state.cfg.data_dir.join("own")
}

/// Verkleinert und speichert als JPEG. `square`: mittig quadratisch zuschneiden.
async fn save(
    state: &AppState,
    bytes: Bytes,
    name: &str,
    size: u32,
    square: bool,
) -> ApiResult<()> {
    images::checked(&bytes).ok_or(ApiError::bad_request("not_an_image"))?;
    let jpeg = tokio::task::spawn_blocking(move || -> Option<Vec<u8>> {
        let img = image::load_from_memory(&bytes).ok()?;
        let img = if square {
            img.resize_to_fill(size, size, FilterType::Lanczos3)
        } else if img.width().max(img.height()) > size {
            img.resize(size, size, FilterType::Lanczos3)
        } else {
            img
        };
        let mut out = std::io::Cursor::new(Vec::new());
        img.to_rgb8()
            .write_to(&mut out, image::ImageFormat::Jpeg)
            .ok()?;
        Some(out.into_inner())
    })
    .await
    .map_err(|_| ApiError::INTERNAL)?
    .ok_or(ApiError::bad_request("not_an_image"))?;
    let dir = dir(state);
    tokio::fs::create_dir_all(&dir)
        .await
        .map_err(|_| ApiError::INTERNAL)?;
    // Erst daneben schreiben, dann umbenennen: nie ein halbes Bild
    let temp = dir.join(format!("{name}.tmp"));
    tokio::fs::write(&temp, jpeg)
        .await
        .map_err(|_| ApiError::INTERNAL)?;
    tokio::fs::rename(&temp, dir.join(name))
        .await
        .map_err(|_| ApiError::INTERNAL)
}

async fn remove(state: &AppState, name: &str) {
    let _ = tokio::fs::remove_file(dir(state).join(name)).await;
}

/// Liefert ein eigenes Bild; die Namen bildet nur der Server, nie die Anfrage.
pub async fn serve(state: &AppState, name: &str, req: Request) -> ApiResult<Response> {
    use axum::response::IntoResponse;
    use tower::ServiceExt;
    let response = tower_http::services::ServeFile::new(dir(state).join(name))
        .oneshot(req)
        .await
        .map_err(|_| ApiError::INTERNAL)?
        .into_response();
    // 304: Der Browser hat das Bild schon und darf es weiter zeigen; das ist kein Fehler
    if response.status().is_success() || response.status() == axum::http::StatusCode::NOT_MODIFIED {
        Ok(response)
    } else {
        Err(ApiError::not_found("not_found"))
    }
}

pub fn avatar_name(user: i64) -> String {
    format!("avatar-{user}.jpg")
}
fn background_name(user: i64) -> String {
    format!("background-{user}.jpg")
}
pub const LOGIN_BACKGROUND: &str = "login-background.jpg";

async fn set_avatar(state: &AppState, user: i64, value: Option<&str>) -> ApiResult<StatusCode> {
    sqlx::query("UPDATE users SET avatar = ? WHERE id = ?")
        .bind(value)
        .bind(user)
        .execute(&state.db)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

/// Eigenes Foto als Kontobild; die App schneidet es vorher zu.
pub async fn put_avatar(
    State(state): State<AppState>,
    user: CurrentUser,
    bytes: Bytes,
) -> ApiResult<StatusCode> {
    save(&state, bytes, &avatar_name(user.id), AVATAR, true).await?;
    set_avatar(&state, user.id, Some("file")).await
}

#[derive(Deserialize)]
pub struct Preset {
    /// Name aus der Auswahl; `null`: Initialen
    preset: Option<String>,
}

/// Bild aus der Auswahl oder Initialen; ein eigenes Foto fliegt dabei weg.
pub async fn put_avatar_preset(
    State(state): State<AppState>,
    user: CurrentUser,
    Json(req): Json<Preset>,
) -> ApiResult<StatusCode> {
    let preset = req.preset.as_deref();
    if preset.is_some_and(|p| !PRESETS.contains(&p)) {
        return Err(ApiError::bad_request("invalid_preset"));
    }
    remove(&state, &avatar_name(user.id)).await;
    set_avatar(&state, user.id, preset).await
}

/// Kontobild eines Kontos (nur das eigene Foto; Auswahl und Initialen zeichnet die App)
pub async fn get_avatar(
    State(state): State<AppState>,
    _: CurrentUser,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    serve(&state, &avatar_name(id), req).await
}

pub async fn put_background(
    State(state): State<AppState>,
    user: CurrentUser,
    bytes: Bytes,
) -> ApiResult<StatusCode> {
    save(&state, bytes, &background_name(user.id), BACKGROUND, false).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn delete_background(
    State(state): State<AppState>,
    user: CurrentUser,
) -> ApiResult<StatusCode> {
    remove(&state, &background_name(user.id)).await;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn get_background(
    State(state): State<AppState>,
    user: CurrentUser,
    req: Request,
) -> ApiResult<Response> {
    serve(&state, &background_name(user.id), req).await
}

pub async fn put_login_background(
    State(state): State<AppState>,
    _: crate::auth::Admin,
    bytes: Bytes,
) -> ApiResult<StatusCode> {
    save(&state, bytes, LOGIN_BACKGROUND, BACKGROUND, false).await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn delete_login_background(
    State(state): State<AppState>,
    _: crate::auth::Admin,
) -> ApiResult<StatusCode> {
    remove(&state, LOGIN_BACKGROUND).await;
    Ok(StatusCode::NO_CONTENT)
}

/// Entfernt die Bilder eines gelöschten Kontos.
pub async fn forget_user(state: &AppState, user: i64) {
    remove(state, &avatar_name(user)).await;
    remove(state, &background_name(user)).await;
}
