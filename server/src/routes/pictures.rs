//! Bilder eines Titels von Hand wählen (aus den Quellen oder eine eigene Datei) und die
//! Titel, in denen ein Mensch aus der Besetzung sonst noch vorkommt.

use crate::auth::{Admin, CurrentUser, random_token};
use crate::error::{ApiError, ApiResult};
use crate::meta::{self, Art, Keys, Kind, PersonInfo, Picture, SourceError, images, tmdb};
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::body::Bytes;
use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use serde::{Deserialize, Serialize};

#[derive(Deserialize, Clone, Copy, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Slot {
    Poster,
    Backdrop,
    Logo,
    /// Cover einer Staffel; die Nummer steht daneben in der Anfrage
    Season,
}

impl Slot {
    /// Spalte in `titles` und Name der Sperre; beides feste Wörter
    const fn column(self) -> (&'static str, &'static str) {
        match self {
            Self::Backdrop => ("backdrop_dl", "backdrop"),
            Self::Logo => ("logo_dl", "logo"),
            Self::Poster | Self::Season => ("poster_dl", "cover"),
        }
    }
}

#[derive(Deserialize)]
pub struct SlotQuery {
    kind: Slot,
    season: Option<i64>,
    /// Nummern des im Abgleich gewählten Treffers. Sie gehen den gespeicherten vor, damit
    /// die Bilder zum Treffer passen, bevor er übernommen ist.
    tmdb_id: Option<String>,
    tvdb_id: Option<String>,
}

/// Staffeln zählen ab 0 (Specials); mehr als ein paar hundert hat keine Serie
fn season_of(slot: Slot, season: Option<i64>) -> ApiResult<Option<i64>> {
    match (slot, season) {
        (Slot::Season, Some(n)) if (0..=999).contains(&n) => Ok(Some(n)),
        (Slot::Season, _) => Err(ApiError::bad_request("invalid_season")),
        _ => Ok(None),
    }
}

#[derive(Serialize)]
pub struct Pictures {
    pictures: Vec<Picture>,
    /// Quellen, die nichts liefern konnten (kein Schlüssel, nicht erreichbar)
    errors: Vec<SourceError>,
}

/// Was TMDB, TheTVDB und fanart.tv bei bekannter Nummer an Bildern zu einem Titel haben.
pub async fn list(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
    Query(q): Query<SlotQuery>,
) -> ApiResult<Json<Pictures>> {
    let (kind, tmdb, tvdb): (String, Option<String>, Option<String>) =
        sqlx::query_as("SELECT kind, tmdb_id, tvdb_id FROM titles WHERE id = ?")
            .bind(id)
            .fetch_optional(&state.db)
            .await?
            .ok_or(ApiError::not_found("not_found"))?;
    let kind = Kind::of(&kind);
    // Mit einem Treffer zählen nur seine Nummern: Eine gespeicherte daneben gehörte zu einem
    // anderen Titel.
    let chosen = |source: &str, id: Option<String>| id.filter(|id| meta::valid_id(source, id));
    let (tmdb, tvdb) = match (chosen("tmdb", q.tmdb_id), chosen("tvdb", q.tvdb_id)) {
        (None, None) => (tmdb, tvdb),
        given => given,
    };
    let keys = Keys::load(&state.db).await?;
    let art = match q.kind {
        Slot::Backdrop => Art::Backdrop,
        Slot::Logo => Art::Logo,
        Slot::Poster | Slot::Season => Art::Poster,
    };
    let season = season_of(q.kind, q.season)?;
    // fanart.tv kennt Filme unter der TMDB-Nummer, Serien unter der von TheTVDB
    let fanart_id = match kind {
        Kind::Movie => tmdb.clone(),
        Kind::Show => tvdb.clone(),
    };
    let mut out = Pictures {
        pictures: Vec::new(),
        errors: Vec::new(),
    };
    let mut take = |source: &'static str, got: meta::MetaResult<Vec<Picture>>| match got {
        Ok(found) => out.pictures.extend(found),
        Err(e) => out.errors.push(SourceError {
            source,
            code: e.code(),
        }),
    };
    if let Some(id) = tmdb.filter(|_| keys.tmdb().is_some()) {
        take(
            "tmdb",
            match season {
                Some(n) => meta::tmdb::season_pictures(&state, &keys, &id, n).await,
                None => meta::tmdb::pictures(&state, &keys, kind, &id, art).await,
            },
        );
    }
    if let Some(id) = tvdb.filter(|_| keys.tvdb().is_some()) {
        take(
            "tvdb",
            match season {
                Some(n) => meta::tvdb::season_pictures(&state, &keys, &id, n).await,
                None => meta::tvdb::pictures(&state, &keys, kind, &id, art).await,
            },
        );
    }
    if let (Some(id), None, Some(_)) = (fanart_id, season, keys.fanart()) {
        match meta::fanart::title_pictures(&state, &keys, kind, &id, art).await {
            // Kein Bild bei fanart.tv ist kein Fehler
            Err(meta::MetaError::NotFound) => {}
            got => take(meta::fanart::SOURCE, got),
        }
    }
    Ok(Json(out))
}

