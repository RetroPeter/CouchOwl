//! „Für dich gemischt“: Mischungen aus der eigenen Musik, je Konto. Grundlage ist, was das
//! Konto gehört hat (`track_plays`); ohne Hörverlauf gibt es Genre-Mix und „Noch nie
//! gehört“. Die Reihenfolge wechselt einmal am Tag.

use super::lists::{LIST_TRACK, ListTrack};
use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, State};
use axum::http::StatusCode;
use serde::Serialize;
use std::collections::HashMap;
use std::sync::{LazyLock, Mutex};

/// So viele Stücke hat eine Mischung höchstens
const MIX_LEN: i64 = 50;
/// Weniger Stücke: Die Mischung wird nicht angeboten
const MIX_MIN: i64 = 10;
const DAY: i64 = 86_400;

#[derive(Clone, Copy, PartialEq)]
enum Kind {
    /// Stücke aus dem Lieblingsgenre
    Genre,
    /// Meistgehört der letzten 90 Tage
    Often,
    /// Alben, die früher gehört wurden, aber seit 60 Tagen nicht mehr
    Old,
    /// Alben, die noch nie gehört wurden
    New,
}

impl Kind {
    const ALL: [Self; 4] = [Self::Genre, Self::Often, Self::Old, Self::New];

    const fn id(self) -> &'static str {
        match self {
            Self::Genre => "genre",
            Self::Often => "often",
            Self::Old => "old",
            Self::New => "new",
        }
    }

    fn of(id: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|k| k.id() == id)
    }
}

/// Das Genre, das das Konto im letzten Jahr am meisten gehört hat; ohne Hörverlauf das
/// häufigste der Sammlung.
async fn favourite_genre(state: &AppState, user: &CurrentUser) -> ApiResult<Option<String>> {
    let heard: Option<String> = sqlx::query_scalar(sqlx::AssertSqlSafe(format!(
        "SELECT t.genre FROM track_plays p JOIN tracks t ON t.id = p.track_id
         WHERE p.user_id = ? AND p.played_at > ? AND t.genre IS NOT NULL AND {}
         GROUP BY t.genre ORDER BY COUNT(*) DESC LIMIT 1",
        user.sees_library("t.library_id")
    )))
    .bind(user.id)
    .bind(now() - 365 * DAY)
    .fetch_optional(&state.db)
    .await?;
    if heard.is_some() {
        return Ok(heard);
    }
    Ok(sqlx::query_scalar(sqlx::AssertSqlSafe(format!(
        "SELECT genre FROM tracks t WHERE genre IS NOT NULL AND {}
         GROUP BY genre ORDER BY COUNT(*) DESC LIMIT 1",
        user.sees_library("t.library_id")
    )))
    .fetch_optional(&state.db)
    .await?)
}

/// Die Stücke einer Mischung, gemischt mit einer Zahl, die einen Tag lang gleich bleibt
async fn tracks(
    state: &AppState,
    user: &CurrentUser,
    kind: Kind,
    genre: Option<&str>,
) -> ApiResult<Vec<ListTrack>> {
    let seed = now() / DAY + user.id * 7919;
    // Bleibt mit Nummern unter 2^32 im Bereich ganzer 64-Bit-Zahlen
    let shuffle = "((t.id * 2654435761 + p.seed) % 4294967296)";
    let visible = user.sees_library("t.library_id");
    let (filter, order) = match kind {
        Kind::Genre => ("t.genre = p.genre".to_owned(), shuffle.to_owned()),
        Kind::Often => (
            "t.id IN (SELECT track_id FROM track_plays WHERE user_id = p.user AND played_at > p.d90)"
                .to_owned(),
            format!(
                "(SELECT COUNT(*) FROM track_plays x WHERE x.track_id = t.id AND x.user_id = p.user
                  AND x.played_at > p.d90) DESC, {shuffle}"
            ),
        ),
        Kind::Old => (
            "t.album_id IN (SELECT t2.album_id FROM track_plays x JOIN tracks t2 ON t2.id = x.track_id
                 WHERE x.user_id = p.user GROUP BY t2.album_id HAVING MAX(x.played_at) < p.d60)"
                .to_owned(),
            shuffle.to_owned(),
        ),
        Kind::New => (
            "t.album_id NOT IN (SELECT t2.album_id FROM track_plays x
                 JOIN tracks t2 ON t2.id = x.track_id WHERE x.user_id = p.user)"
                .to_owned(),
            shuffle.to_owned(),
        ),
    };
    // Die Werte heißen in `p`; jede Mischung nimmt davon, was sie braucht
    let mut list: Vec<ListTrack> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "WITH p AS (SELECT ? AS user, ? AS seed, ? AS genre, ? AS d90, ? AS d60)
         {LIST_TRACK} CROSS JOIN p WHERE {filter} AND {visible} ORDER BY {order} LIMIT {MIX_LEN}"
    )))
    .bind(user.id)
    .bind(seed)
    .bind(genre)
    .bind(now() - 90 * DAY)
    .bind(now() - 60 * DAY)
    .fetch_all(&state.db)
    .await?;
    // Meistgehört: die Auswahl nach Häufigkeit, die Reihenfolge trotzdem gemischt
    if kind == Kind::Often {
        list.sort_by_key(|t| (t.id.wrapping_mul(2_654_435_761) + seed) % 4_294_967_296);
    }
    Ok(list)
}

