//! Automatischer Abgleich: Einstellungen je Bibliothek und die Liste „Abgleich prüfen“.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::meta::album_auto::{AlbumSuggestion, MusicSettings};
use crate::meta::auto::{Settings, Suggestion};
use crate::meta::{self, Keys, Kind, album, apply};
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use serde::{Deserialize, Serialize};
use serde_json::Value;

/// Art der Bibliothek: Musik hat eigene Einstellungen
async fn kind_of(state: &AppState, library: i64) -> ApiResult<String> {
    sqlx::query_scalar("SELECT kind FROM libraries WHERE id = ?")
        .bind(library)
        .fetch_optional(&state.db)
        .await?
        .ok_or(ApiError::not_found("not_found"))
}

/// Prüft Einstellungen nach der Art der Bibliothek; zurück kommt das JSON zum Speichern
pub fn settings_json(kind: &str, value: Value) -> ApiResult<String> {
    let bad = || ApiError::bad_request("invalid_setting");
    let json = if kind == "music" {
        let s: MusicSettings = serde_json::from_value(value).map_err(|_| bad())?;
        if !s.valid() {
            return Err(bad());
        }
        serde_json::to_string(&s)
    } else {
        let s: Settings = serde_json::from_value(value).map_err(|_| bad())?;
        if !s.valid() {
            return Err(bad());
        }
        serde_json::to_string(&s)
    };
    json.map_err(|_| ApiError::INTERNAL)
}

pub async fn get_settings(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
) -> ApiResult<Json<Value>> {
    let value = if kind_of(&state, id).await? == "music" {
        serde_json::to_value(MusicSettings::load(&state.db, id).await?)
    } else {
        serde_json::to_value(Settings::load(&state.db, id).await?)
    };
    Ok(Json(value.map_err(|_| ApiError::INTERNAL)?))
}

#[derive(Deserialize)]
pub struct DefaultsQuery {
    kind: Option<String>,
}

/// Vorgaben für eine neue Bibliothek, bevor es sie gibt; `?kind=music` für Musik
pub async fn default_settings(_: Admin, Query(q): Query<DefaultsQuery>) -> ApiResult<Json<Value>> {
    let value = if q.kind.as_deref() == Some("music") {
        serde_json::to_value(MusicSettings::default())
    } else {
        serde_json::to_value(Settings::default())
    };
    Ok(Json(value.map_err(|_| ApiError::INTERNAL)?))
}

pub async fn put_settings(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
    Json(new): Json<Value>,
) -> ApiResult<Json<Value>> {
    let json = settings_json(&kind_of(&state, id).await?, new)?;
    sqlx::query("UPDATE libraries SET auto_match = ? WHERE id = ?")
        .bind(&json)
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(
        serde_json::from_str(&json).map_err(|_| ApiError::INTERNAL)?,
    ))
}

#[derive(Deserialize, Clone, Copy, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Tab {
    /// Vorschlag nicht sicher genug
    Unsure,
    /// Kein Treffer
    None,
    /// Vom automatischen Abgleich ausgenommen
    Never,
}

#[derive(Deserialize)]
pub struct ReviewQuery {
    tab: Tab,
    library: Option<i64>,
}

