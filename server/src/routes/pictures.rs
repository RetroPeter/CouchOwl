//! Bilder eines Titels von Hand wählen (aus den Quellen oder eine eigene Datei) und die
//! Titel, in denen ein Mensch aus der Besetzung sonst noch vorkommt.

use crate::auth::{Admin, CurrentUser, random_token};
use crate::error::{ApiError, ApiResult};
use crate::meta::{self, Keys, Kind, Picture, SourceError, images};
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
}

impl Slot {
    /// Spalte in `titles` und Name der Sperre; beides feste Wörter
    const fn names(self) -> (&'static str, &'static str) {
        match self {
            Self::Poster => ("poster_dl", "cover"),
            Self::Backdrop => ("backdrop_dl", "backdrop"),
        }
    }
}

#[derive(Deserialize)]
pub struct SlotQuery {
    kind: Slot,
}

#[derive(Serialize)]
pub struct Pictures {
    pictures: Vec<Picture>,
    /// Quellen, die nichts liefern konnten (kein Schlüssel, nicht erreichbar)
    errors: Vec<SourceError>,
}

/// Was TMDB und, bei bekannter Nummer, TheTVDB an Bildern zu einem Titel haben.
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
    let keys = Keys::load(&state.db).await?;
    let backdrop = q.kind == Slot::Backdrop;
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
            meta::tmdb::pictures(&state, &keys, kind, &id, backdrop).await,
        );
    }
    if let Some(id) = tvdb.filter(|_| keys.tvdb().is_some()) {
        take(
            "tvdb",
            meta::tvdb::pictures(&state, &keys, kind, &id, backdrop).await,
        );
    }
    Ok(Json(out))
}

/// Trägt ein abgelegtes Bild ein und sperrt das Feld: Der nächste Abgleich lässt es stehen,
/// und es gilt vor einem Bild neben der Datei.
async fn apply(state: &AppState, title: i64, slot: Slot, name: String) -> ApiResult<StatusCode> {
    let (column, lock) = slot.names();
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
fn stem(title: i64, slot: Slot) -> String {
    let kind = if slot == Slot::Poster {
        "poster"
    } else {
        "backdrop"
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
    let name = images::store(&state, &req.url, &stem(id, req.kind))
        .await
        .ok_or(ApiError::bad_request("image_not_loaded"))?;
    apply(&state, id, req.kind, name).await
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
    let format = images::checked(&bytes).ok_or(ApiError::bad_request("not_an_image"))?;
    let name = images::save(&state, bytes.to_vec(), format, &stem(id, q.kind))
        .await
        .ok_or(ApiError::INTERNAL)?;
    apply(&state, id, q.kind, name).await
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
}

/// Wo ein Mensch aus der Besetzung in der eigenen Bibliothek sonst noch vorkommt.
pub async fn person(
    State(state): State<AppState>,
    _: CurrentUser,
    Query(q): Query<PersonQuery>,
) -> ApiResult<Json<Person>> {
    let name = q.name.trim();
    if name.is_empty() || name.len() > 200 {
        return Err(ApiError::bad_request("invalid_name"));
    }
    let titles = sqlx::query_as(
        "SELECT t.id, t.kind, t.title, t.year, p.kind AS job, p.role,
                (t.poster IS NOT NULL OR t.poster_dl IS NOT NULL) AS has_poster
         FROM people p JOIN titles t ON t.id = p.title_id
         WHERE p.name = ? COLLATE NOCASE AND t.missing_since IS NULL
         GROUP BY t.id ORDER BY t.year DESC, t.title LIMIT 200",
    )
    .bind(name)
    .fetch_all(&state.db)
    .await?;
    let albums = sqlx::query_as(
        "SELECT id, name, year, (cover IS NOT NULL OR cover_dl IS NOT NULL) AS has_cover
         FROM albums WHERE artist = ? COLLATE NOCASE ORDER BY year DESC, name LIMIT 200",
    )
    .bind(name)
    .fetch_all(&state.db)
    .await?;
    Ok(Json(Person { titles, albums }))
}
