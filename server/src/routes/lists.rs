//! Favoriten und Playlists, je Konto.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, State};
use axum::http::StatusCode;
use serde::{Deserialize, Serialize};

const NOT_FOUND: ApiError = ApiError::new(StatusCode::NOT_FOUND, "not_found");

/// So lang darf der Name einer Playlist sein
const MAX_NAME: usize = 100;

#[derive(Deserialize)]
pub struct OnRequest {
    on: bool,
}

/// Ein Stück in einer Liste, mit dem Album für das Cover
#[derive(Serialize, sqlx::FromRow)]
pub struct ListTrack {
    pub id: i64,
    title: String,
    artist: String,
    pub album_id: i64,
    album: String,
    duration_s: Option<f64>,
    codec: Option<String>,
    track_gain: Option<f64>,
    album_gain: Option<f64>,
}

pub const LIST_TRACK: &str =
    "SELECT t.id, t.title, t.artist, t.album_id, COALESCE(a.name_web, a.name) AS album,
    t.duration_s, t.codec, t.track_gain, t.album_gain
    FROM tracks t JOIN albums a ON a.id = t.album_id";

/// Setzt oder entfernt einen Favoriten. [column] ist `title_id` oder `track_id`, [table]
/// die Tabelle, in der es den Eintrag geben muss.
async fn favorite(
    state: &AppState,
    user: i64,
    column: &'static str,
    table: &'static str,
    id: i64,
    on: bool,
) -> ApiResult<StatusCode> {
    if on {
        let done = sqlx::query(sqlx::AssertSqlSafe(format!(
            "INSERT INTO favorites (user_id, {column}, added_at)
             SELECT ?1, id, ?3 FROM {table} WHERE id = ?2
             ON CONFLICT DO NOTHING"
        )))
        .bind(user)
        .bind(id)
        .bind(now())
        .execute(&state.db)
        .await?;
        let exists = done.rows_affected() > 0
            || sqlx::query_scalar::<_, i64>(sqlx::AssertSqlSafe(format!(
                "SELECT id FROM {table} WHERE id = ?"
            )))
            .bind(id)
            .fetch_optional(&state.db)
            .await?
            .is_some();
        if !exists {
            return Err(NOT_FOUND);
        }
    } else {
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "DELETE FROM favorites WHERE user_id = ? AND {column} = ?"
        )))
        .bind(user)
        .bind(id)
        .execute(&state.db)
        .await?;
    }
    Ok(StatusCode::NO_CONTENT)
}

pub async fn put_title_favorite(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
    Json(req): Json<OnRequest>,
) -> ApiResult<StatusCode> {
    favorite(&state, user.id, "title_id", "titles", id, req.on).await
}

pub async fn put_track_favorite(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
    Json(req): Json<OnRequest>,
) -> ApiResult<StatusCode> {
    favorite(&state, user.id, "track_id", "tracks", id, req.on).await
}

/// Die Lieblingslieder, die zuletzt markierten zuerst
pub async fn favorite_tracks(
    State(state): State<AppState>,
    user: CurrentUser,
) -> ApiResult<Json<Vec<ListTrack>>> {
    Ok(Json(
        sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "{LIST_TRACK} JOIN favorites f ON f.track_id = t.id
             WHERE f.user_id = ? ORDER BY f.added_at DESC, t.title"
        )))
        .bind(user.id)
        .fetch_all(&state.db)
        .await?,
    ))
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Playlist {
    id: i64,
    name: String,
    count: i64,
}

#[derive(Deserialize)]
pub struct NameRequest {
    name: String,
}

fn valid_name(name: &str) -> ApiResult<&str> {
    let name = name.trim();
    if name.is_empty() || name.chars().count() > MAX_NAME {
        return Err(ApiError::bad_request("invalid_name"));
    }
    Ok(name)
}

pub async fn playlists(
    State(state): State<AppState>,
    user: CurrentUser,
) -> ApiResult<Json<Vec<Playlist>>> {
    Ok(Json(
        sqlx::query_as(
            "SELECT p.id, p.name,
                (SELECT COUNT(*) FROM playlist_tracks t WHERE t.playlist_id = p.id) AS count
             FROM playlists p WHERE p.user_id = ? ORDER BY p.name COLLATE NOCASE",
        )
        .bind(user.id)
        .fetch_all(&state.db)
        .await?,
    ))
}

