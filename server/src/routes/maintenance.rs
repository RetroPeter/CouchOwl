//! Bilder in den Medienordnern (Schalter) und „Bibliothek aufräumen“. Nur der Verwalter.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::state::AppState;
use crate::{cleanup, media_images};
use axum::Json;
use axum::extract::State;
use serde::{Deserialize, Serialize};
use std::collections::HashSet;

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MediaImages {
    enabled: bool,
}

pub async fn get_media_images(
    State(state): State<AppState>,
    _: Admin,
) -> ApiResult<Json<MediaImages>> {
    Ok(Json(MediaImages {
        enabled: media_images::enabled(&state.db).await,
    }))
}

/// Einschalten startet die Aufgabe, die alle Bilder einmal schreibt und fremde löscht.
pub async fn put_media_images(
    State(state): State<AppState>,
    _: Admin,
    Json(new): Json<MediaImages>,
) -> ApiResult<Json<MediaImages>> {
    media_images::set_enabled(&state.db, new.enabled).await?;
    if new.enabled {
        super::tasks::start(&state, super::tasks::MEDIA_IMAGES);
    }
    Ok(Json(new))
}

/// Was das Einschalten täte: schreiben, überschreiben, löschen
pub async fn media_images_preview(
    State(state): State<AppState>,
    _: Admin,
) -> ApiResult<Json<media_images::Counts>> {
    Ok(Json(
        media_images::plan(&state, media_images::Only::All)
            .await?
            .counts(),
    ))
}

pub async fn cleanup_preview(
    State(state): State<AppState>,
    _: Admin,
) -> ApiResult<Json<Vec<cleanup::Kind>>> {
    Ok(Json(cleanup::preview(&state).await?))
}

/// Das Wort, das die zweite Bestätigung verlangt; auch der Server prüft es
const CONFIRM: &str = "LÖSCHEN";

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CleanupRequest {
    kinds: Vec<String>,
    confirm: String,
}

pub async fn cleanup_delete(
    State(state): State<AppState>,
    _: Admin,
    Json(req): Json<CleanupRequest>,
) -> ApiResult<Json<cleanup::Deleted>> {
    if req.confirm != CONFIRM {
        return Err(ApiError::bad_request("not_confirmed"));
    }
    if req.kinds.is_empty()
        || req
            .kinds
            .iter()
            .any(|k| !cleanup::KINDS.contains(&k.as_str()))
    {
        return Err(ApiError::bad_request("invalid_field"));
    }
    let kinds: HashSet<&str> = req.kinds.iter().map(String::as_str).collect();
    Ok(Json(cleanup::delete(&state, &kinds).await?))
}
