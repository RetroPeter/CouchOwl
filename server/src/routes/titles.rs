//! Filme und Serien für die App: Listen, Einzelheiten, Bilder und die Dateien selbst.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::probe::MediaInfo;
use crate::routes::playback::Target;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, Query, Request, State};
use axum::http::{HeaderValue, StatusCode, header};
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
    /// Danach sortiert die Bibliothek; fehlt er, gilt der Name
    #[serde(skip_serializing_if = "Option::is_none")]
    sort_title: Option<String>,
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

/// Eckdaten der Titel samt Stand des angemeldeten Benutzers (`?1`). Gesehen zählt Folgen je
/// Titel in einem Durchgang statt Titel für Titel; `one` beschränkt das auf den Titel `?2`.
fn summary(one: bool) -> String {
    let (files, seen) = if one {
        ("WHERE title_id = ?2", "AND f.title_id = ?2")
    } else {
        ("", "")
    };
    format!(
        "SELECT titles.id, library_id, kind, title, sort_title, year, age, runtime_min, color, genres,
        added_at,
        (poster IS NOT NULL OR poster_dl IS NOT NULL) AS has_poster,
        (backdrop IS NOT NULL OR backdrop_dl IS NOT NULL) AS has_backdrop,
        plot IS NOT NULL AS has_plot,
        video_width, video_height,
        -- Serie: jede Folge mit mindestens einer gesehenen Datei; Film: eine Datei gesehen
        CASE kind WHEN 'show' THEN COALESCE(n.eps > 0 AND n.loose = 0 AND s.eps = n.eps, 0)
        ELSE COALESCE(s.files > 0, 0) END AS seen,
        EXISTS (SELECT 1 FROM watchlist w WHERE w.title_id = titles.id AND w.user_id = ?1)
            AS watchlist,
        EXISTS (SELECT 1 FROM favorites v WHERE v.title_id = titles.id AND v.user_id = ?1)
            AS favorite
        FROM titles
        LEFT JOIN (SELECT title_id, COUNT(DISTINCT episode_id) AS eps,
                MAX(episode_id IS NULL) AS loose FROM files {files} GROUP BY title_id) n
            ON n.title_id = titles.id
        LEFT JOIN (SELECT f.title_id, COUNT(DISTINCT f.episode_id) AS eps, COUNT(*) AS files
                FROM progress p JOIN files f ON f.id = p.file_id
                WHERE p.user_id = ?1 AND p.seen {seen} GROUP BY f.title_id) s
            ON s.title_id = titles.id"
    )
}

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
            "{} WHERE missing_since IS NULL AND (?2 IS NULL OR library_id = ?2) AND {}
             ORDER BY COALESCE(sort_title, title) COLLATE NOCASE, year",
            summary(false),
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
    /// Aus der NFO eines anderen Anbieters gelesen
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
    /// Es gibt ein Logo (`/titles/{id}/logo`)
    has_logo: bool,
    logo_file: Option<String>,
    /// Der automatische Abgleich lässt den Titel aus
    auto_never: bool,
    /// Die Bibliothek zeigt das Cover auf der Titelseite
    show_poster: bool,
    /// Der Knopf „Trailer“ darf den Trailer aus dem Netz (`trailer`) zeigen
    youtube_trailers: bool,
    /// Der Knopf darf Trailer-Dateien aus dem Ordner abspielen
    local_trailers: bool,
    /// Nur für Admins: Ordner des Titels ab dem Medienordner, z. B. `Filme/Alien (1979)`
    #[serde(skip_serializing_if = "Option::is_none")]
    folder: Option<String>,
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
    auto_never: bool,
    library_path: String,
    folder: String,
    show_poster: bool,
}