#[derive(Serialize)]
pub struct Created {
    id: i64,
}

pub async fn create_playlist(
    State(state): State<AppState>,
    user: CurrentUser,
    Json(req): Json<NameRequest>,
) -> ApiResult<(StatusCode, Json<Created>)> {
    let id = sqlx::query("INSERT INTO playlists (user_id, name, created_at) VALUES (?, ?, ?)")
        .bind(user.id)
        .bind(valid_name(&req.name)?)
        .bind(now())
        .execute(&state.db)
        .await?
        .last_insert_rowid();
    Ok((StatusCode::CREATED, Json(Created { id })))
}

/// Die eigene Playlist; fremde gibt es für dieses Konto nicht
async fn own(state: &AppState, user: i64, id: i64) -> ApiResult<String> {
    sqlx::query_scalar("SELECT name FROM playlists WHERE id = ? AND user_id = ?")
        .bind(id)
        .bind(user)
        .fetch_optional(&state.db)
        .await?
        .ok_or(NOT_FOUND)
}

#[derive(Serialize)]
pub struct PlaylistDetail {
    id: i64,
    name: String,
    tracks: Vec<ListTrack>,
}

pub async fn playlist(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
) -> ApiResult<Json<PlaylistDetail>> {
    let name = own(&state, user.id, id).await?;
    let tracks = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "{LIST_TRACK} JOIN playlist_tracks p ON p.track_id = t.id
         WHERE p.playlist_id = ? ORDER BY p.ord"
    )))
    .bind(id)
    .fetch_all(&state.db)
    .await?;
    Ok(Json(PlaylistDetail { id, name, tracks }))
}

pub async fn rename_playlist(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
    Json(req): Json<NameRequest>,
) -> ApiResult<StatusCode> {
    own(&state, user.id, id).await?;
    sqlx::query("UPDATE playlists SET name = ? WHERE id = ?")
        .bind(valid_name(&req.name)?)
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

pub async fn delete_playlist(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
) -> ApiResult<StatusCode> {
    own(&state, user.id, id).await?;
    sqlx::query("DELETE FROM playlists WHERE id = ?")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Deserialize)]
pub struct TrackRequest {
    track_id: i64,
}

/// Hängt ein Stück ans Ende der Playlist
pub async fn add_track(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
    Json(req): Json<TrackRequest>,
) -> ApiResult<StatusCode> {
    own(&state, user.id, id).await?;
    let done = sqlx::query(
        "INSERT INTO playlist_tracks (playlist_id, ord, track_id)
         SELECT ?1, COALESCE((SELECT MAX(ord) FROM playlist_tracks WHERE playlist_id = ?1), -1)
                + 1, id
         FROM tracks WHERE id = ?2",
    )
    .bind(id)
    .bind(req.track_id)
    .execute(&state.db)
    .await?;
    if done.rows_affected() == 0 {
        return Err(NOT_FOUND);
    }
    Ok(StatusCode::NO_CONTENT)
}

/// Nimmt das Stück an Stelle [index] (ab 0, in der Reihenfolge der Liste) heraus
pub async fn remove_track(
    State(state): State<AppState>,
    user: CurrentUser,
    Path((id, index)): Path<(i64, i64)>,
) -> ApiResult<StatusCode> {
    own(&state, user.id, id).await?;
    // SQLite nähme eine negative Stelle als 0 und löschte das erste Stück
    if index < 0 {
        return Err(NOT_FOUND);
    }
    sqlx::query(
        "DELETE FROM playlist_tracks WHERE playlist_id = ?1 AND ord =
            (SELECT ord FROM playlist_tracks WHERE playlist_id = ?1 ORDER BY ord
             LIMIT 1 OFFSET ?2)",
    )
    .bind(id)
    .bind(index)
    .execute(&state.db)
    .await?;
    Ok(StatusCode::NO_CONTENT)
}
