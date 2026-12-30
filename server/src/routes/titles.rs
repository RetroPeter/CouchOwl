//! Filme und Serien für die App: Listen, Einzelheiten, Bilder und die Dateien selbst.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::probe::MediaInfo;
use crate::routes::playback::Target;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, Query, Request, State};
use axum::http::{HeaderValue, header};
use axum::response::{IntoResponse, Response};
use serde::{Deserialize, Serialize};
use std::path::PathBuf;
use tower::ServiceExt;
use tower_http::services::ServeFile;

#[derive(Serialize, sqlx::FromRow)]
pub struct TitleSummary {
    id: i64,
    library_id: i64,
    kind: String,
    title: String,
    year: Option<i64>,
    age: Option<i64>,
    runtime_min: Option<i64>,
    /// Farbe des Plakats als „#RRGGBB“; fehlt bei grauen Bildern oder ohne Bild
    color: Option<String>,
    genres: sqlx::types::Json<Vec<String>>,
    /// Seit wann der Server den Titel kennt (Sekunden seit 1970), für „Neu“
    added_at: i64,
    has_poster: bool,
    has_backdrop: bool,
    /// Ohne Beschreibung gilt ein Titel in der App als „ohne Metadaten“
    has_plot: bool,
    /// Größtes Bild unter den Dateien des Titels, für die Marke „4K“ oder „HD“
    video_width: Option<i64>,
    video_height: Option<i64>,
    /// Für den angemeldeten Benutzer: Film gesehen, bei Serien alle Folgen
    seen: bool,
    watchlist: bool,
    favorite: bool,
}

const SUMMARY: &str =
    "SELECT id, library_id, kind, title, year, age, runtime_min, color, genres, added_at,
    (poster IS NOT NULL OR poster_dl IS NOT NULL) AS has_poster,
    (backdrop IS NOT NULL OR backdrop_dl IS NOT NULL) AS has_backdrop,
    plot IS NOT NULL AS has_plot,
    (SELECT MAX(json_extract(f.probe, '$.video.width')) FROM files f
      WHERE f.title_id = titles.id) AS video_width,
    (SELECT MAX(json_extract(f.probe, '$.video.height')) FROM files f
      WHERE f.title_id = titles.id) AS video_height,
    CASE kind WHEN 'show' THEN
        EXISTS (SELECT 1 FROM files f WHERE f.title_id = titles.id)
        AND NOT EXISTS (SELECT 1 FROM files f WHERE f.title_id = titles.id
            AND NOT EXISTS (SELECT 1 FROM files g JOIN progress p
                ON p.file_id = g.id AND p.user_id = ?1 AND p.seen
                WHERE g.episode_id = f.episode_id))
    ELSE EXISTS (SELECT 1 FROM files f JOIN progress p
        ON p.file_id = f.id AND p.user_id = ?1 AND p.seen WHERE f.title_id = titles.id)
    END AS seen,
    EXISTS (SELECT 1 FROM watchlist w WHERE w.title_id = titles.id AND w.user_id = ?1)
        AS watchlist,
    EXISTS (SELECT 1 FROM favorites v WHERE v.title_id = titles.id AND v.user_id = ?1)
        AS favorite
    FROM titles";

#[derive(Deserialize)]
pub struct ListQuery {
    library: Option<i64>,
}

pub async fn list(
    State(state): State<AppState>,
    user: CurrentUser,
    Query(q): Query<ListQuery>,
) -> ApiResult<Json<Vec<TitleSummary>>> {
    Ok(Json(
        sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "{SUMMARY} WHERE missing_since IS NULL AND (?2 IS NULL OR library_id = ?2) AND {}
             ORDER BY title COLLATE NOCASE, year",
            user.sees_title("titles")
        )))
        .bind(user.id)
        .bind(q.library)
        .fetch_all(&state.db)
        .await?,
    ))
}