pub async fn get_one(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
) -> ApiResult<Json<TitleDetail>> {
    let db = &state.db;
    let summary: TitleSummary = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "{} WHERE titles.id = ?2 AND missing_since IS NULL AND {}",
        summary(true),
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
                matched_at IS NOT NULL AS matched, auto_never != 0 AS auto_never,
                l.path AS library_path, t.folder, l.show_poster != 0 AS show_poster
         FROM titles t JOIN libraries l ON l.id = t.library_id WHERE t.id = ?",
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
    let trailers = super::trailers::load(&state.db).await?;
    // Lose Filme tragen als Ordner den Pfad ihrer Datei
    let loose = rows.iter().any(|r| r.path == d.folder);
    let folder = user
        .is_admin
        .then(|| shown_folder(&d.library_path, &d.folder, loose));
    // Untertitel als eigene Dateien hängen hinter den Spuren der Datei
    let videos: Vec<_> = rows
        .iter()
        .map(|r| state.cfg.media_dir.join(&d.library_path).join(&r.path))
        .collect();
    let externals = tokio::task::spawn_blocking(move || {
        videos
            .iter()
            .map(|v| crate::subs::find(v))
            .collect::<Vec<_>>()
    })
    .await
    .map_err(|_| ApiError::INTERNAL)?;
    let mut files = Vec::new();
    let mut by_episode = std::collections::HashMap::<i64, Vec<File>>::new();
    for (row, externals) in rows.into_iter().zip(externals) {
        let media = row
            .probe
            .and_then(|p| serde_json::from_str::<MediaInfo>(&p).ok())
            .map(|mut m| {
                m.subtitles
                    .extend(externals.iter().map(crate::subs::External::as_subtitle));
                m
            });
        let file = File {
            id: row.id,
            name: row.path.rsplit('/').next().unwrap_or(&row.path).to_owned(),
            size: row.size,
            media,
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
        Option<String>,
        Option<String>,
    );
    let (poster, poster_dl, backdrop, backdrop_dl, logo, logo_dl): Shown = sqlx::query_as(
        "SELECT poster, poster_dl, backdrop, backdrop_dl, logo, logo_dl FROM titles WHERE id = ?",
    )
    .bind(id)
    .fetch_one(db)
    .await?;
    let (logo, logo_dl) = logo_shown(logo, logo_dl, &d.locked);
    let has_logo = logo.is_some() || logo_dl.is_some();
    let beside = |local: Option<String>, stored: Option<String>, field: &str| {
        beside_file(local, stored.as_deref(), &d.locked, field).map(file_name)
    };
    let poster_file = beside(poster, poster_dl, "cover");
    let backdrop_file = beside(backdrop, backdrop_dl, "backdrop");
    let logo_file = beside(logo, logo_dl, "logo");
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
        has_logo,
        logo_file,
        auto_never: d.auto_never,
        folder,
        show_poster: d.show_poster,
        youtube_trailers: trailers.youtube,
        local_trailers: trailers.local,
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
    serve_file(state.cfg.media_dir.join(library).join(path), req, cache).await
}

pub(crate) async fn serve_file(
    file: PathBuf,
    req: Request,
    cache: &'static str,
) -> ApiResult<Response> {
    let missing = || ApiError::not_found("not_found");
    // Große Stücke: Bei einem 4K-Film mit 60 Mbit/s wären es mit der Vorgabe (64 KB) über
    // hundert Schreibvorgänge je Sekunde, die auf einer schwachen NAS Rechenzeit kosten
    let mut response = ServeFile::new(file)
        .with_buf_chunk_size(1024 * 1024)
        .oneshot(req)
        .await
        .map_err(|_| ApiError::INTERNAL)?
        .into_response();
    // 304: Der Browser hat das Bild schon und darf es weiter zeigen; das ist kein Fehler
    if !(response.status().is_success() || response.status() == StatusCode::NOT_MODIFIED) {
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

/// Das Bild neben der Datei, sonst das aus dem Netz geladene. `column` ist `poster`,
/// `backdrop` oder `logo`, nie etwas aus der Anfrage.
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
    let field = match column {
        "poster" => "cover",
        other => other,
    };
    let found = found.map(|(library, local, stored, locked)| {
        let (local, stored) = if column == "logo" {
            logo_shown(local, stored, &locked)
        } else {
            (local, stored)
        };
        (
            library,
            beside_file(local, stored.as_deref(), &locked, field),
            stored,
        )
    });
    // Logos bleiben unverkleinert: Die Fassungen sind JPG und verlören die Durchsicht
    let key = (column != "logo").then_some((column, id));
    local_or_stored(state, found, req, key).await
}

/// Verkleinert alle Plakate vorab in die Kachelgrößen und entfernt die Fassungen von
/// Titeln, Folgen und Staffeln, die es nicht mehr gibt. Was schon da ist, kostet nur einen
/// Blick auf das Original.
pub async fn prepare_thumbs(state: &AppState, progress: impl Fn(i64, i64)) -> ApiResult<()> {
    type Row = (
        i64,
        String,
        Option<String>,
        Option<String>,
        sqlx::types::Json<Vec<String>>,
    );
    let rows: Vec<Row> = sqlx::query_as(
        "SELECT t.id, l.path, t.poster, t.poster_dl, t.locked FROM titles t
         JOIN libraries l ON l.id = t.library_id
         WHERE t.missing_since IS NULL AND (t.poster IS NOT NULL OR t.poster_dl IS NOT NULL)",
    )
    .fetch_all(&state.db)
    .await?;
    // Album-Cover ebenso: In der Albenliste stehen hunderte davon auf einmal
    let albums: Vec<(i64, String, Option<String>, Option<String>)> =
        sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "{} WHERE a.cover IS NOT NULL OR a.cover_dl IS NOT NULL OR a.cover_web IS NOT NULL",
            super::music::COVER_WITH_ID
        )))
        .fetch_all(&state.db)
        .await?;
    let total = (rows.len() + albums.len()) as i64;
    progress(0, total);
    let mut done = 0;
    for (id, library, local, stored, locked) in rows {
        if crate::routes::tasks::stopping(state, crate::routes::tasks::THUMBS) {
            return Err(ApiError::new(
                axum::http::StatusCode::CONFLICT,
                crate::routes::tasks::CANCELLED,
            ));
        }
        let local = beside_file(local, stored.as_deref(), &locked, "cover");
        if let Some(source) = image_source(state, (library, local, stored)) {
            crate::thumbs::ensure_all(state, "poster", id, &source, &crate::thumbs::POSTER_AHEAD)
                .await;
        }
        done += 1;
        progress(done, total);
    }
    for (id, library, local, stored) in albums {
        if crate::routes::tasks::stopping(state, crate::routes::tasks::THUMBS) {
            return Err(ApiError::new(
                axum::http::StatusCode::CONFLICT,
                crate::routes::tasks::CANCELLED,
            ));
        }
        if let Some(source) = image_source(state, (library, local, stored)) {
            crate::thumbs::ensure_all(state, "album", id, &source, &crate::thumbs::POSTER_AHEAD)
                .await;
        }
        done += 1;
        progress(done, total);
    }
    for (kind, ids) in [
        ("album", "SELECT id FROM albums"),
        ("poster", "SELECT id FROM titles"),
        ("backdrop", "SELECT id FROM titles"),
        ("thumb", "SELECT id FROM episodes"),
        ("season", "SELECT title_id * 1000 + season FROM season_art"),
    ] {
        let known = sqlx::query_scalar::<_, i64>(ids)
            .fetch_all(&state.db)
            .await?
            .into_iter()
            .collect();
        crate::thumbs::sweep(state, kind, &known).await;
    }
    Ok(())
}

