//! Suche über alles: Filme und Serien, Folgen, Personen und Musik.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::state::AppState;
use axum::Json;
use axum::extract::{Query, State};
use serde::{Deserialize, Serialize};

const LIMIT: i64 = 8;

#[derive(Deserialize)]
pub struct SearchQuery {
    q: String,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct TitleHit {
    id: i64,
    kind: String,
    title: String,
    year: Option<i64>,
    has_poster: bool,
    color: Option<String>,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct EpisodeHit {
    id: i64,
    title_id: i64,
    show: String,
    season: i64,
    episode: i64,
    name: String,
    has_thumb: bool,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct PersonHit {
    name: String,
    /// `actor`, `director` …: die häufigste Aufgabe
    kind: String,
    /// So viele Titel der Bibliothek
    titles: i64,
    /// Ein Titel zum Öffnen
    title_id: i64,
    image: Option<String>,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct AlbumHit {
    id: i64,
    name: String,
    artist: String,
    has_cover: bool,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct TrackHit {
    id: i64,
    album_id: i64,
    title: String,
    artist: String,
    album: String,
    has_cover: bool,
}

#[derive(Serialize)]
pub struct Results {
    titles: Vec<TitleHit>,
    episodes: Vec<EpisodeHit>,
    people: Vec<PersonHit>,
    albums: Vec<AlbumHit>,
    tracks: Vec<TrackHit>,
}

/// Der Suchtext als Muster für LIKE; `%` und `_` des Nutzers gelten wörtlich.
fn pattern(query: &str) -> String {
    let mut out = String::from("%");
    for c in query.chars() {
        if matches!(c, '%' | '_' | '\\') {
            out.push('\\');
        }
        out.push(c);
    }
    out.push('%');
    out
}

pub async fn search(
    State(state): State<AppState>,
    user: CurrentUser,
    Query(q): Query<SearchQuery>,
) -> ApiResult<Json<Results>> {
    let query = q.q.trim();
    if query.chars().count() > 100 {
        return Err(ApiError::bad_request("invalid_query"));
    }
    if query.is_empty() {
        return Ok(Json(Results {
            titles: Vec::new(),
            episodes: Vec::new(),
            people: Vec::new(),
            albums: Vec::new(),
            tracks: Vec::new(),
        }));
    }
    let like = pattern(query);
    let start = format!("{}%", &like[1..like.len() - 1]);
    let db = &state.db;
    // Titel, die mit dem Suchtext beginnen, stehen vorn
    let titles = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT id, kind, title, year, (poster IS NOT NULL OR poster_dl IS NOT NULL) AS has_poster,
                color
         FROM titles
         WHERE missing_since IS NULL AND {}
           AND (title LIKE ?1 ESCAPE '\\' OR original_title LIKE ?1 ESCAPE '\\')
         ORDER BY title NOT LIKE ?2 ESCAPE '\\', title COLLATE NOCASE LIMIT ?3",
        user.sees_title("titles")
    )))
    .bind(&like)
    .bind(&start)
    .bind(LIMIT)
    .fetch_all(db)
    .await?;
    let episodes = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT e.id, e.title_id, t.title AS show, e.season, e.episode, e.name,
                (e.thumb IS NOT NULL OR e.thumb_dl IS NOT NULL) AS has_thumb
         FROM episodes e JOIN titles t ON t.id = e.title_id
         WHERE t.missing_since IS NULL AND {} AND e.name LIKE ?1 ESCAPE '\\'
         ORDER BY e.name NOT LIKE ?2 ESCAPE '\\', e.name COLLATE NOCASE LIMIT ?3",
        user.sees_title("t")
    )))
    .bind(&like)
    .bind(&start)
    .bind(LIMIT)
    .fetch_all(db)
    .await?;
    let people = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT p.name, MIN(p.kind) AS kind, COUNT(DISTINCT p.title_id) AS titles,
                MIN(p.title_id) AS title_id, MAX(p.image_dl) AS image
         FROM people p JOIN titles t ON t.id = p.title_id
         WHERE t.missing_since IS NULL AND {} AND p.name LIKE ?1 ESCAPE '\\'
         GROUP BY p.name COLLATE NOCASE
         ORDER BY titles DESC, p.name COLLATE NOCASE LIMIT ?2",
        user.sees_title("t")
    )))
    .bind(&like)
    .bind(LIMIT)
    .fetch_all(db)
    .await?;
    let albums = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT id, name, artist, cover IS NOT NULL AS has_cover FROM albums
         WHERE {} AND (name LIKE ?1 ESCAPE '\\' OR artist LIKE ?1 ESCAPE '\\')
         ORDER BY name COLLATE NOCASE LIMIT ?2",
        user.sees_library("library_id")
    )))
    .bind(&like)
    .bind(LIMIT)
    .fetch_all(db)
    .await?;
    let tracks = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT t.id, t.album_id, t.title, t.artist, a.name AS album,
                a.cover IS NOT NULL AS has_cover
         FROM tracks t JOIN albums a ON a.id = t.album_id
         WHERE {} AND t.title LIKE ?1 ESCAPE '\\'
         ORDER BY t.title COLLATE NOCASE LIMIT ?2",
        user.sees_library("t.library_id")
    )))
    .bind(&like)
    .bind(LIMIT)
    .fetch_all(db)
    .await?;
    Ok(Json(Results {
        titles,
        episodes,
        people,
        albums,
        tracks,
    }))
}

#[cfg(test)]
mod tests {
    #[test]
    fn wildcards_of_the_user_are_literal() {
        assert_eq!(super::pattern("nord"), "%nord%");
        assert_eq!(super::pattern("100%_a\\"), "%100\\%\\_a\\\\%");
    }
}
