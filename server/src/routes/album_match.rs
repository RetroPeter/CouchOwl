//! Ein Album von Hand abgleichen: Treffer von MusicBrainz und TheAudioDB mit Punkten, die
//! Angaben eines Treffers zum Vergleich und das Übernehmen der angehakten Felder.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::meta::album::{self, AlbumDetails, AlbumHit, FIELDS};
use crate::meta::{Keys, SourceError};
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use serde::{Deserialize, Serialize};
use std::collections::HashSet;

#[derive(Deserialize)]
pub struct MatchQuery {
    /// Ohne Angabe: der Name des Albums, wie der Server ihn kennt
    q: Option<String>,
}

#[derive(Serialize)]
pub struct MatchResults {
    query: String,
    candidates: Vec<AlbumHit>,
    errors: Vec<SourceError>,
    /// Alle Quellen für Musik ausgeschaltet
    any_source: bool,
}

async fn local(state: &AppState, id: i64) -> ApiResult<album::Local> {
    album::local(state, id)
        .await?
        .ok_or(ApiError::not_found("not_found"))
}

pub async fn search(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
    Query(q): Query<MatchQuery>,
) -> ApiResult<Json<MatchResults>> {
    let local = local(&state, id).await?;
    let keys = Keys::load(&state.db).await?;
    let query =
        q.q.as_deref()
            .map(str::trim)
            .filter(|q| !q.is_empty())
            .map_or_else(|| local.name.clone(), str::to_owned);
    if query.chars().count() > 200 {
        return Err(ApiError::bad_request("invalid_query"));
    }
    let (candidates, errors) = album::search(&state, &keys, &local, &query).await;
    Ok(Json(MatchResults {
        query,
        candidates,
        errors,
        any_source: keys.musicbrainz() || keys.audiodb().is_some(),
    }))
}

pub async fn preview(
    State(state): State<AppState>,
    _: Admin,
    Path((id, source, remote)): Path<(i64, String, String)>,
) -> ApiResult<Json<AlbumDetails>> {
    local(&state, id).await?;
    let keys = Keys::load(&state.db).await?;
    Ok(Json(album::details(&state, &keys, &source, &remote).await?))
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MatchRequest {
    source: String,
    id: String,
    fields: Vec<String>,
}

pub async fn apply(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
    Json(req): Json<MatchRequest>,
) -> ApiResult<StatusCode> {
    if req.fields.iter().any(|f| !FIELDS.contains(&f.as_str())) {
        return Err(ApiError::bad_request("invalid_field"));
    }
    let local = local(&state, id).await?;
    let keys = Keys::load(&state.db).await?;
    let details = album::details(&state, &keys, &req.source, &req.id).await?;
    let fields: HashSet<&str> = req.fields.iter().map(String::as_str).collect();
    album::apply(&state, &keys, &local, &details, &fields, false).await?;
    Ok(StatusCode::NO_CONTENT)
}