#[derive(Serialize)]
pub struct TitleDetail {
    #[serde(flatten)]
    summary: TitleSummary,
    original_title: Option<String>,
    plot: Option<String>,
    tagline: Option<String>,
    rating: Option<f64>,
    premiered: Option<String>,
    tmdb_id: Option<String>,
    imdb_id: Option<String>,
    tvdb_id: Option<String>,
    /// Bewertungen je Quelle: `tmdb`, `imdb`, `rt`, `metacritic`, `tvdb`
    ratings: sqlx::types::Json<std::collections::BTreeMap<String, f64>>,
    studios: sqlx::types::Json<Vec<String>>,
    /// Adresse des Trailers im Netz
    trailer: Option<String>,
    /// Felder, die ein Abgleich nicht ändert
    locked: sqlx::types::Json<Vec<String>>,
    /// Aus einer NFO von Jellyfin gelesen
    has_nfo: bool,
    /// Schon einmal mit einer Quelle abgeglichen
    matched: bool,
    people: Vec<Person>,
    /// Trailer und Zusatzmaterial neben den Dateien
    extras: Vec<Extra>,
    /// Filme: die Fassungen. Serien: leer, die Dateien hängen an den Folgen.
    files: Vec<File>,
    seasons: Vec<Season>,
    /// Name der Bilddatei neben dem Titel, wenn sie gerade als Cover gilt
    poster_file: Option<String>,
    backdrop_file: Option<String>,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Person {
    kind: String,
    name: String,
    role: Option<String>,
    /// Name des Bilds unter `/images/<Name>`
    image: Option<String>,
    /// Bei Serien: in so vielen Folgen dabei
    episodes: Option<i64>,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Extra {
    id: i64,
    /// `trailer` oder `extra`
    kind: String,
    name: String,
    size: i64,
}

#[derive(Serialize)]
pub struct File {
    id: i64,
    /// Dateiname ohne Ordner
    name: String,
    size: i64,
    /// Fehlt, solange die Datei noch nicht gelesen ist
    media: Option<MediaInfo>,
    /// Stand des angemeldeten Benutzers: Stelle zum Fortsetzen (0 = von vorn)
    position_s: f64,
    seen: bool,
    /// Intro von–bis in Sekunden, wenn erkannt
    intro: Option<[f64; 2]>,
    /// Beginn des Abspanns in Sekunden, wenn erkannt
    credits: Option<f64>,
}

#[derive(Serialize)]
pub struct Season {
    /// 0 = Specials
    season: i64,
    /// Die Staffel hat ein Cover (`/titles/<id>/seasons/<n>/cover`)
    has_cover: bool,
    /// Name der Bilddatei neben den Folgen, wenn sie gerade als Cover gilt
    cover_file: Option<String>,
    episodes: Vec<Episode>,
}

#[derive(Serialize)]
pub struct Episode {
    id: i64,
    episode: i64,
    name: Option<String>,
    plot: Option<String>,
    aired: Option<String>,
    has_thumb: bool,
    files: Vec<File>,
}

#[derive(sqlx::FromRow)]
struct DetailRow {
    original_title: Option<String>,
    plot: Option<String>,
    tagline: Option<String>,
    rating: Option<f64>,
    premiered: Option<String>,
    tmdb_id: Option<String>,
    imdb_id: Option<String>,
    tvdb_id: Option<String>,
    ratings: sqlx::types::Json<std::collections::BTreeMap<String, f64>>,
    studios: sqlx::types::Json<Vec<String>>,
    trailer: Option<String>,
    locked: sqlx::types::Json<Vec<String>>,
    has_nfo: bool,
    matched: bool,
}

pub async fn get_one(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
) -> ApiResult<Json<TitleDetail>> {
    let db = &state.db;
    let summary: TitleSummary = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "{SUMMARY} WHERE id = ?2 AND missing_since IS NULL AND {}",
        user.sees_title("titles")
    )))
    .bind(user.id)
    .bind(id)
    .fetch_optional(db)
    .await?
    .ok_or(ApiError::not_found("not_found"))?;
    let d: DetailRow = sqlx::query_as(
        "SELECT original_title, plot, tagline, rating, premiered, tmdb_id, imdb_id, tvdb_id,
                ratings, studios, trailer, locked, nfo_mtime IS NOT NULL AS has_nfo,
                matched_at IS NOT NULL AS matched
         FROM titles WHERE id = ?",
    )
    .bind(id)
    .fetch_one(db)
    .await?;
    let people = sqlx::query_as(
        "SELECT kind, name, role, image_dl AS image, episodes FROM people WHERE title_id = ?
         ORDER BY kind, ord",
    )
    .bind(id)
    .fetch_all(db)
    .await?;
    let extras = sqlx::query_as(
        "SELECT id, kind, name, size FROM extras WHERE title_id = ? ORDER BY kind DESC, name",
    )
    .bind(id)
    .fetch_all(db)
    .await?;

    #[derive(sqlx::FromRow)]
    struct FileRow {
        id: i64,
        path: String,
        size: i64,
        probe: Option<String>,
        episode_id: Option<i64>,
        position_s: f64,
        seen: bool,
        intro_start: Option<f64>,
        intro_end: Option<f64>,
        credits: Option<f64>,
    }
    let rows: Vec<FileRow> = sqlx::query_as(
        "SELECT f.id, f.path, f.size, f.probe, f.episode_id,
                COALESCE(p.position_s, 0.0) AS position_s, COALESCE(p.seen, 0) AS seen,
                i.start_s AS intro_start, i.end_s AS intro_end, c.start_s AS credits
         FROM files f LEFT JOIN progress p ON p.file_id = f.id AND p.user_id = ?
              LEFT JOIN segments i ON i.file_id = f.id AND i.kind = 'intro'
              LEFT JOIN segments c ON c.file_id = f.id AND c.kind = 'credits'
         WHERE f.title_id = ? ORDER BY f.path",
    )
    .bind(user.id)
    .bind(id)
    .fetch_all(db)
    .await?;
    let mut files = Vec::new();
    let mut by_episode = std::collections::HashMap::<i64, Vec<File>>::new();
    for row in rows {
        let file = File {
            id: row.id,
            name: row.path.rsplit('/').next().unwrap_or(&row.path).to_owned(),
            size: row.size,
            media: row.probe.and_then(|p| serde_json::from_str(&p).ok()),
            position_s: row.position_s,
            seen: row.seen,
            intro: row.intro_start.zip(row.intro_end).map(|(a, b)| [a, b]),
            credits: row.credits,
        };
        match row.episode_id {
            Some(e) => by_episode.entry(e).or_default().push(file),
            None => files.push(file),
        }
    }

    type EpisodeRow = (
        i64,
        i64,
        i64,
        Option<String>,
        Option<String>,
        Option<String>,
        bool,
    );
    let episodes: Vec<EpisodeRow> = sqlx::query_as(
        "SELECT id, season, episode, name, plot, aired,
                thumb IS NOT NULL OR thumb_dl IS NOT NULL
         FROM episodes WHERE title_id = ? ORDER BY season, episode",
    )
    .bind(id)
    .fetch_all(db)
    .await?;
    let art: Vec<(i64, Option<String>, Option<String>, bool)> =
        sqlx::query_as("SELECT season, local, cover_dl, picked FROM season_art WHERE title_id = ?")
            .bind(id)
            .fetch_all(db)
            .await?;
    // Welche Datei neben dem Titel gerade als Cover oder Hintergrundbild gilt; ohne Angabe
    // stammt das Bild aus dem Netz oder ist von Hand gewählt
    type Shown = (
        Option<String>,
        Option<String>,
        Option<String>,
        Option<String>,
    );
    let (poster, poster_dl, backdrop, backdrop_dl): Shown =
        sqlx::query_as("SELECT poster, poster_dl, backdrop, backdrop_dl FROM titles WHERE id = ?")
            .bind(id)
            .fetch_one(db)
            .await?;
    let beside = |local: Option<String>, stored: Option<String>, field: &str| {
        beside_file(local, stored.as_deref(), &d.locked, field).map(file_name)
    };
    let poster_file = beside(poster, poster_dl, "cover");
    let backdrop_file = beside(backdrop, backdrop_dl, "backdrop");
    let mut seasons: Vec<Season> = Vec::new();
    for (episode_id, season, episode, name, plot, aired, has_thumb) in episodes {
        if seasons.last().is_none_or(|s| s.season != season) {
            let art = art.iter().find(|a| a.0 == season);
            seasons.push(Season {
                season,
                has_cover: art.is_some(),
                cover_file: art
                    .and_then(|(_, local, stored, picked)| {
                        season_local(local.clone(), stored.as_deref(), *picked)
                    })
                    .map(file_name),
                episodes: Vec::new(),
            });
        }
        if let Some(current) = seasons.last_mut() {
            current.episodes.push(Episode {
                id: episode_id,
                episode,
                name,
                plot,
                aired,
                has_thumb,
                files: by_episode.remove(&episode_id).unwrap_or_default(),
            });
        }
    }

    Ok(Json(TitleDetail {
        summary,
        poster_file,
        backdrop_file,
        original_title: d.original_title,
        plot: d.plot,
        tagline: d.tagline,
        rating: d.rating,
        premiered: d.premiered,
        tmdb_id: d.tmdb_id,
        imdb_id: d.imdb_id,
        tvdb_id: d.tvdb_id,
        ratings: d.ratings,
        studios: d.studios,
        trailer: d.trailer,
        locked: d.locked,
        has_nfo: d.has_nfo,
        matched: d.matched,
        people,
        extras,
        files,
        seasons,
    }))
}