/// Ordner ab dem Medienordner; bei losen Filmen der Ordner, in dem die Datei liegt
fn shown_folder(library: &str, folder: &str, loose: bool) -> String {
    let folder = if loose {
        folder.rsplit_once('/').map_or("", |(dir, _)| dir)
    } else {
        folder
    };
    [library, folder]
        .into_iter()
        .filter(|part| !part.is_empty())
        .collect::<Vec<_>>()
        .join("/")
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

/// Ein entferntes Logo (gesperrt, nichts geladen) verbirgt auch das neben der Datei.
fn logo_shown(
    local: Option<String>,
    stored: Option<String>,
    locked: &[String],
) -> (Option<String>, Option<String>) {
    if stored.is_none() && locked.iter().any(|l| l == "logo") {
        (None, None)
    } else {
        (local, stored)
    }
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

/// Pfad des Bilds aus (Bibliothek, Bild neben der Datei, geholtes Bild): das neben der
/// Datei, sonst das geholte
pub(crate) fn image_source(
    state: &AppState,
    (library, local, stored): (String, Option<String>, Option<String>),
) -> Option<PathBuf> {
    match (local, stored) {
        (Some(local), _) => Some(state.cfg.media_dir.join(library).join(local)),
        (None, Some(stored)) => Some(crate::meta::images::dir(state).join(stored)),
        (None, None) => None,
    }
}

/// Liefert das Bild, mit `?w=…` verkleinert (`thumbs.rs`). `key`: Art und Nummer, unter
/// der die verkleinerten Fassungen liegen; ohne `key` immer das Original.
pub(super) async fn local_or_stored(
    state: &AppState,
    found: Option<(String, Option<String>, Option<String>)>,
    req: Request,
    key: Option<(&'static str, i64)>,
) -> ApiResult<Response> {
    let source = found
        .and_then(|f| image_source(state, f))
        .ok_or_else(|| ApiError::not_found("not_found"))?;
    let file = match (key, crate::thumbs::width(req.uri().query())) {
        (Some((kind, id)), Some(width)) => {
            // Lässt sich das Original nicht verkleinern, geht es unverändert hinaus
            crate::thumbs::ensure(state, kind, id, &source, width)
                .await
                .unwrap_or(source)
        }
        _ => source,
    };
    serve_file(file, req, IMAGE_CACHE).await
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

pub async fn logo(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    crate::access::title_visible(&state.db, &user, id).await?;
    title_image(&state, id, "logo", req).await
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
    local_or_stored(&state, found, req, Some(("thumb", id))).await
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

#[cfg(test)]
mod tests {
    use super::shown_folder;

    #[test]
    fn folder_from_the_media_root() {
        assert_eq!(
            shown_folder("Filme", "Alien (1979)", false),
            "Filme/Alien (1979)"
        );
        // Lose Filme: der Ordner um die Datei, nicht die Datei
        assert_eq!(
            shown_folder("Filme", "Sammlung/Alien (1979).mkv", true),
            "Filme/Sammlung"
        );
        assert_eq!(shown_folder("Filme", "Alien (1979).mkv", true), "Filme");
    }
}
