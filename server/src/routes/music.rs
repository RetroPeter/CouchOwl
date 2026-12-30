//! Musik für die App: Alben, Künstler, Stücke und ihre Dateien.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::routes::playback::{self, Target};
use crate::routes::titles::serve;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, Request, State};
use axum::response::Response;
use serde::Serialize;

#[derive(Serialize, sqlx::FromRow)]
pub struct Album {
    id: i64,
    name: String,
    artist: String,
    year: Option<i64>,
    has_cover: bool,
    tracks: i64,
    /// Seit wann der Server das Album kennt, für „Neu in der Sammlung“
    added_at: i64,
}

const ALBUM: &str = "SELECT a.id, a.name, a.artist, a.year, (a.cover IS NOT NULL OR a.cover_dl IS NOT NULL) AS has_cover,
    (SELECT COUNT(*) FROM tracks t WHERE t.album_id = a.id) AS tracks, a.added_at
    FROM albums a";

pub async fn albums(
    State(state): State<AppState>,
    user: CurrentUser,
) -> ApiResult<Json<Vec<Album>>> {
    Ok(Json(
        sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "{ALBUM} WHERE {} ORDER BY a.artist COLLATE NOCASE, a.year, a.name COLLATE NOCASE",
            user.sees_library("a.library_id")
        )))
        .fetch_all(&state.db)
        .await?,
    ))
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Track {
    id: i64,
    title: String,
    artist: String,
    disc_no: i64,
    track_no: Option<i64>,
    duration_s: Option<f64>,
    codec: Option<String>,
    track_gain: Option<f64>,
    album_gain: Option<f64>,
}

#[derive(Serialize)]
pub struct AlbumDetail {
    #[serde(flatten)]
    album: Album,
    tracks_list: Vec<Track>,
}

pub async fn album(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
) -> ApiResult<Json<AlbumDetail>> {
    let album: Album = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "{ALBUM} WHERE a.id = ? AND {}",
        user.sees_library("a.library_id")
    )))
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or(ApiError::not_found("not_found"))?;
    let tracks_list = sqlx::query_as(
        "SELECT id, title, artist, disc_no, track_no, duration_s, codec, track_gain, album_gain
         FROM tracks
         WHERE album_id = ? ORDER BY disc_no, track_no IS NULL, track_no, path",
    )
    .bind(id)
    .fetch_all(&state.db)
    .await?;
    Ok(Json(AlbumDetail { album, tracks_list }))
}

pub async fn cover(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    let found: Option<(String, Option<String>, Option<String>)> =
        sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "SELECT l.path, a.cover, a.cover_dl FROM albums a JOIN libraries l ON l.id = a.library_id
             WHERE a.id = ? AND {}",
            user.sees_library("a.library_id")
        )))
    .bind(id)
    .fetch_optional(&state.db)
    .await?;
    match found {
        // Kein Bild im Ordner: das aus dem Musikstück gelesene
        Some((_, None, Some(stored))) => {
            super::metadata::serve_stored(&state, &stored, req, "private, no-cache").await
        }
        Some((library, local, _)) => {
            serve(&state, Some((library, local)), req, "private, no-cache").await
        }
        None => Err(crate::error::ApiError::not_found("not_found")),
    }
}

/// Größte `.lrc`-Datei, die der Server liest
const MAX_LRC: u64 = 256 * 1024;

#[derive(Serialize)]
pub struct Lyrics {
    /// `null`: keiner gefunden
    text: Option<String>,
    /// Mit Zeitmarken „[01:23.45]“ je Zeile (aus einer `.lrc`-Datei)
    synced: bool,
}

/// Liedtext eines Stücks: aus einer `.lrc`-Datei gleichen Namens daneben, sonst aus den Tags.
pub async fn lyrics(
    State(state): State<AppState>,
    _: CurrentUser,
    Path(id): Path<i64>,
) -> ApiResult<Json<Lyrics>> {
    let (library, path): (String, String) = sqlx::query_as(
        "SELECT l.path, t.path FROM tracks t JOIN libraries l ON l.id = t.library_id
         WHERE t.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or(ApiError::not_found("not_found"))?;
    let file = state.cfg.media_dir.join(library).join(path);
    let lrc = file.with_extension("lrc");
    let from_file = match tokio::fs::metadata(&lrc).await {
        Ok(m) if m.is_file() && m.len() <= MAX_LRC => tokio::fs::read_to_string(&lrc)
            .await
            .ok()
            .filter(|t| !t.trim().is_empty()),
        _ => None,
    };
    let text = match from_file {
        Some(text) => Some(text),
        None => crate::probe::lyrics(&file).await,
    };
    // Zeitmarken stehen am Zeilenanfang: „[mm:ss“
    let synced = text.as_deref().is_some_and(|t| {
        t.lines().any(|l| {
            let b = l.trim_start().as_bytes();
            b.len() > 3
                && b[0] == b'['
                && b[1].is_ascii_digit()
                && b[2].is_ascii_digit()
                && b[3] == b':'
        })
    });
    Ok(Json(Lyrics { text, synced }))
}

/// Das Stück selbst, unverändert. Zugang mit Anmeldung oder Karte, wie bei Filmen.
pub async fn stream(
    State(state): State<AppState>,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    let (mut parts, body) = req.into_parts();
    playback::authorize(&state, &mut parts, Target::Track(id)).await?;
    let found = sqlx::query_as(
        "SELECT l.path, t.path FROM tracks t JOIN libraries l ON l.id = t.library_id
         WHERE t.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?;
    serve(&state, found, Request::from_parts(parts, body), "no-store").await
}
