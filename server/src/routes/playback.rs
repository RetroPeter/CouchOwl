//! Wiedergabe: Karte für den Player, Stand je Datei, Gesehen, Merkliste und „Weiterschauen“.

use crate::auth::{CurrentUser, random_token};
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, State};
use axum::http::StatusCode;
use axum::http::request::Parts;
use serde::{Deserialize, Serialize};

/// So lange gilt eine Karte: lang genug für jeden Film samt Pausen
const TICKET_TTL: i64 = 12 * 60 * 60;
/// Ab diesem Anteil der Laufzeit gilt eine Datei als gesehen (der Rest ist Abspann)
const SEEN_AT: f64 = 0.9;
/// Kopfzeile, in der die App die Karte schickt
pub const TICKET_HEADER: &str = "x-stream-ticket";

const NOT_FOUND: ApiError = ApiError::not_found("not_found");

#[derive(Serialize)]
pub struct Ticket {
    ticket: String,
    expires_in: i64,
}

/// Stellt eine Karte für genau eine Datei aus. Der Player kann sein Zugriffstoken während
/// des Films nicht erneuern; die Karte gilt deshalb länger, öffnet aber nur diese Datei.
// shortcut: Karten liegen im Arbeitsspeicher und verfallen mit einem Neustart des Servers
// (die App holt dann eine neue); in die Datenbank, sobald mehrere Server-Prozesse laufen.
pub async fn ticket(
    State(state): State<AppState>,
    _: CurrentUser,
    Path(file): Path<i64>,
) -> ApiResult<Json<Ticket>> {
    sqlx::query_scalar::<_, i64>("SELECT id FROM files WHERE id = ?")
        .bind(file)
        .fetch_optional(&state.db)
        .await?
        .ok_or(NOT_FOUND)?;
    let ticket = random_token();
    let t = now();
    let mut tickets = state.tickets.lock().map_err(|_| ApiError::INTERNAL)?;
    tickets.retain(|_, (_, expires)| *expires > t);
    tickets.insert(crate::auth::digest(&ticket), (file, t + TICKET_TTL));
    Ok(Json(Ticket {
        ticket,
        expires_in: TICKET_TTL,
    }))
}

/// Ob die Anfrage eine gültige Karte für diese Datei trägt: in der Kopfzeile, im Browser
/// (dort kann ein Video keine Kopfzeilen schicken) als `?ticket=`.
pub fn ticket_allows(state: &AppState, parts: &Parts, file: i64) -> bool {
    let from_query = || {
        parts
            .uri
            .query()?
            .split('&')
            .find_map(|pair| pair.strip_prefix("ticket="))
    };
    let Some(ticket) = parts
        .headers
        .get(TICKET_HEADER)
        .and_then(|v| v.to_str().ok())
        .or_else(from_query)
    else {
        return false;
    };
    state.tickets.lock().is_ok_and(|tickets| {
        tickets
            .get(&crate::auth::digest(ticket))
            .is_some_and(|(allowed, expires)| *allowed == file && *expires > now())
    })
}

#[derive(Deserialize)]
pub struct ProgressRequest {
    position_s: f64,
    duration_s: Option<f64>,
}

/// Merkt die Stelle einer Datei. Kurz vor dem Ende gilt sie als gesehen und beginnt beim
/// nächsten Mal von vorn.
pub async fn put_progress(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(file): Path<i64>,
    Json(req): Json<ProgressRequest>,
) -> ApiResult<StatusCode> {
    let valid = |v: f64| v.is_finite() && (0.0..=1e7).contains(&v);
    if !valid(req.position_s) || req.duration_s.is_some_and(|d| !valid(d)) {
        return Err(ApiError::bad_request("invalid_position"));
    }
    let seen = req
        .duration_s
        .is_some_and(|d| d > 0.0 && req.position_s >= d * SEEN_AT);
    let done = sqlx::query(
        "INSERT INTO progress (user_id, file_id, position_s, duration_s, seen, updated_at)
         SELECT ?1, id, ?3, ?4, ?5, ?6 FROM files WHERE id = ?2
         ON CONFLICT (user_id, file_id) DO UPDATE SET
            position_s = excluded.position_s,
            duration_s = COALESCE(excluded.duration_s, duration_s),
            seen = MAX(seen, excluded.seen),
            updated_at = excluded.updated_at",
    )
    .bind(user.id)
    .bind(file)
    .bind(if seen { 0.0 } else { req.position_s })
    .bind(req.duration_s)
    .bind(seen)
    .bind(now())
    .execute(&state.db)
    .await?;
    if done.rows_affected() == 0 {
        return Err(NOT_FOUND);
    }
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Deserialize)]
pub struct SeenRequest {
    seen: bool,
    /// Nur diese Staffel einer Serie; ohne Angabe der ganze Titel
    season: Option<i64>,
}