#[derive(Serialize)]
pub struct Item {
    /// Nummer des Titels, bei `kind` = `album` die des Albums
    id: i64,
    /// movie, show oder album
    kind: String,
    title: String,
    year: Option<i64>,
    /// Ordner ab der Bibliothek; nur bei Titeln
    folder: Option<String>,
    /// Nur bei Alben
    artist: Option<String>,
    tracks: Option<i64>,
    library: String,
    has_poster: bool,
    /// close, no_year, below_min, part, none; untried: nie automatisch versucht und ohne Angaben;
    /// bei „Nie abgleichen“ leer
    reason: Option<String>,
    /// `Suggestion`, bei Alben `AlbumSuggestion`
    best: Option<Value>,
    second: Option<Value>,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Counts {
    unsure: i64,
    none: i64,
    never: i64,
}

#[derive(Serialize)]
pub struct Review {
    counts: Counts,
    items: Vec<Item>,
    /// Alle offenen Titel (unsicher und nichts gefunden), für „Der Reihe nach abgleichen“
    open: Vec<i64>,
    /// Ebenso die offenen Alben; sie kommen nach den Titeln dran
    open_albums: Vec<i64>,
}

type ItemRow = (
    i64,
    String,
    String,
    Option<i64>,
    String,
    String,
    bool,
    Option<String>,
    Option<String>,
    Option<String>,
);

type AlbumRow = (
    i64,
    String,
    String,
    Option<i64>,
    i64,
    String,
    bool,
    Option<String>,
    Option<String>,
    Option<String>,
);

/// Gilt für alle drei Reiter: Titel da, nicht abgeglichen bzw. ausgenommen
const BASE: &str = "FROM titles t JOIN libraries l ON l.id = t.library_id
    LEFT JOIN auto_review r ON r.title_id = t.id
    WHERE t.missing_since IS NULL AND (?1 IS NULL OR t.library_id = ?1)";

/// Dasselbe für Alben
const ALBUM_BASE: &str = "FROM albums a JOIN libraries l ON l.id = a.library_id
    LEFT JOIN album_review r ON r.album_id = a.id
    WHERE (?1 IS NULL OR a.library_id = ?1)";

/// Bedingungen (unsicher, kein Treffer, ausgenommen) je Reiter, für Titel und für Alben
struct Filters {
    unsure: String,
    none: String,
    never: &'static str,
}

impl Filters {
    fn of(&self, tab: Tab) -> String {
        match tab {
            Tab::Unsure => self.unsure.clone(),
            Tab::None => self.none.clone(),
            Tab::Never => self.never.to_owned(),
        }
    }
}

fn title_filters() -> Filters {
    // Offen ist, was nicht abgeglichen und nicht ausgenommen ist: was der automatische
    // Abgleich nicht sicher zuordnen konnte, und Titel ohne Angaben, die er nie versucht hat
    let open = "t.matched_at IS NULL AND t.auto_never = 0";
    Filters {
        unsure: format!("{open} AND r.reason IS NOT NULL AND r.reason != 'none'"),
        none: format!("{open} AND (r.reason = 'none' OR (r.title_id IS NULL AND t.plot IS NULL))"),
        never: "t.auto_never != 0",
    }
}

fn album_filters() -> Filters {
    let open = "a.matched_at IS NULL AND a.auto_never = 0";
    Filters {
        unsure: format!("{open} AND r.reason IS NOT NULL AND r.reason != 'none'"),
        none: format!("{open} AND r.reason = 'none'"),
        never: "a.auto_never != 0",
    }
}

/// Höchstens so viele Einträge je Reiter
const LIMIT: usize = 2000;

pub async fn review(
    State(state): State<AppState>,
    _: Admin,
    Query(q): Query<ReviewQuery>,
) -> ApiResult<Json<Review>> {
    let (tf, af) = (title_filters(), album_filters());
    let parse = |s: Option<String>| s.and_then(|s| serde_json::from_str::<Value>(&s).ok());
    let reason = |r: Option<String>| r.filter(|_| q.tab != Tab::Never);
    let titles: Vec<ItemRow> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT t.id, t.kind, t.title, t.year, t.folder, l.name,
                (t.poster IS NOT NULL OR t.poster_dl IS NOT NULL),
                COALESCE(r.reason, 'untried'), r.best, r.second
         {BASE} AND {} ORDER BY t.title COLLATE NOCASE LIMIT {LIMIT}",
        tf.of(q.tab)
    )))
    .bind(q.library)
    .fetch_all(&state.db)
    .await?;
    let albums: Vec<AlbumRow> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT a.id, COALESCE(a.name_web, a.name), COALESCE(a.artist_web, a.artist),
                COALESCE(a.year_web, a.year),
                (SELECT COUNT(*) FROM tracks k WHERE k.album_id = a.id), l.name,
                (a.cover IS NOT NULL OR a.cover_dl IS NOT NULL OR a.cover_web IS NOT NULL),
                COALESCE(r.reason, 'untried'), r.best, r.second
         {ALBUM_BASE} AND {} ORDER BY 2 COLLATE NOCASE LIMIT {LIMIT}",
        af.of(q.tab)
    )))
    .bind(q.library)
    .fetch_all(&state.db)
    .await?;
    let mut items: Vec<Item> = titles
        .into_iter()
        .map(
            |(id, kind, title, year, folder, library, has_poster, r, best, second)| Item {
                id,
                kind,
                title,
                year,
                folder: Some(folder),
                artist: None,
                tracks: None,
                library,
                has_poster,
                reason: reason(r),
                best: parse(best),
                second: parse(second),
            },
        )
        .chain(albums.into_iter().map(
            |(id, title, artist, year, tracks, library, has_poster, r, best, second)| Item {
                id,
                kind: "album".to_owned(),
                title,
                year,
                folder: None,
                artist: Some(artist),
                tracks: Some(tracks),
                library,
                has_poster,
                reason: reason(r),
                best: parse(best),
                second: parse(second),
            },
        ))
        .collect();
    items.sort_by_cached_key(|i| i.title.to_lowercase());
    items.truncate(LIMIT);
    let count = async |base: &str, f: &Filters| -> ApiResult<Counts> {
        Ok(sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "SELECT
               COALESCE(SUM({}), 0) AS unsure,
               COALESCE(SUM({}), 0) AS none,
               COALESCE(SUM({}), 0) AS never
             {base}",
            f.unsure, f.none, f.never
        )))
        .bind(q.library)
        .fetch_one(&state.db)
        .await?)
    };
    let (t, a) = (count(BASE, &tf).await?, count(ALBUM_BASE, &af).await?);
    let counts = Counts {
        unsure: t.unsure + a.unsure,
        none: t.none + a.none,
        never: t.never + a.never,
    };
    let open: Vec<i64> = sqlx::query_scalar(sqlx::AssertSqlSafe(format!(
        "SELECT t.id {BASE} AND (({}) OR ({}))
         ORDER BY COALESCE(t.sort_title, t.title) COLLATE NOCASE",
        tf.unsure, tf.none
    )))
    .bind(q.library)
    .fetch_all(&state.db)
    .await?;
    let open_albums: Vec<i64> = sqlx::query_scalar(sqlx::AssertSqlSafe(format!(
        "SELECT a.id {ALBUM_BASE} AND (({}) OR ({}))
         ORDER BY COALESCE(a.name_web, a.name) COLLATE NOCASE",
        af.unsure, af.none
    )))
    .bind(q.library)
    .fetch_all(&state.db)
    .await?;
    Ok(Json(Review {
        counts,
        items,
        open,
        open_albums,
    }))
}

