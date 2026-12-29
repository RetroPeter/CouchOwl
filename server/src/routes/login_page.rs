//! Was die Anmeldeseite ohne Anmeldung zeigt: Kontokacheln und Plakatwand.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::routes::system::setting;
use crate::state::AppState;
use crate::{now, wall};
use axum::Json;
use axum::extract::{Path, Request, State};
use axum::http::request::Parts;
use axum::http::{HeaderValue, header};
use axum::response::{IntoResponse, Response};
use serde::{Deserialize, Serialize};
use tower::ServiceExt;
use tower_http::services::ServeFile;

const KEY: &str = "login_page";
/// Die Stufen der deutschen Altersfreigabe; 18 heißt „keine Grenze“
const AGES: [u8; 5] = [0, 6, 12, 16, wall::NO_AGE_LIMIT];
const MAX_MIN_TITLES: u32 = 500;

/// Einstellungen des Verwalters. Beides gilt nur im Heimnetz oder per VPN;
/// von außen zeigt der Server nie Konten oder Plakate.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct LoginPageSettings {
    /// Kontokacheln statt Eingabe des Benutzernamens
    pub show_accounts: bool,
    pub show_wall: bool,
    /// Höchste Altersfreigabe der Titel in der Plakatwand
    pub wall_max_age: u8,
    /// Ab so vielen passenden Titeln erscheint die Wand
    pub wall_min_titles: u32,
}

impl Default for LoginPageSettings {
    fn default() -> Self {
        Self {
            show_accounts: true,
            show_wall: true,
            wall_max_age: 12,
            wall_min_titles: 20,
        }
    }
}

async fn load(db: &sqlx::SqlitePool) -> ApiResult<LoginPageSettings> {
    Ok(setting(db, KEY)
        .await?
        // Unlesbar gespeichert (etwa nach einem Rückschritt der Version): die Vorgaben
        .and_then(|v| serde_json::from_str(&v).ok())
        .unwrap_or_default())
}

pub async fn get_settings(
    State(state): State<AppState>,
    _: Admin,
) -> ApiResult<Json<LoginPageSettings>> {
    Ok(Json(load(&state.db).await?))
}

pub async fn put_settings(
    State(state): State<AppState>,
    _: Admin,
    Json(new): Json<LoginPageSettings>,
) -> ApiResult<Json<LoginPageSettings>> {
    if !AGES.contains(&new.wall_max_age) || !(1..=MAX_MIN_TITLES).contains(&new.wall_min_titles) {
        return Err(ApiError::bad_request("invalid_setting"));
    }
    let value = serde_json::to_string(&new).map_err(|_| ApiError::INTERNAL)?;
    sqlx::query(
        "INSERT INTO settings (key, value) VALUES (?, ?)
         ON CONFLICT(key) DO UPDATE SET value = excluded.value",
    )
    .bind(KEY)
    .bind(value)
    .execute(&state.db)
    .await?;
    Ok(Json(new))
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Account {
    username: String,
    display_name: String,
}

#[derive(Serialize, Default)]
pub struct LoginPage {
    /// Leer: Die App fragt nach dem Benutzernamen.
    accounts: Vec<Account>,
    /// Adressen der Bilder, ohne Titel. Leer: schlichter Hintergrund.
    wall: Vec<String>,
}

/// Die Bilder der Wand für diese Anfrage, als Pfade ab dem Medienordner. Leer außerhalb
/// des Heimnetzes, wenn die Wand aus ist oder die Bibliothek zu wenige Titel hat.
async fn wall_files(state: &AppState, settings: LoginPageSettings) -> ApiResult<Vec<String>> {
    if !settings.show_wall {
        return Ok(Vec::new());
    }
    Ok(wall::build(
        wall::candidates(&state.db).await?,
        settings.wall_max_age,
        settings.wall_min_titles,
        // Jeden Tag neu gemischt
        (now() / 86_400) as u64,
    ))
}

/// Ohne Anmeldung. Außerhalb des Heimnetzes immer leer, egal was eingestellt ist.
pub async fn public(State(state): State<AppState>, parts: Parts) -> ApiResult<Json<LoginPage>> {
    if !state.guard.is_home(&parts) {
        return Ok(Json(LoginPage::default()));
    }
    let settings = load(&state.db).await?;
    let accounts = if settings.show_accounts {
        sqlx::query_as("SELECT username, display_name FROM users ORDER BY display_name, username")
            .fetch_all(&state.db)
            .await?
    } else {
        Vec::new()
    };
    // Nur Nummern: Die Adressen verraten weder Titel noch Ordner
    let wall = (0..wall_files(&state, settings).await?.len())
        .map(|i| format!("/api/v1/system/login-page/wall/{i}"))
        .collect();
    Ok(Json(LoginPage { accounts, wall }))
}

/// Ein Bild der Wand, ohne Anmeldung, nur im Heimnetz. Die Nummer gilt für den Tag.
pub async fn wall_image(
    State(state): State<AppState>,
    Path(index): Path<usize>,
    req: Request,
) -> ApiResult<Response> {
    let missing = ApiError::not_found("not_found");
    let (parts, body) = req.into_parts();
    if !state.guard.is_home(&parts) {
        return Err(missing);
    }
    let settings = load(&state.db).await?;
    let Some(file) = wall_files(&state, settings).await?.into_iter().nth(index) else {
        return Err(missing);
    };
    let mut response = ServeFile::new(state.cfg.media_dir.join(file))
        .oneshot(Request::from_parts(parts, body))
        .await
        .map_err(|_| ApiError::INTERNAL)?
        .into_response();
    if !response.status().is_success() {
        return Err(missing);
    }
    // Bis zum nächsten Mischen darf das Gerät das Bild behalten
    response.headers_mut().insert(
        header::CACHE_CONTROL,
        HeaderValue::from_static("private, max-age=3600"),
    );
    Ok(response)
}