#[derive(Serialize)]
pub struct Mix {
    kind: &'static str,
    /// Beim Genre-Mix der Name des Genres
    genre: Option<String>,
    count: usize,
    /// Bis zu vier Alben mit Cover für das Mosaik
    albums: Vec<i64>,
    /// Hauptfarbe des ersten Covers als „#RRGGBB“
    color: Option<String>,
}

// shortcut: Farben nur im Arbeitsspeicher; ein neues Cover zeigt seine Farbe erst nach
// einem Neustart. Lohnt sich als Spalte in `albums`, wenn Alben ihre Farbe auch woanders
// brauchen.
static COLORS: LazyLock<Mutex<HashMap<i64, Option<String>>>> =
    LazyLock::new(|| Mutex::new(HashMap::new()));

async fn album_color(state: &AppState, album: i64) -> ApiResult<Option<String>> {
    if let Some(known) = COLORS.lock().ok().and_then(|c| c.get(&album).cloned()) {
        return Ok(known);
    }
    let found: Option<(String, Option<String>, Option<String>)> = sqlx::query_as(
        "SELECT l.path, a.cover, a.cover_dl FROM albums a JOIN libraries l ON l.id = a.library_id
         WHERE a.id = ?",
    )
    .bind(album)
    .fetch_optional(&state.db)
    .await?;
    let color = match found.and_then(|f| super::titles::image_source(state, f)) {
        Some(file) => tokio::task::spawn_blocking(move || crate::color::of_image(&file))
            .await
            .map_err(|_| ApiError::INTERNAL)?,
        None => None,
    };
    if let Ok(mut c) = COLORS.lock() {
        c.insert(album, color.clone());
    }
    Ok(color)
}

/// Die Mischungen mit genug Stücken
pub async fn list(State(state): State<AppState>, user: CurrentUser) -> ApiResult<Json<Vec<Mix>>> {
    let genre = favourite_genre(&state, &user).await?;
    let mut out = Vec::new();
    for kind in Kind::ALL {
        if kind == Kind::Genre && genre.is_none() {
            continue;
        }
        let list = tracks(&state, &user, kind, genre.as_deref()).await?;
        if (list.len() as i64) < MIX_MIN {
            continue;
        }
        let mut albums: Vec<i64> = Vec::new();
        for t in &list {
            if albums.len() < 4 && !albums.contains(&t.album_id) {
                albums.push(t.album_id);
            }
        }
        let color = match albums.first() {
            Some(&album) => album_color(&state, album).await?,
            None => None,
        };
        out.push(Mix {
            kind: kind.id(),
            genre: genre.clone().filter(|_| kind == Kind::Genre),
            count: list.len(),
            albums,
            color,
        });
    }
    Ok(Json(out))
}

/// Die Stücke einer Mischung, in der Reihenfolge des Tages
pub async fn one(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(kind): Path<String>,
) -> ApiResult<Json<Vec<ListTrack>>> {
    let kind = Kind::of(&kind).ok_or(ApiError::not_found("not_found"))?;
    let genre = match kind {
        Kind::Genre => favourite_genre(&state, &user).await?,
        _ => None,
    };
    Ok(Json(tracks(&state, &user, kind, genre.as_deref()).await?))
}

/// Ein Stück wurde gehört (die App meldet es ab 30 Sekunden oder der Hälfte)
pub async fn played(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(track): Path<i64>,
) -> ApiResult<StatusCode> {
    let done = sqlx::query(sqlx::AssertSqlSafe(format!(
        "INSERT INTO track_plays (user_id, track_id, played_at)
         SELECT ?, t.id, ? FROM tracks t WHERE t.id = ? AND {}",
        user.sees_library("t.library_id")
    )))
    .bind(user.id)
    .bind(now())
    .bind(track)
    .execute(&state.db)
    .await?;
    if done.rows_affected() == 0 {
        return Err(ApiError::not_found("not_found"));
    }
    Ok(StatusCode::NO_CONTENT)
}