/// Markiert alle Dateien eines Titels oder einer Staffel als gesehen oder ungesehen.
pub async fn put_seen(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(title): Path<i64>,
    Json(req): Json<SeenRequest>,
) -> ApiResult<StatusCode> {
    let done = sqlx::query(
        "INSERT INTO progress (user_id, file_id, position_s, seen, updated_at)
         SELECT ?1, f.id, 0, ?3, ?5 FROM files f LEFT JOIN episodes e ON e.id = f.episode_id
         WHERE f.title_id = ?2 AND (?4 IS NULL OR e.season = ?4)
         ON CONFLICT (user_id, file_id) DO UPDATE SET
            position_s = 0, seen = excluded.seen, updated_at = excluded.updated_at",
    )
    .bind(user.id)
    .bind(title)
    .bind(req.seen)
    .bind(req.season)
    .bind(now())
    .execute(&state.db)
    .await?;
    if done.rows_affected() == 0 {
        return Err(NOT_FOUND);
    }
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Deserialize)]
pub struct WatchlistRequest {
    on: bool,
}

pub async fn put_watchlist(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(title): Path<i64>,
    Json(req): Json<WatchlistRequest>,
) -> ApiResult<StatusCode> {
    let done = if req.on {
        sqlx::query(
            "INSERT INTO watchlist (user_id, title_id, added_at)
             SELECT ?1, id, ?3 FROM titles WHERE id = ?2
             ON CONFLICT (user_id, title_id) DO NOTHING",
        )
        .bind(user.id)
        .bind(title)
        .bind(now())
        .execute(&state.db)
        .await?
        .rows_affected()
            > 0
            || sqlx::query_scalar::<_, i64>("SELECT id FROM titles WHERE id = ?")
                .bind(title)
                .fetch_optional(&state.db)
                .await?
                .is_some()
    } else {
        sqlx::query("DELETE FROM watchlist WHERE user_id = ? AND title_id = ?")
            .bind(user.id)
            .bind(title)
            .execute(&state.db)
            .await?;
        true
    };
    if !done {
        return Err(NOT_FOUND);
    }
    Ok(StatusCode::NO_CONTENT)
}

/// Eine angefangene Datei für „Weiterschauen“.
#[derive(Serialize, sqlx::FromRow)]
pub struct Resume {
    file_id: i64,
    title_id: i64,
    position_s: f64,
    duration_s: Option<f64>,
    /// Bei Serien die Folge
    episode_id: Option<i64>,
    season: Option<i64>,
    episode: Option<i64>,
    episode_name: Option<String>,
    has_thumb: bool,
}

/// Angefangene Titel, zuletzt geschaute zuerst; je Titel nur die jüngste Datei.
pub async fn continue_watching(
    State(state): State<AppState>,
    user: CurrentUser,
) -> ApiResult<Json<Vec<Resume>>> {
    let rows: Vec<Resume> = sqlx::query_as(
        "SELECT p.file_id, f.title_id, p.position_s, p.duration_s, e.id AS episode_id,
                e.season, e.episode, e.name AS episode_name,
                e.thumb IS NOT NULL AS has_thumb
         FROM progress p JOIN files f ON f.id = p.file_id
              JOIN titles t ON t.id = f.title_id
              LEFT JOIN episodes e ON e.id = f.episode_id
         WHERE p.user_id = ? AND p.position_s > 0 AND NOT p.seen AND t.missing_since IS NULL
         ORDER BY p.updated_at DESC LIMIT 100",
    )
    .bind(user.id)
    .fetch_all(&state.db)
    .await?;
    let mut titles = std::collections::HashSet::new();
    Ok(Json(
        rows.into_iter()
            .filter(|r| titles.insert(r.title_id))
            .take(20)
            .collect(),
    ))
}