/// „Passt“: Der Verwalter hat den Treffer bestätigt. Alles in der Bibliothek Angehakte wird
/// überschrieben, Titel und Cover immer; gesperrte Felder bleiben (`Settings::confirmed`).
pub async fn accept(
    State(state): State<AppState>,
    _: Admin,
    Path(title): Path<i64>,
) -> ApiResult<StatusCode> {
    let row: Option<(String, i64, Option<String>)> = sqlx::query_as(
        "SELECT t.kind, t.library_id, r.best FROM titles t
         JOIN auto_review r ON r.title_id = t.id WHERE t.id = ?",
    )
    .bind(title)
    .fetch_optional(&state.db)
    .await?;
    let (kind, library, best) = row.ok_or(ApiError::not_found("not_found"))?;
    let best: Suggestion = best
        .and_then(|b| serde_json::from_str(&b).ok())
        .ok_or(ApiError::not_found("not_found"))?;
    let settings = Settings::load(&state.db, library).await?;
    let keys = settings.keys(&Keys::load(&state.db).await?);
    let kind = Kind::of(&kind);
    let details = meta::details(&state, &keys, kind, &best.source, &best.id).await?;
    let episodes = if kind == Kind::Show {
        let seasons: Vec<i64> =
            sqlx::query_scalar("SELECT DISTINCT season FROM episodes WHERE title_id = ?")
                .bind(title)
                .fetch_all(&state.db)
                .await?;
        meta::episodes(&state, &keys, &best.source, &best.id, &seasons)
            .await
            .unwrap_or_default()
    } else {
        Vec::new()
    };
    apply::apply(&state, title, &details, &episodes, &settings.confirmed()).await?;
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Deserialize)]
pub struct Never {
    never: bool,
}

/// „Nie abgleichen“: Der automatische Abgleich lässt den Titel aus, von Hand geht es weiter.
pub async fn never(
    State(state): State<AppState>,
    _: Admin,
    Path(title): Path<i64>,
    Json(req): Json<Never>,
) -> ApiResult<StatusCode> {
    let mut tx = state.db.begin_with("BEGIN IMMEDIATE").await?;
    let changed = sqlx::query("UPDATE titles SET auto_never = ? WHERE id = ?")
        .bind(req.never)
        .bind(title)
        .execute(&mut *tx)
        .await?
        .rows_affected();
    if changed == 0 {
        return Err(ApiError::not_found("not_found"));
    }
    sqlx::query("DELETE FROM auto_review WHERE title_id = ?")
        .bind(title)
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}

/// „Passt“ bei einem Album: Der Verwalter hat den Treffer bestätigt. Alles in der
/// Bibliothek Angehakte wird überschrieben, Name und Cover immer.
pub async fn accept_album(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
) -> ApiResult<StatusCode> {
    let best: Option<Option<String>> =
        sqlx::query_scalar("SELECT best FROM album_review WHERE album_id = ?")
            .bind(id)
            .fetch_optional(&state.db)
            .await?;
    let best: AlbumSuggestion = best
        .flatten()
        .and_then(|b| serde_json::from_str(&b).ok())
        .ok_or(ApiError::not_found("not_found"))?;
    let local = album::local(&state, id)
        .await?
        .ok_or(ApiError::not_found("not_found"))?;
    let settings = MusicSettings::load(&state.db, local.library_id).await?;
    let keys = settings.keys(&Keys::load(&state.db).await?);
    let details = album::details(&state, &keys, &best.source, &best.id).await?;
    // Bestätigt: wie bei Filmen alles Angehakte überschreiben, Name und Cover immer
    let mut fields = settings.fields();
    fields.extend(["name", "cover"]);
    album::apply(&state, &keys, &local, &details, &fields, false).await?;
    Ok(StatusCode::NO_CONTENT)
}

/// „Nie abgleichen“ bei einem Album: Der automatische Abgleich lässt es aus, von Hand geht
/// es weiter.
pub async fn never_album(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
    Json(req): Json<Never>,
) -> ApiResult<StatusCode> {
    let mut tx = state.db.begin_with("BEGIN IMMEDIATE").await?;
    let changed = sqlx::query("UPDATE albums SET auto_never = ? WHERE id = ?")
        .bind(req.never)
        .bind(id)
        .execute(&mut *tx)
        .await?
        .rows_affected();
    if changed == 0 {
        return Err(ApiError::not_found("not_found"));
    }
    sqlx::query("DELETE FROM album_review WHERE album_id = ?")
        .bind(id)
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;
    Ok(StatusCode::NO_CONTENT)
}
