//! Wiedergabe: Karte für den Player, Stand je Datei, Gesehen, Merkliste und „Weiterschauen“.

use crate::auth::{CurrentUser, random_token};
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::extract::{FromRequestParts, Path, State};
use axum::http::StatusCode;
use axum::http::request::Parts;
use serde::{Deserialize, Serialize};
use std::collections::HashMap;

/// So lange gilt eine Karte: lang genug für jeden Film samt Pausen
const TICKET_TTL: i64 = 12 * 60 * 60;
/// Ab diesem Anteil der Laufzeit gilt eine Datei als gesehen (der Rest ist Abspann)
const SEEN_AT: f64 = 0.9;
/// Mehr Karten hält der Server nicht vor; die mit der kürzesten Restzeit weicht
const MAX_TICKETS: usize = 10_000;
/// Kopfzeile, in der die App die Karte schickt
pub const TICKET_HEADER: &str = "x-stream-ticket";

const NOT_FOUND: ApiError = ApiError::not_found("not_found");

/// Wofür eine Karte gilt. Filme, Extras und Musik zählen ihre Nummern getrennt.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Target {
    File(i64),
    Extra(i64),
    Track(i64),
}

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
    user: CurrentUser,
    Path(file): Path<i64>,
) -> ApiResult<Json<Ticket>> {
    issue(&state, &user, Target::File(file)).await
}

pub async fn extra_ticket(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(extra): Path<i64>,
) -> ApiResult<Json<Ticket>> {
    issue(&state, &user, Target::Extra(extra)).await
}

pub async fn track_ticket(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(track): Path<i64>,
) -> ApiResult<Json<Ticket>> {
    issue(&state, &user, Target::Track(track)).await
}

async fn issue(state: &AppState, user: &CurrentUser, target: Target) -> ApiResult<Json<Ticket>> {
    if !sees(state, user, target).await? {
        return Err(NOT_FOUND);
    }
    let ticket = random_token();
    let mut tickets = state.tickets.lock().map_err(|_| ApiError::INTERNAL)?;
    remember(&mut tickets, crate::auth::digest(&ticket), target, now());
    Ok(Json(Ticket {
        ticket,
        expires_in: TICKET_TTL,
    }))
}

/// Legt eine Karte ab. Abgelaufene fliegen dabei hinaus; ist die Obergrenze erreicht,
/// weicht die mit der kürzesten Restzeit. So kann ein angemeldetes Konto den
/// Arbeitsspeicher nicht mit Karten füllen.
fn remember(tickets: &mut HashMap<String, (Target, i64)>, digest: String, file: Target, now: i64) {
    tickets.retain(|_, (_, expires)| *expires > now);
    if tickets.len() >= MAX_TICKETS {
        let oldest = tickets
            .iter()
            .min_by_key(|(_, (_, expires))| *expires)
            .map(|(key, _)| key.clone());
        if let Some(key) = oldest {
            tickets.remove(&key);
        }
    }
    tickets.insert(digest, (file, now + TICKET_TTL));
}

/// Darf das Konto die Datei sehen? Gibt es sie nicht, ebenfalls nein.
pub async fn sees(state: &AppState, user: &CurrentUser, target: Target) -> ApiResult<bool> {
    let sql = match target {
        Target::File(_) => format!(
            "SELECT 1 FROM files f JOIN titles t ON t.id = f.title_id WHERE f.id = ? AND {}",
            user.sees_title("t")
        ),
        Target::Extra(_) => format!(
            "SELECT 1 FROM extras x JOIN titles t ON t.id = x.title_id WHERE x.id = ? AND {}",
            user.sees_title("t")
        ),
        Target::Track(_) => format!(
            "SELECT 1 FROM tracks k WHERE k.id = ? AND {}",
            user.sees_library("k.library_id")
        ),
    };
    let (Target::File(id) | Target::Extra(id) | Target::Track(id)) = target;
    Ok(sqlx::query_scalar::<_, i64>(sqlx::AssertSqlSafe(sql))
        .bind(id)
        .fetch_optional(&state.db)
        .await?
        .is_some())
}

