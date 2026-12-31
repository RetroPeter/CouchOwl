//! Liefert eine Datei umgewandelt aus (`/files/<id>/transcode`): Ton, Verpackung oder Bild
//! so, wie der Player es für sein Gerät bestellt.

use crate::error::{ApiError, ApiResult};
use crate::probe::MediaInfo;
use crate::routes::playback::Target;
use crate::state::AppState;
use crate::transcode::{Plan, args, external_subtitle_args, subtitle_args};
use axum::body::Body;
use axum::extract::{Path, Query, State};
use axum::http::request::Parts;
use axum::http::{StatusCode, header};
use axum::response::{IntoResponse, Response};
use futures_util::StreamExt;
use std::time::{Duration, Instant};
use tokio::io::AsyncReadExt;
use tokio::sync::OwnedSemaphorePermit;
use tokio_util::io::ReaderStream;

/// So lange darf `ffmpeg` bis zum ersten Stück brauchen (4K ohne Grafikeinheit ist zäh).
/// So lang wie die längste Wartezeit der App; schließt der Player vorher, endet `ffmpeg` mit
/// der Anfrage.
const FIRST_CHUNK: Duration = Duration::from_secs(10 * 60);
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
    super::playback::authorize(&state, &mut parts, Target::File(id)).await?;
    let (library, path, probe): (String, String, Option<String>) = sqlx::query_as(
        "SELECT l.path, f.path, f.probe FROM files f JOIN libraries l ON l.id = f.library_id
         WHERE f.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or(ApiError::not_found("not_found"))?;
    let summary = plan.summary();
    // Jede Ablehnung kommt ins Protokoll; der Player zeigt nur, dass es nicht ging
    let refuse = |why: &str, error: ApiError| {
        tracing::warn!("Umwandlung Datei {id} abgelehnt: {why} ({summary})");
        error
    };
    let Some(info) = probe.and_then(|p| serde_json::from_str::<MediaInfo>(&p).ok()) else {
        return Err(refuse(
            "Datei noch nicht gelesen",
            ApiError::new(StatusCode::CONFLICT, "not_probed"),
        ));
    };
    let transcoder = &state.transcoder;
    let Some(encoder) = transcoder.encoder else {
        return Err(refuse("ffmpeg fehlt", UNAVAILABLE));
    };
    let file = state.cfg.media_dir.join(library).join(path);
    let args = args(&file, &info, &plan, encoder, &transcoder.vaapi_device).map_err(|code| {
        refuse(
            "Bestellung passt nicht zur Datei",
            ApiError::bad_request(code),
        )
    })?;

    let slots = if plan.heavy() {
        &transcoder.heavy
    } else {
        &transcoder.light
    };
    let Ok(Ok(permit)) = tokio::time::timeout(WAIT_FOR_SLOT, slots.clone().acquire_owned()).await
    else {
        return Err(refuse("alle Plätze belegt", BUSY));
    };
    tracing::info!("Umwandlung Datei {id} beginnt: {summary}");
    let started = Instant::now();

    let mut child = tokio::process::Command::new("ffmpeg")
        .args(args)
        .stdin(std::process::Stdio::null())
        .stdout(std::process::Stdio::piped())
        .stderr(std::process::Stdio::piped())
        // Schließt der Player die Verbindung, endet auch ffmpeg
        .kill_on_drop(true)
        .spawn()
        .map_err(|e| {
            tracing::warn!("Umwandlung Datei {id}: ffmpeg startet nicht ({e})");
            UNAVAILABLE
        })?;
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

    let mut run = Run {
        id,
        started,
        bytes: 0,
        child,
        _permit: permit,
    };
    let mut chunks = ReaderStream::with_capacity(stdout, 64 * 1024);
    // Erst antworten, wenn wirklich etwas kommt: sonst sähe ein Fehler wie ein leeres Video aus
    let first = match tokio::time::timeout(FIRST_CHUNK, chunks.next()).await {
        Ok(Some(Ok(bytes))) => bytes,
        Ok(_) => {
            run.note("lieferte nichts");
            return Err(FAILED);
        }
        Err(_) => {
            run.note("lieferte nach 10 min noch nichts");
            return Err(FAILED);
        }
    };
    run.bytes = first.len() as u64;
    let body = futures_util::stream::once(std::future::ready(Ok(first)))
        .chain(chunks)
        .map(move |chunk| {
            // Prozess, Platz und Protokoll leben so lange wie die Antwort
            // Über eine Methode: so nimmt die Antwort den ganzen Lauf mit, nicht nur den Zähler
            if let Ok(bytes) = &chunk {
                run.count(bytes.len());
            }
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

/// Höchstens so groß wird ein Untertitel; mehr ist kein Untertitel
const MAX_SUBTITLE: usize = 16 * 1024 * 1024;
/// `ffmpeg` liest dafür die ganze Datei; bei 50 GB von der NAS dauert das
const SUBTITLE_TIME: Duration = Duration::from_secs(10 * 60);

/// Untertitel `n` als eigene Datei: Die Nummern zählen hinter den Spuren der Datei weiter.
async fn external(
    file: &std::path::Path,
    info: &MediaInfo,
    n: usize,
) -> ApiResult<crate::subs::External> {
    let Some(i) = n.checked_sub(info.subtitles.len()) else {
        return Err(ApiError::bad_request("invalid_plan"));
    };
    let video = file.to_owned();
    tokio::task::spawn_blocking(move || crate::subs::find(&video).into_iter().nth(i))
        .await
        .map_err(|_| ApiError::INTERNAL)?
        .ok_or(ApiError::not_found("not_found"))
}

/// Textuntertitel `n` einer Datei als WebVTT (`/files/<id>/subtitles/<n>`): für den Browser
/// und für Untertitel als eigene Dateien, die die App selbst über das Bild legt.
pub async fn subtitle(
    State(state): State<AppState>,
    Path((id, n)): Path<(i64, usize)>,
    mut parts: Parts,
) -> ApiResult<Response> {
    super::playback::authorize(&state, &mut parts, Target::File(id)).await?;
    let (library, path, probe): (String, String, Option<String>) = sqlx::query_as(
        "SELECT l.path, f.path, f.probe FROM files f JOIN libraries l ON l.id = f.library_id
         WHERE f.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or(ApiError::not_found("not_found"))?;
    let info = probe
        .and_then(|p| serde_json::from_str::<MediaInfo>(&p).ok())
        .ok_or(ApiError::new(StatusCode::CONFLICT, "not_probed"))?;
    if state.transcoder.encoder.is_none() {
        return Err(UNAVAILABLE);
    }
    let file = state.cfg.media_dir.join(library).join(path);
    let args = if n < info.subtitles.len() {
        subtitle_args(&file, &info, n).map_err(ApiError::bad_request)?
    } else {
        let sub = external(&file, &info, n).await?;
        // VobSub holt die App als Datei (`subtitle_file`)
        if sub.image() {
            return Err(ApiError::bad_request("invalid_plan"));
        }
        external_subtitle_args(&sub.path)
    };
    let Ok(Ok(_permit)) = tokio::time::timeout(
        WAIT_FOR_SLOT,
        state.transcoder.light.clone().acquire_owned(),
    )
    .await
    else {
        return Err(BUSY);
    };
    let run = tokio::process::Command::new("ffmpeg")
        .args(args)
        .stdin(std::process::Stdio::null())
        .stdout(std::process::Stdio::piped())
        .stderr(std::process::Stdio::piped())
        // Bricht der Browser ab, endet auch ffmpeg
        .kill_on_drop(true)
        .output();
    let output = match tokio::time::timeout(SUBTITLE_TIME, run).await {
        Ok(Ok(output)) => output,
        Ok(Err(e)) => {
            tracing::warn!("Untertitel Datei {id}: ffmpeg startet nicht ({e})");
            return Err(UNAVAILABLE);
        }
        Err(_) => {
            tracing::warn!("Untertitel {n} Datei {id}: nach 10 min nicht fertig");
            return Err(FAILED);
        }
    };
    if !output.status.success() || output.stdout.len() > MAX_SUBTITLE {
        let why = String::from_utf8_lossy(&output.stderr[..output.stderr.len().min(4096)]);
        tracing::warn!("Untertitel {n} Datei {id} misslang: {}", why.trim());
        return Err(FAILED);
    }
    Ok((
        [
            (header::CONTENT_TYPE, "text/vtt; charset=utf-8"),
            (header::CACHE_CONTROL, "no-store"),
        ],
        output.stdout,
    )
        .into_response())
}

/// VobSub als eigene Datei für die Apps (`/files/<id>/subtitles/<n>/sub.idx` und `…/sub.sub`):
/// Der Player holt die `.sub` selbst unter derselben Adresse mit anderer Endung.
pub async fn subtitle_file(
    State(state): State<AppState>,
    Path((id, n, name)): Path<(i64, usize, String)>,
    mut parts: Parts,
) -> ApiResult<Response> {
    super::playback::authorize(&state, &mut parts, Target::File(id)).await?;
    let (library, path, probe): (String, String, Option<String>) = sqlx::query_as(
        "SELECT l.path, f.path, f.probe FROM files f JOIN libraries l ON l.id = f.library_id
         WHERE f.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or(ApiError::not_found("not_found"))?;
    let info = probe
        .and_then(|p| serde_json::from_str::<MediaInfo>(&p).ok())
        .ok_or(ApiError::new(StatusCode::CONFLICT, "not_probed"))?;
    let file = state.cfg.media_dir.join(library).join(path);
    let sub = external(&file, &info, n).await?;
    if !sub.image() {
        return Err(ApiError::bad_request("invalid_plan"));
    }
    match name.to_ascii_lowercase().as_str() {
        "sub.idx" => {
            let idx = sub.path.clone();
            let text = tokio::task::spawn_blocking(move || crate::subs::idx_for(&idx, sub.stream))
                .await
                .map_err(|_| ApiError::INTERNAL)?
                .map_err(|_| ApiError::not_found("not_found"))?;
            Ok((
                [
                    (header::CONTENT_TYPE, "text/plain; charset=utf-8"),
                    (header::CACHE_CONTROL, "no-store"),
                ],
                text,
            )
                .into_response())
        }
        "sub.sub" => {
            let lower = sub.path.with_extension("sub");
            let bin = if lower.is_file() {
                lower
            } else {
                sub.path.with_extension("SUB")
            };
            let req = axum::extract::Request::from_parts(parts, axum::body::Body::empty());
            super::titles::serve_file(bin, req, "no-store").await
        }
        _ => Err(ApiError::not_found("not_found")),
    }
}

/// Eine laufende Umwandlung. Endet sie, schreibt sie ins Protokoll, wie lange sie lief,
/// wie viel sie geliefert hat und wie ffmpeg endete.
struct Run {
    id: i64,
    started: Instant,
    bytes: u64,
    child: tokio::process::Child,
    _permit: OwnedSemaphorePermit,
}

impl Run {
    /// Schreibt das Ende ins Protokoll; `why` sagt, warum die Antwort ausblieb.
    fn count(&mut self, bytes: usize) {
        self.bytes += bytes as u64;
    }

    fn note(&mut self, why: &str) {
        let ending = self.ending();
        tracing::warn!("Umwandlung Datei {} {why}: {ending}", self.id);
        // Drop schreibt dann nicht noch einmal
        self.bytes = u64::MAX;
    }

    fn ending(&mut self) -> String {
        let how = match self.child.try_wait() {
            Ok(Some(status)) if status.success() => "ffmpeg fertig".to_owned(),
            Ok(Some(status)) => format!("ffmpeg beendet mit {status}"),
            // Läuft noch: Der Player hat die Verbindung geschlossen (Spulen, Zurück, Abbruch)
            Ok(None) => "Player hat die Verbindung geschlossen".to_owned(),
            Err(e) => format!("Zustand unbekannt ({e})"),
        };
        let mb = self.bytes as f64 / (1024.0 * 1024.0);
        format!(
            "{how}, nach {:.1} s, {mb:.1} MB geliefert",
            self.started.elapsed().as_secs_f64()
        )
    }
}

impl Drop for Run {
    fn drop(&mut self) {
        if self.bytes != u64::MAX {
            let ending = self.ending();
            tracing::info!("Umwandlung Datei {} endet: {ending}", self.id);
        }
    }
}
