//! Was die Anmeldeseite ohne Anmeldung zeigt: Kontokacheln und Plakatwand.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::routes::own_images;
use crate::routes::system::setting;
use crate::state::AppState;
use crate::{now, wall};
use axum::Json;
use axum::extract::{Path, Request, State};
use axum::http::request::Parts;
use axum::http::{HeaderValue, StatusCode, header};
use axum::response::{IntoResponse, Response};
use serde::{Deserialize, Serialize};
use tower::ServiceExt;
use tower_http::services::ServeFile;

const KEY: &str = "login_page";
/// Die Stufen der deutschen Altersfreigabe; 18 heißt „keine Grenze“
const AGES: [u8; 5] = [0, 6, 12, 16, wall::NO_AGE_LIMIT];
const MAX_MIN_TITLES: u32 = 500;
/// Längste Begrüßung bzw. längster Servername
const MAX_TEXT: usize = 60;

/// Einstellungen des Verwalters. Beides gilt nur im Heimnetz oder per VPN;
/// von außen zeigt der Server nie Konten oder Plakate.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct LoginPageSettings {
    /// Kontokacheln statt Eingabe des Benutzernamens
    pub show_accounts: bool,
    pub show_wall: bool,
    /// Eigenes Bild statt Plakatwand (`own_images::LOGIN_BACKGROUND`)
    pub custom_background: bool,
    /// Abdunkeln des Hintergrunds in Prozent
    pub dim: u8,
    /// Begrüßung über den Konten; leer: „Wer schaut heute?“
    pub greeting: String,
    /// Name des Servers in App, Browser-Tab und auf der Anmeldeseite; leer: CouchOwl
    pub server_name: String,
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
            custom_background: false,
            dim: 50,
            greeting: String::new(),
            server_name: String::new(),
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
    let mut new = new;
    new.greeting = new.greeting.trim().to_owned();
    new.server_name = new.server_name.trim().to_owned();
    if !AGES.contains(&new.wall_max_age)
        || !(1..=MAX_MIN_TITLES).contains(&new.wall_min_titles)
        || new.dim > 90
        || new.greeting.chars().count() > MAX_TEXT
        || new.server_name.chars().count() > MAX_TEXT
        || new
            .greeting
            .chars()
            .chain(new.server_name.chars())
            .any(char::is_control)
    {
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
    /// Kontobild: `null` Initialen, `file` eigenes Foto, sonst ein Bild der Auswahl
    avatar: Option<String>,
}

#[derive(Serialize, Default)]
pub struct LoginPage {
    /// Leer: Die App fragt nach dem Benutzernamen.
    accounts: Vec<Account>,
    /// Adressen der Bilder, ohne Titel. Leer: schlichter Hintergrund.
    wall: Vec<String>,
    /// Eigenes Hintergrundbild statt der Wand
    background: Option<String>,
    dim: u8,
    greeting: String,
}

/// Die Bilder der Wand für diese Anfrage, als vollständige Pfade. Leer außerhalb
/// des Heimnetzes, wenn die Wand aus ist oder die Bibliothek zu wenige Titel hat.
async fn wall_files(state: &AppState, settings: LoginPageSettings) -> ApiResult<Vec<String>> {
    if !settings.show_wall {
        return Ok(Vec::new());
    }
    Ok(wall::build(
        wall::candidates(state).await?,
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
        sqlx::query_as(
            "SELECT username, display_name, avatar FROM users ORDER BY display_name, username",
        )
        .fetch_all(&state.db)
        .await?
    } else {
        Vec::new()
    };
    let custom = settings.custom_background
        && tokio::fs::try_exists(own_images::dir(&state).join(own_images::LOGIN_BACKGROUND))
            .await
            .unwrap_or(false);
    // Nur Nummern: Die Adressen verraten weder Titel noch Ordner
    let wall = if custom {
        Vec::new()
    } else {
        (0..wall_files(&state, settings.clone()).await?.len())
            .map(|i| format!("/api/v1/system/login-page/wall/{i}"))
            .collect()
    };
    Ok(Json(LoginPage {
        accounts,
        wall,
        background: custom.then(|| "/api/v1/system/login-page/background".to_owned()),
        dim: settings.dim,
        greeting: settings.greeting,
    }))
}

/// Eigenes Hintergrundbild der Anmeldeseite, ohne Anmeldung, nur im Heimnetz.
pub async fn background(State(state): State<AppState>, req: Request) -> ApiResult<Response> {
    let (parts, body) = req.into_parts();
    if !state.guard.is_home(&parts) {
        return Err(ApiError::not_found("not_found"));
    }
    own_images::serve(
        &state,
        own_images::LOGIN_BACKGROUND,
        Request::from_parts(parts, body),
    )
    .await
}

/// Eigenes Kontobild für die Kachel, ohne Anmeldung, nur im Heimnetz und nur, wenn die
/// Anmeldeseite Konten zeigt.
pub async fn avatar(
    State(state): State<AppState>,
    Path(username): Path<String>,
    req: Request,
) -> ApiResult<Response> {
    let missing = || ApiError::not_found("not_found");
    let (parts, body) = req.into_parts();
    if !state.guard.is_home(&parts) || !load(&state.db).await?.show_accounts {
        return Err(missing());
    }
    let id: i64 = sqlx::query_scalar("SELECT id FROM users WHERE username = ? AND avatar = 'file'")
        .bind(&username)
        .fetch_optional(&state.db)
        .await?
        .ok_or_else(missing)?;
    own_images::serve(
        &state,
        &own_images::avatar_name(id),
        Request::from_parts(parts, body),
    )
    .await
}

/// Name des Servers für die Systemangaben; leer, wenn keiner vergeben ist.
pub async fn server_name(db: &sqlx::SqlitePool) -> ApiResult<String> {
    Ok(load(db).await?.server_name)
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
    let mut response = ServeFile::new(file)
        .oneshot(Request::from_parts(parts, body))
        .await
        .map_err(|_| ApiError::INTERNAL)?
        .into_response();
    // 304: Der Browser hat das Bild schon und darf es weiter zeigen; das ist kein Fehler
    if !(response.status().is_success() || response.status() == StatusCode::NOT_MODIFIED) {
        return Err(missing);
    }
    // Bis zum nächsten Mischen darf das Gerät das Bild behalten
    response.headers_mut().insert(
        header::CACHE_CONTROL,
        HeaderValue::from_static("private, max-age=3600"),
    );
    Ok(response)
}
