//! Welche Trailer der Knopf „Trailer“ anbietet: YouTube und Dateien im Filmordner.
//! Beides gilt für den ganzen Server und ist von Haus aus aus.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::routes::system::setting;
use crate::state::AppState;
use axum::Json;
use axum::extract::State;
use serde::{Deserialize, Serialize};

const KEY: &str = "trailers";

#[derive(Serialize, Deserialize, Clone, Copy, Debug, Default, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct TrailerSettings {
    /// Trailer von YouTube im eingebetteten Player
    pub youtube: bool,
    /// Trailer aus dem Ordner `Trailer`/`Trailers` oder Dateien `…-trailer`
    pub local: bool,
}

pub async fn load(db: &sqlx::SqlitePool) -> ApiResult<TrailerSettings> {
    Ok(setting(db, KEY)
        .await?
        // Unlesbar gespeichert: die Vorgaben (beides aus)
        .and_then(|v| serde_json::from_str(&v).ok())
        .unwrap_or_default())
}

pub async fn get_settings(
    State(state): State<AppState>,
    _: Admin,
) -> ApiResult<Json<TrailerSettings>> {
    Ok(Json(load(&state.db).await?))
}

pub async fn put_settings(
    State(state): State<AppState>,
    _: Admin,
    Json(new): Json<TrailerSettings>,
) -> ApiResult<Json<TrailerSettings>> {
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