/// Trägt ein abgelegtes Bild ein und sperrt das Feld: Der nächste Abgleich lässt es stehen,
/// und es gilt vor einem Bild neben der Datei.
async fn apply(
    state: &AppState,
    title: i64,
    slot: Slot,
    season: Option<i64>,
    name: String,
) -> ApiResult<StatusCode> {
    if let Some(season) = season {
        // Von Hand gewählt: gilt vor dem Bild im Ordner, und der Abgleich lässt es stehen
        let old: Option<String> =
            sqlx::query_scalar("SELECT cover_dl FROM season_art WHERE title_id = ? AND season = ?")
                .bind(title)
                .bind(season)
                .fetch_optional(&state.db)
                .await?
                .flatten();
        sqlx::query(
            "INSERT INTO season_art (title_id, season, cover_dl, picked) VALUES (?, ?, ?, 1)
             ON CONFLICT (title_id, season) DO UPDATE
             SET cover_dl = excluded.cover_dl, picked = 1",
        )
        .bind(title)
        .bind(season)
        .bind(&name)
        .execute(&state.db)
        .await?;
        if let Some(old) = old.filter(|old| *old != name) {
            tokio::fs::remove_file(images::dir(state).join(old))
                .await
                .ok();
        }
        crate::media_images::sync(state, crate::media_images::Only::Title(title)).await;
        return Ok(StatusCode::NO_CONTENT);
    }
    let (column, lock) = slot.column();
    let old: Option<String> = sqlx::query_scalar(sqlx::AssertSqlSafe(format!(
        "SELECT {column} FROM titles WHERE id = ?"
    )))
    .bind(title)
    .fetch_one(&state.db)
    .await?;
    sqlx::query(sqlx::AssertSqlSafe(format!(
        "UPDATE titles SET {column} = ?1,
            locked = (SELECT json_group_array(value) FROM (
                SELECT value FROM json_each(titles.locked) UNION SELECT ?2))
         WHERE id = ?3"
    )))
    .bind(&name)
    .bind(lock)
    .bind(title)
    .execute(&state.db)
    .await?;
    if slot == Slot::Poster {
        // Die Seite des Titels färbt sich nach dem neuen Plakat
        let file = images::dir(state).join(&name);
        let color = tokio::task::spawn_blocking(move || crate::color::of_image(&file))
            .await
            .map_err(|_| ApiError::INTERNAL)?;
        sqlx::query("UPDATE titles SET color = ? WHERE id = ?")
            .bind(color)
            .bind(title)
            .execute(&state.db)
            .await?;
    }
    if let Some(old) = old.filter(|old| *old != name) {
        tokio::fs::remove_file(images::dir(state).join(old))
            .await
            .ok();
    }
    crate::media_images::sync(state, crate::media_images::Only::Title(title)).await;
    Ok(StatusCode::NO_CONTENT)
}

async fn exists(state: &AppState, title: i64) -> ApiResult<()> {
    sqlx::query_scalar::<_, i64>("SELECT id FROM titles WHERE id = ?")
        .bind(title)
        .fetch_optional(&state.db)
        .await?
        .map(|_| ())
        .ok_or(ApiError::not_found("not_found"))
}

/// Jedes gewählte Bild bekommt einen neuen Namen; so zeigt kein Zwischenspeicher das alte
fn stem(title: i64, slot: Slot, season: Option<i64>) -> String {
    let kind = match (slot, season) {
        (_, Some(n)) => format!("season{n}"),
        (Slot::Backdrop, _) => "backdrop".to_owned(),
        (Slot::Logo, _) => "logo".to_owned(),
        _ => "poster".to_owned(),
    };
    let salt: String = random_token()
        .chars()
        .filter(char::is_ascii_alphanumeric)
        .take(8)
        .collect();
    format!("t{title}-{kind}-{salt}")
}

