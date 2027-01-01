//! Suche über alles: Filme und Serien, Folgen, Personen und Musik.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::state::AppState;
use axum::Json;
use axum::extract::{Query, State};
use serde::{Deserialize, Serialize};

/// So viele Treffer je Art zeigt die Suche
const LIMIT: usize = 8;
/// So viele Kandidaten holt die Datenbank; der genaue Vergleich siebt danach
const CANDIDATES: i64 = 300;

#[derive(Deserialize)]
pub struct SearchQuery {
    q: String,
}
#[derive(Serialize, sqlx::FromRow)]
pub struct TitleHit {
    id: i64,
    kind: String,
    title: String,
    #[serde(skip)]
    original_title: Option<String>,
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
    /// Name und Künstler aus den Dateien, falls die aus dem Netz anders lauten
    #[serde(skip)]
    tags: String,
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

/// Für den Vergleich: klein, Satzzeichen wie Leerzeichen, Leerzeichen zusammengefasst.
/// „Hör mal, wer da Hämmert“ → „hör mal wer da hämmert“
fn fold(text: &str) -> String {
    text.chars()
        .flat_map(char::to_lowercase)
        .map(|c| if c.is_alphanumeric() { c } else { ' ' })
        .collect::<String>()
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
}

/// Ein grobes Muster für LIKE aus dem gefalteten Suchtext: Zwischen den Wörtern darf
/// alles stehen (Satzzeichen), und Buchstaben außerhalb von ASCII („ä“, „Ö“) passen auf
/// jedes Zeichen, weil LIKE dort Groß und Klein unterscheidet. Den genauen Vergleich macht
/// danach [`fold`].
fn loose(folded: &str) -> String {
    let mut out = String::from("%");
    for c in folded.chars() {
        match c {
            ' ' => out.push('%'),
            c if c.is_ascii_alphanumeric() => out.push(c),
            _ => out.push('_'),
        }
    }
    out.push('%');
    out
}

/// Behält die Kandidaten, deren Text den Suchtext enthält; auf Wunsch die, deren Name mit
/// ihm beginnt, zuerst
fn keep<T>(
    rows: Vec<T>,
    query: &str,
    texts: impl Fn(&T) -> Vec<&str>,
    name: impl Fn(&T) -> &str,
    begins_first: bool,
) -> Vec<T> {
    let mut hits: Vec<(bool, String, T)> = rows
        .into_iter()
        .filter(|row| texts(row).iter().any(|t| fold(t).contains(query)))
        .map(|row| {
            let folded = fold(name(&row));
            (!folded.starts_with(query), folded, row)
        })
        .collect();
    if begins_first {
        hits.sort_by(|a, b| (a.0, &a.1).cmp(&(b.0, &b.1)));
    }
    hits.into_iter()
        .take(LIMIT)
        .map(|(_, _, row)| row)
        .collect()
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
    let query = fold(query);
    if query.is_empty() {
        return Ok(Json(Results {
            titles: Vec::new(),
            episodes: Vec::new(),
            people: Vec::new(),
            albums: Vec::new(),
            tracks: Vec::new(),
        }));
    }
    let like = loose(&query);
    let db = &state.db;
    let titles: Vec<TitleHit> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT id, kind, title, original_title, year,
                (poster IS NOT NULL OR poster_dl IS NOT NULL) AS has_poster, color
         FROM titles
         WHERE missing_since IS NULL AND {}
           AND (title LIKE ?1 ESCAPE '\\' OR original_title LIKE ?1 ESCAPE '\\')
         LIMIT ?2",
        user.sees_title("titles")
    )))
    .bind(&like)
    .bind(CANDIDATES)
    .fetch_all(db)
    .await?;
    // Titel, die mit dem Suchtext beginnen, stehen vorn
    let titles = keep(
        titles,
        &query,
        |t| {
            [Some(t.title.as_str()), t.original_title.as_deref()]
                .into_iter()
                .flatten()
                .collect()
        },
        |t| &t.title,
        true,
    );
    let episodes: Vec<EpisodeHit> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT e.id, e.title_id, t.title AS show, e.season, e.episode, e.name,
                (e.thumb IS NOT NULL OR e.thumb_dl IS NOT NULL) AS has_thumb
         FROM episodes e JOIN titles t ON t.id = e.title_id
         WHERE t.missing_since IS NULL AND {} AND e.name LIKE ?1 ESCAPE '\\'
         LIMIT ?2",
        user.sees_title("t")
    )))
    .bind(&like)
    .bind(CANDIDATES)
    .fetch_all(db)
    .await?;
    let episodes = keep(
        episodes,
        &query,
        |e| vec![e.name.as_str()],
        |e| &e.name,
        true,
    );
    let people: Vec<PersonHit> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT p.name, MIN(p.kind) AS kind, COUNT(DISTINCT p.title_id) AS titles,
                MIN(p.title_id) AS title_id, MAX(p.image_dl) AS image
         FROM people p JOIN titles t ON t.id = p.title_id
         WHERE t.missing_since IS NULL AND {} AND p.name LIKE ?1 ESCAPE '\\'
         GROUP BY p.name COLLATE NOCASE
         ORDER BY titles DESC, p.name COLLATE NOCASE LIMIT ?2",
        user.sees_title("t")
    )))
    .bind(&like)
    .bind(CANDIDATES)
    .fetch_all(db)
    .await?;
    // Personen: wer in den meisten Titeln vorkommt, zuerst
    let people = keep(
        people,
        &query,
        |p| vec![p.name.as_str()],
        |p| &p.name,
        false,
    );
    let albums: Vec<AlbumHit> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT id, COALESCE(name_web, name) AS name, COALESCE(artist_web, artist) AS artist,
                (cover IS NOT NULL OR cover_dl IS NOT NULL OR cover_web IS NOT NULL) AS has_cover,
                name || ' ' || artist AS tags
         FROM albums
         WHERE {} AND (name LIKE ?1 ESCAPE '\\' OR artist LIKE ?1 ESCAPE '\\'
                       OR name_web LIKE ?1 ESCAPE '\\' OR artist_web LIKE ?1 ESCAPE '\\')
         LIMIT ?2",
        user.sees_library("library_id")
    )))
    .bind(&like)
    .bind(CANDIDATES)
    .fetch_all(db)
    .await?;
    let albums = keep(
        albums,
        &query,
        |a| vec![a.name.as_str(), a.artist.as_str(), a.tags.as_str()],
        |a| &a.name,
        true,
    );
    let tracks: Vec<TrackHit> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT t.id, t.album_id, t.title, t.artist, COALESCE(a.name_web, a.name) AS album,
                (a.cover IS NOT NULL OR a.cover_dl IS NOT NULL OR a.cover_web IS NOT NULL)
                  AS has_cover
         FROM tracks t JOIN albums a ON a.id = t.album_id
         WHERE {} AND t.title LIKE ?1 ESCAPE '\\'
         LIMIT ?2",
        user.sees_library("t.library_id")
    )))
    .bind(&like)
    .bind(CANDIDATES)
    .fetch_all(db)
    .await?;
    let tracks = keep(
        tracks,
        &query,
        |t| vec![t.title.as_str()],
        |t| &t.title,
        true,
    );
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
    use super::*;

    #[test]
    fn punctuation_and_case_do_not_matter() {
        let q = fold("Hör mal wer da hämmert");
        assert_eq!(q, "hör mal wer da hämmert");
        assert!(fold("Hör mal, wer da Hämmert").contains(&q));
        assert!(fold("HÖR MAL – WER DA HÄMMERT!").contains(&q));
        assert_eq!(fold("  ...  "), "");
        // Das grobe Muster findet alle Schreibweisen; LIKE achtet bei ASCII nicht auf Groß/Klein
        assert_eq!(loose(&q), "%h_r%mal%wer%da%h_mmert%");
        // Zeichen, die in LIKE etwas bedeuten, kommen gar nicht erst an
        assert_eq!(loose(&fold("100%_a\\")), "%100%a%");
        let rows = vec!["Der Hammer", "Hör mal, wer da Hämmert", "Hör mal wer"];
        let found = keep(rows, &fold("hör mal"), |r| vec![*r], |r| r, true);
        assert_eq!(found, ["Hör mal wer", "Hör mal, wer da Hämmert"]);
    }
}