/// Zugang zu einer Datei: eine Karte für genau sie, sonst eine Anmeldung, deren Konto
/// sie sehen darf.
pub async fn authorize(state: &AppState, parts: &mut Parts, target: Target) -> ApiResult<()> {
    if ticket_allows(state, parts, target) {
        return Ok(());
    }
    let user = CurrentUser::from_request_parts(parts, state).await?;
    if sees(state, &user, target).await? {
        Ok(())
    } else {
        Err(NOT_FOUND)
    }
}

/// Ob die Anfrage eine gültige Karte für diese Datei trägt: in der Kopfzeile, im Browser
/// (dort kann ein Video keine Kopfzeilen schicken) als `?ticket=`.
fn ticket_allows(state: &AppState, parts: &Parts, file: Target) -> bool {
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
    /// Ab diesem Anteil gilt die Datei als gesehen (Einstellung der App, 0,5 bis 1)
    seen_at: Option<f64>,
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
    let seen_at = req
        .seen_at
        .filter(|a| (0.5..=1.0).contains(a))
        .unwrap_or(SEEN_AT);
    let seen = req
        .duration_s
        .is_some_and(|d| d > 0.0 && req.position_s >= d * seen_at);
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
    /// Nur diese Datei (eine Folge); gehört sie nicht zum Titel, ändert sich nichts
    file: Option<i64>,
}

/// Markiert alle Dateien eines Titels, einer Staffel oder eine einzelne Datei als gesehen oder
/// ungesehen.
pub async fn put_seen(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(title): Path<i64>,
    Json(req): Json<SeenRequest>,
) -> ApiResult<StatusCode> {
    let done = sqlx::query(
        "INSERT INTO progress (user_id, file_id, position_s, seen, updated_at)
         SELECT ?1, f.id, 0, ?3, ?5 FROM files f LEFT JOIN episodes e ON e.id = f.episode_id
         WHERE f.title_id = ?2 AND (?4 IS NULL OR e.season = ?4) AND (?6 IS NULL OR f.id = ?6)
         ON CONFLICT (user_id, file_id) DO UPDATE SET
            position_s = 0, seen = excluded.seen, updated_at = excluded.updated_at",
    )
    .bind(user.id)
    .bind(title)
    .bind(req.seen)
    .bind(req.season)
    .bind(now())
    .bind(req.file)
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
    pub file_id: i64,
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
    let rows: Vec<Resume> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT p.file_id, f.title_id, p.position_s, p.duration_s, e.id AS episode_id,
                e.season, e.episode, e.name AS episode_name,
                e.thumb IS NOT NULL AS has_thumb
         FROM progress p JOIN files f ON f.id = p.file_id
              JOIN titles t ON t.id = f.title_id
              LEFT JOIN episodes e ON e.id = f.episode_id
         WHERE p.user_id = ? AND p.position_s > 0 AND NOT p.seen AND t.missing_since IS NULL
           AND {}
         ORDER BY p.updated_at DESC LIMIT 100",
        user.sees_title("t")
    )))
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

/// Nimmt einen Titel aus „Weiterschauen“: Die Stellen seiner Dateien beginnen wieder von
/// vorn. Was gesehen ist, bleibt gesehen.
pub async fn remove_continue(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(title): Path<i64>,
) -> ApiResult<StatusCode> {
    sqlx::query(
        "UPDATE progress SET position_s = 0, updated_at = ?3
         WHERE user_id = ?1 AND position_s > 0
           AND file_id IN (SELECT id FROM files WHERE title_id = ?2)",
    )
    .bind(user.id)
    .bind(title)
    .bind(now())
    .execute(&state.db)
    .await?;
    Ok(StatusCode::NO_CONTENT)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tickets_stay_bounded_and_expire() {
        let mut tickets = HashMap::new();
        for i in 0..MAX_TICKETS as i64 + 5 {
            remember(&mut tickets, format!("karte-{i}"), Target::File(1), i);
        }
        assert_eq!(tickets.len(), MAX_TICKETS);
        // Die ältesten sind gewichen, die jüngste ist da
        assert!(!tickets.contains_key("karte-0") && !tickets.contains_key("karte-4"));
        assert!(tickets.contains_key(&format!("karte-{}", MAX_TICKETS + 4)));
        // Nach Ablauf aller Karten bleibt nur die neue
        remember(
            &mut tickets,
            "spät".into(),
            Target::Track(2),
            MAX_TICKETS as i64 + TICKET_TTL + 10,
        );
        assert_eq!(tickets.len(), 1);
    }
}