/// Liefert eine Datei aus einer Bibliothek aus, mit Teilabrufen (für das Spulen im Film).
/// `found`: Ordner der Bibliothek und Pfad darin, wie die Datenbank sie nennt.
pub async fn serve(
    state: &AppState,
    found: Option<(String, Option<String>)>,
    req: Request,
    cache: &'static str,
) -> ApiResult<Response> {
    let missing = || ApiError::not_found("not_found");
    let (library, Some(path)) = found.ok_or_else(missing)? else {
        return Err(missing());
    };
    let file: PathBuf = state.cfg.media_dir.join(library).join(path);
    // Große Stücke: Bei einem 4K-Film mit 60 Mbit/s wären es mit der Vorgabe (64 KB) über
    // hundert Schreibvorgänge je Sekunde, die auf einer schwachen NAS Rechenzeit kosten
    let mut response = ServeFile::new(file)
        .with_buf_chunk_size(1024 * 1024)
        .oneshot(req)
        .await
        .map_err(|_| ApiError::INTERNAL)?
        .into_response();
    if !response.status().is_success() {
        return Err(missing());
    }
    response
        .headers_mut()
        .insert(header::CACHE_CONTROL, HeaderValue::from_static(cache));
    Ok(response)
}

/// Bilder ändern sich selten; nur der angemeldete Browser darf sie behalten
// „no-cache“: Der Browser fragt nach, ob es noch dasselbe ist; ein neu gewähltes Cover
// erscheint so sofort
const IMAGE_CACHE: &str = "private, no-cache";