#[derive(Deserialize)]
pub struct Pick {
    kind: Slot,
    season: Option<i64>,
    url: String,
}

/// Übernimmt ein Bild einer Quelle. Geladen wird nur von deren Bildrechnern.
pub async fn pick(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
    Json(req): Json<Pick>,
) -> ApiResult<StatusCode> {
    exists(&state, id).await?;
    let season = season_of(req.kind, req.season)?;
    let name = images::store(&state, &req.url, &stem(id, req.kind, season))
        .await
        .ok_or(ApiError::bad_request("image_not_loaded"))?;
    apply(&state, id, req.kind, season, name).await
}

/// Übernimmt eine eigene Bilddatei (JPG, PNG oder WebP).
pub async fn upload(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
    Query(q): Query<SlotQuery>,
    bytes: Bytes,
) -> ApiResult<StatusCode> {
    exists(&state, id).await?;
    let season = season_of(q.kind, q.season)?;
    let format = images::checked(&bytes).ok_or(ApiError::bad_request("not_an_image"))?;
    let name = images::save(&state, bytes.to_vec(), format, &stem(id, q.kind, season))
        .await
        .ok_or(ApiError::INTERNAL)?;
    apply(&state, id, q.kind, season, name).await
}

/// Entfernt das Logo: Das geladene geht, und gesperrt ohne geladenes gilt auch keins neben
/// der Datei (`titles::logo_shown`). Der Abgleich lädt danach keins mehr.
pub async fn remove_logo(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
) -> ApiResult<StatusCode> {
    exists(&state, id).await?;
    let old: Option<String> = sqlx::query_scalar("SELECT logo_dl FROM titles WHERE id = ?")
        .bind(id)
        .fetch_one(&state.db)
        .await?;
    sqlx::query(
        "UPDATE titles SET logo_dl = NULL,
            locked = (SELECT json_group_array(value) FROM (
                SELECT value FROM json_each(titles.locked) UNION SELECT 'logo'))
         WHERE id = ?",
    )
    .bind(id)
    .execute(&state.db)
    .await?;
    if let Some(old) = old {
        tokio::fs::remove_file(images::dir(&state).join(old))
            .await
            .ok();
    }
    crate::media_images::sync(&state, crate::media_images::Only::Title(id)).await;
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Deserialize)]
pub struct PersonQuery {
    name: String,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Appearance {
    id: i64,
    /// „movie“ oder „show“
    kind: String,
    title: String,
    year: Option<i64>,
    /// „actor“, „director“ oder „writer“
    job: String,
    role: Option<String>,
    /// Bei Serien: in so vielen Folgen dabei
    episodes: Option<i64>,
    has_poster: bool,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct PersonAlbum {
    id: i64,
    name: String,
    year: Option<i64>,
    has_cover: bool,
}

#[derive(Serialize)]
pub struct Person {
    titles: Vec<Appearance>,
    /// Alben, deren Künstler genauso heißt
    albums: Vec<PersonAlbum>,
    /// Lebensdaten und Biografie von TMDB; fehlt ohne Abgleich oder ohne Schlüssel
    #[serde(skip_serializing_if = "Option::is_none")]
    info: Option<PersonInfo>,
}

/// So lange gelten geholte Angaben zu einer Person
const PERSON_INFO_DAYS: i64 = 30;

/// Lebensdaten und Biografie: aus dem Vorrat, sonst frisch von TMDB. Gelingt der Abruf
/// nicht, gilt der alte Stand, sonst gibt es keine Angaben.
async fn person_info(state: &AppState, name: &str) -> ApiResult<Option<PersonInfo>> {
    let tmdb_id: Option<String> = sqlx::query_scalar(
        "SELECT tmdb_id FROM people WHERE name = ? COLLATE NOCASE AND tmdb_id IS NOT NULL
         LIMIT 1",
    )
    .bind(name)
    .fetch_optional(&state.db)
    .await?;
    let Some(tmdb_id) = tmdb_id else {
        return Ok(None);
    };
    let stored: Option<(PersonInfo, i64)> = sqlx::query_as::<
        _,
        (
            Option<String>,
            Option<String>,
            Option<String>,
            Option<String>,
            i64,
        ),
    >(
        "SELECT birthday, deathday, place, bio, fetched_at FROM person_info WHERE tmdb_id = ?",
    )
    .bind(&tmdb_id)
    .fetch_optional(&state.db)
    .await?
    .map(|(birthday, deathday, place, bio, at)| {
        (
            PersonInfo {
                birthday,
                deathday,
                place,
                bio,
            },
            at,
        )
    });
    if let Some((info, at)) = &stored
        && now() - at < PERSON_INFO_DAYS * 86_400
    {
        return Ok(Some(info.clone()));
    }
    let keys = Keys::load(&state.db).await?;
    match tmdb::person(state, &keys, &tmdb_id).await {
        Ok(info) => {
            sqlx::query(
                "INSERT INTO person_info (tmdb_id, birthday, deathday, place, bio, fetched_at)
                 VALUES (?, ?, ?, ?, ?, ?)
                 ON CONFLICT (tmdb_id) DO UPDATE SET birthday = excluded.birthday,
                    deathday = excluded.deathday, place = excluded.place, bio = excluded.bio,
                    fetched_at = excluded.fetched_at",
            )
            .bind(&tmdb_id)
            .bind(&info.birthday)
            .bind(&info.deathday)
            .bind(&info.place)
            .bind(&info.bio)
            .bind(now())
            .execute(&state.db)
            .await?;
            Ok(Some(info))
        }
        Err(_) => Ok(stored.map(|(info, _)| info)),
    }
}

/// Wo ein Mensch aus der Besetzung in der eigenen Bibliothek sonst noch vorkommt.
pub async fn person(
    State(state): State<AppState>,
    user: CurrentUser,
    Query(q): Query<PersonQuery>,
) -> ApiResult<Json<Person>> {
    let name = q.name.trim();
    if name.is_empty() || name.len() > 200 {
        return Err(ApiError::bad_request("invalid_name"));
    }
    let titles = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT t.id, t.kind, t.title, t.year, p.kind AS job, p.role, p.episodes,
                (t.poster IS NOT NULL OR t.poster_dl IS NOT NULL) AS has_poster
         FROM people p JOIN titles t ON t.id = p.title_id
         WHERE p.name = ? COLLATE NOCASE AND t.missing_since IS NULL AND {}
         GROUP BY t.id ORDER BY t.year DESC, t.title LIMIT 200",
        user.sees_title("t")
    )))
    .bind(name)
    .fetch_all(&state.db)
    .await?;
    let albums = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT id, COALESCE(name_web, name) AS name, COALESCE(year_web, year) AS year,
                (cover IS NOT NULL OR cover_dl IS NOT NULL OR cover_web IS NOT NULL) AS has_cover
         FROM albums WHERE COALESCE(artist_web, artist) = ? COLLATE NOCASE AND {}
         ORDER BY 3 DESC, 2 LIMIT 200",
        user.sees_library("library_id")
    )))
    .bind(name)
    .fetch_all(&state.db)
    .await?;
    let info = person_info(&state, name).await?;
    Ok(Json(Person {
        titles,
        albums,
        info,
    }))
}

/// Das Cover einer Staffel: von Hand gewählt, sonst das im Ordner, sonst das geholte.
pub async fn season_cover(
    State(state): State<AppState>,
    user: CurrentUser,
    Path((id, season)): Path<(i64, i64)>,
    req: axum::extract::Request,
) -> ApiResult<axum::response::Response> {
    crate::access::title_visible(&state.db, &user, id).await?;
    let found: Option<(String, Option<String>, Option<String>, bool)> = sqlx::query_as(
        "SELECT l.path, a.local, a.cover_dl, a.picked FROM season_art a
         JOIN titles t ON t.id = a.title_id JOIN libraries l ON l.id = t.library_id
         WHERE a.title_id = ? AND a.season = ?",
    )
    .bind(id)
    .bind(season)
    .fetch_optional(&state.db)
    .await?;
    let found = found.map(|(library, local, stored, picked)| {
        (
            library,
            super::titles::season_local(local, stored.as_deref(), picked),
            stored,
        )
    });
    // Je Titel höchstens 1000 Staffeln: eine Nummer für die verkleinerten Fassungen
    super::titles::local_or_stored(&state, found, req, Some(("season", id * 1000 + season))).await
}
