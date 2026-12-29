//! Musik für die App: Alben, Künstler, Stücke und ihre Dateien.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::routes::playback::{self, Target};
use crate::routes::titles::serve;
use crate::state::AppState;
use axum::Json;
use axum::extract::{FromRequestParts, Path, Request, State};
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

pub async fn albums(State(state): State<AppState>, _: CurrentUser) -> ApiResult<Json<Vec<Album>>> {
    Ok(Json(
        sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "{ALBUM} ORDER BY a.artist COLLATE NOCASE, a.year, a.name COLLATE NOCASE"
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
}

#[derive(Serialize)]
pub struct AlbumDetail {
    #[serde(flatten)]
    album: Album,
    tracks_list: Vec<Track>,
}

pub async fn album(
    State(state): State<AppState>,
    _: CurrentUser,
    Path(id): Path<i64>,
) -> ApiResult<Json<AlbumDetail>> {
    let album: Album = sqlx::query_as(sqlx::AssertSqlSafe(format!("{ALBUM} WHERE a.id = ?")))
        .bind(id)
        .fetch_optional(&state.db)
        .await?
        .ok_or(ApiError::not_found("not_found"))?;
    let tracks_list = sqlx::query_as(
        "SELECT id, title, artist, disc_no, track_no, duration_s, codec FROM tracks
         WHERE album_id = ? ORDER BY disc_no, track_no IS NULL, track_no, path",
    )
    .bind(id)
    .fetch_all(&state.db)
    .await?;
    Ok(Json(AlbumDetail { album, tracks_list }))
}

pub async fn cover(
    State(state): State<AppState>,
    _: CurrentUser,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    let found: Option<(String, Option<String>, Option<String>)> = sqlx::query_as(
        "SELECT l.path, a.cover, a.cover_dl FROM albums a JOIN libraries l ON l.id = a.library_id
         WHERE a.id = ?",
    )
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

/// Das Stück selbst, unverändert. Zugang mit Anmeldung oder Karte, wie bei Filmen.
pub async fn stream(
    State(state): State<AppState>,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    let (mut parts, body) = req.into_parts();
    if !playback::ticket_allows(&state, &parts, Target::Track(id)) {
        CurrentUser::from_request_parts(&mut parts, &state).await?;
    }
    let found = sqlx::query_as(
        "SELECT l.path, t.path FROM tracks t JOIN libraries l ON l.id = t.library_id
         WHERE t.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?;
    serve(&state, found, Request::from_parts(parts, body), "no-store").await
}
