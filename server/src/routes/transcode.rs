//! Liefert eine Datei umgewandelt aus (`/files/<id>/transcode`): Ton, Verpackung oder Bild
//! so, wie der Player es für sein Gerät bestellt.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::probe::MediaInfo;
use crate::routes::playback::Target;
use crate::state::AppState;
use crate::transcode::{Plan, args};
use axum::body::Body;
use axum::extract::{FromRequestParts, Path, Query, State};
use axum::http::request::Parts;
use axum::http::{StatusCode, header};
use axum::response::{IntoResponse, Response};
use futures_util::StreamExt;
use std::time::Duration;
use tokio::io::AsyncReadExt;
use tokio_util::io::ReaderStream;

/// So lange darf `ffmpeg` bis zum ersten Stück brauchen (4K ohne Grafikeinheit ist zäh)
const FIRST_CHUNK: Duration = Duration::from_secs(90);
/// So lange wartet eine Anfrage auf einen freien Platz; beim Spulen endet der alte
/// Aufruf erst einen Augenblick nach dem Beginn des neuen
const WAIT_FOR_SLOT: Duration = Duration::from_secs(8);

const UNAVAILABLE: ApiError =
    ApiError::new(StatusCode::SERVICE_UNAVAILABLE, "transcode_unavailable");
const BUSY: ApiError = ApiError::new(StatusCode::SERVICE_UNAVAILABLE, "transcode_busy");
const FAILED: ApiError = ApiError::new(StatusCode::INTERNAL_SERVER_ERROR, "transcode_failed");

pub async fn stream(
    State(state): State<AppState>,
    Path(id): Path<i64>,
    Query(plan): Query<Plan>,
    mut parts: Parts,
) -> ApiResult<Response> {
    if !super::playback::ticket_allows(&state, &parts, Target::File(id)) {
        CurrentUser::from_request_parts(&mut parts, &state).await?;
    }
    let (library, path, probe): (String, String, Option<String>) = sqlx::query_as(
        "SELECT l.path, f.path, f.probe FROM files f JOIN libraries l ON l.id = f.library_id
         WHERE f.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or(ApiError::not_found("not_found"))?;
    let info: MediaInfo = probe
        .and_then(|p| serde_json::from_str(&p).ok())
        .ok_or(ApiError::new(StatusCode::CONFLICT, "not_probed"))?;
    let transcoder = &state.transcoder;
    let encoder = transcoder.encoder.ok_or(UNAVAILABLE)?;
    let file = state.cfg.media_dir.join(library).join(path);
    let args = args(&file, &info, &plan, encoder, &transcoder.vaapi_device)
        .map_err(ApiError::bad_request)?;

    let slots = if plan.heavy() {
        &transcoder.heavy
    } else {
        &transcoder.light
    };
    let permit = tokio::time::timeout(WAIT_FOR_SLOT, slots.clone().acquire_owned())
        .await
        .map_err(|_| BUSY)?
        .map_err(|_| ApiError::INTERNAL)?;

    let mut child = tokio::process::Command::new("ffmpeg")
        .args(args)
        .stdin(std::process::Stdio::null())
        .stdout(std::process::Stdio::piped())
        .stderr(std::process::Stdio::piped())
        // Schließt der Player die Verbindung, endet auch ffmpeg
        .kill_on_drop(true)
        .spawn()
        .map_err(|_| UNAVAILABLE)?;
    let (Some(stdout), Some(stderr)) = (child.stdout.take(), child.stderr.take()) else {
        return Err(ApiError::INTERNAL);
    };
    // Was ffmpeg meldet, gehört ins Protokoll; mehr als ein paar Zeilen braucht niemand
    tokio::spawn(async move {
        let mut stderr = stderr;
        let mut head = Vec::new();
        (&mut stderr).take(4096).read_to_end(&mut head).await.ok();
        let text = String::from_utf8_lossy(&head);
        if !text.trim().is_empty() {
            tracing::warn!("ffmpeg (Datei {id}): {}", text.trim());
        }
        // Den Rest weiter abnehmen: Eine geschlossene oder volle Leitung hielte ffmpeg an
        tokio::io::copy(&mut stderr, &mut tokio::io::sink())
            .await
            .ok();
    });

    let mut chunks = ReaderStream::with_capacity(stdout, 64 * 1024);
    // Erst antworten, wenn wirklich etwas kommt: sonst sähe ein Fehler wie ein leeres Video aus
    let first = match tokio::time::timeout(FIRST_CHUNK, chunks.next()).await {
        Ok(Some(Ok(bytes))) => bytes,
        _ => return Err(FAILED),
    };
    let body = futures_util::stream::once(std::future::ready(Ok(first)))
        .chain(chunks)
        .map(move |chunk| {
            // Prozess und Platz leben so lange wie die Antwort
            let _alive = (&child, &permit);
            chunk
        });
    Ok((
        [
            (header::CONTENT_TYPE, plan.mime()),
            (header::CACHE_CONTROL, "no-store"),
            (header::ACCEPT_RANGES, "none"),
        ],
        Body::from_stream(body),
    )
        .into_response())
}
