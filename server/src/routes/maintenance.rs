//! Bilder in den Medienordnern (Schalter) und „Bibliothek aufräumen“. Nur der Verwalter.

use super::tasks;
use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::state::AppState;
use crate::{cleanup, media_images};
use axum::Json;
use axum::extract::State;
use axum::http::StatusCode;
use serde::{Deserialize, Serialize};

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

/// Startet das Löschen als Aufgabe; den Fortschritt zeigt `/tasks`, das Ergebnis
/// `/maintenance/cleanup/result`
pub async fn cleanup_delete(
    State(state): State<AppState>,
    _: Admin,
    Json(req): Json<CleanupRequest>,
) -> ApiResult<StatusCode> {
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
    if tasks::running(&state, tasks::CLEANUP) {
        return Err(ApiError::new(StatusCode::CONFLICT, "task_running"));
    }
    if let Ok(mut job) = state.cleanup.lock() {
        job.kinds = req.kinds;
        job.last = None;
    }
    if tasks::start(&state, tasks::CLEANUP) {
        Ok(StatusCode::ACCEPTED)
    } else {
        Err(ApiError::new(StatusCode::CONFLICT, "task_running"))
    }
}

/// Was das letzte Löschen ergab; `null`, solange es läuft oder nie lief
pub async fn cleanup_result(
    State(state): State<AppState>,
    _: Admin,
) -> ApiResult<Json<Option<cleanup::Deleted>>> {
    let job = state.cleanup.lock().map_err(|_| ApiError::INTERNAL)?;
    Ok(Json(job.last.clone()))
}