/// Das Bild neben der Datei, sonst das aus dem Netz geladene. `column` ist `poster` oder
/// `backdrop`, nie etwas aus der Anfrage.
async fn title_image(
    state: &AppState,
    id: i64,
    column: &'static str,
    req: Request,
) -> ApiResult<Response> {
    type Row = (
        String,
        Option<String>,
        Option<String>,
        sqlx::types::Json<Vec<String>>,
    );
    let found: Option<Row> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT l.path, t.{column}, t.{column}_dl, t.locked FROM titles t
         JOIN libraries l ON l.id = t.library_id WHERE t.id = ?"
    )))
    .bind(id)
    .fetch_optional(&state.db)
    .await?;
    let field = if column == "poster" {
        "cover"
    } else {
        "backdrop"
    };
    let found = found.map(|(library, local, stored, locked)| {
        (
            library,
            beside_file(local, stored.as_deref(), &locked, field),
            stored,
        )
    });
    local_or_stored(state, found, req).await
}

fn file_name(path: String) -> String {
    path.rsplit('/').next().unwrap_or(&path).to_owned()
}

/// Das Bild im Ordner der Staffel, solange kein von Hand gewähltes gilt.
pub(super) fn season_local(
    local: Option<String>,
    stored: Option<&str>,
    picked: bool,
) -> Option<String> {
    local.filter(|_| !(picked && stored.is_some()))
}

/// Das Bild neben der Datei, solange kein von Hand gewähltes (abgelegt und gesperrt) gilt.
fn beside_file(
    local: Option<String>,
    stored: Option<&str>,
    locked: &[String],
    field: &str,
) -> Option<String> {
    let picked = stored.is_some() && locked.iter().any(|l| l == field);
    local.filter(|_| !picked)
}

pub(super) async fn local_or_stored(
    state: &AppState,
    found: Option<(String, Option<String>, Option<String>)>,
    req: Request,
) -> ApiResult<Response> {
    match found {
        Some((library, None, Some(stored))) => {
            let _ = library;
            super::metadata::serve_stored(state, &stored, req, IMAGE_CACHE).await
        }
        Some((library, local, _)) => serve(state, Some((library, local)), req, IMAGE_CACHE).await,
        None => Err(ApiError::not_found("not_found")),
    }
}

pub async fn poster(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    crate::access::title_visible(&state.db, &user, id).await?;
    title_image(&state, id, "poster", req).await
}

pub async fn backdrop(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    crate::access::title_visible(&state.db, &user, id).await?;
    title_image(&state, id, "backdrop", req).await
}

pub async fn episode_thumb(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    let found = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT l.path, e.thumb, e.thumb_dl FROM episodes e JOIN titles t ON t.id = e.title_id
         JOIN libraries l ON l.id = t.library_id WHERE e.id = ? AND {}",
        user.sees_title("t")
    )))
    .bind(id)
    .fetch_optional(&state.db)
    .await?;
    local_or_stored(&state, found, req).await
}

/// Die Mediendatei selbst, unverändert (Direct Play). Zugang mit Anmeldung oder mit einer
/// Karte für diese Datei (`playback::ticket`).
pub async fn stream(
    State(state): State<AppState>,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    let (mut parts, body) = req.into_parts();
    super::playback::authorize(&state, &mut parts, Target::File(id)).await?;
    let req = Request::from_parts(parts, body);
    let found = sqlx::query_as(
        "SELECT l.path, f.path FROM files f JOIN libraries l ON l.id = f.library_id
         WHERE f.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?;
    serve(&state, found, req, "no-store").await
}

/// Ein Trailer oder Zusatzmaterial, unverändert.
pub async fn extra_stream(
    State(state): State<AppState>,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    let (mut parts, body) = req.into_parts();
    super::playback::authorize(&state, &mut parts, Target::Extra(id)).await?;
    let found = sqlx::query_as(
        "SELECT l.path, x.path FROM extras x JOIN libraries l ON l.id = x.library_id
         WHERE x.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?;
    serve(&state, found, Request::from_parts(parts, body), "no-store").await
}
