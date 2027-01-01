//! Automatischer Abgleich: Einstellungen je Bibliothek und die Liste „Abgleich prüfen“.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::meta::auto::{Settings, Suggestion};
use crate::meta::{self, Keys, Kind, apply};
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use serde::{Deserialize, Serialize};

pub async fn get_settings(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
) -> ApiResult<Json<Settings>> {
    Ok(Json(Settings::load(&state.db, id).await?))
}

/// Vorgaben für eine neue Bibliothek, bevor es sie gibt
pub async fn default_settings(_: Admin) -> Json<Settings> {
    Json(Settings::default())
}

pub async fn put_settings(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
    Json(new): Json<Settings>,
) -> ApiResult<Json<Settings>> {
    if !new.valid() {
        return Err(ApiError::bad_request("invalid_setting"));
    }
    let json = serde_json::to_string(&new).map_err(|_| ApiError::INTERNAL)?;
    let changed = sqlx::query("UPDATE libraries SET auto_match = ? WHERE id = ?")
        .bind(json)
        .bind(id)
        .execute(&state.db)
        .await?
        .rows_affected();
    if changed == 0 {
        return Err(ApiError::not_found("not_found"));
    }
    Ok(Json(new))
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
    title_id: i64,
    kind: String,
    title: String,
    year: Option<i64>,
    /// Ordner ab der Bibliothek
    folder: String,
    library: String,
    has_poster: bool,
    /// close, no_year, below_min, part, none; untried: nie automatisch versucht und ohne Angaben;
    /// bei „Nie abgleichen“ leer
    reason: Option<String>,
    best: Option<Suggestion>,
    second: Option<Suggestion>,
}

#[derive(Serialize, Default)]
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

/// Gilt für alle drei Reiter: Titel da, nicht abgeglichen bzw. ausgenommen
const BASE: &str = "FROM titles t JOIN libraries l ON l.id = t.library_id
    LEFT JOIN auto_review r ON r.title_id = t.id
    WHERE t.missing_since IS NULL AND (?1 IS NULL OR t.library_id = ?1)";

pub async fn review(
    State(state): State<AppState>,
    _: Admin,
    Query(q): Query<ReviewQuery>,
) -> ApiResult<Json<Review>> {
    // Offen ist, was nicht abgeglichen und nicht ausgenommen ist: was der automatische
    // Abgleich nicht sicher zuordnen konnte, und Titel ohne Angaben, die er nie versucht hat
    let open = "t.matched_at IS NULL AND t.auto_never = 0";
    let unsure = format!("{open} AND r.reason IS NOT NULL AND r.reason != 'none'");
    let none = format!("{open} AND (r.reason = 'none' OR (r.title_id IS NULL AND t.plot IS NULL))");
    let filter = match q.tab {
        Tab::Unsure => unsure.clone(),
        Tab::None => none.clone(),
        Tab::Never => "t.auto_never != 0".to_owned(),
    };
    let rows: Vec<ItemRow> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT t.id, t.kind, t.title, t.year, t.folder, l.name,
                (t.poster IS NOT NULL OR t.poster_dl IS NOT NULL),
                COALESCE(r.reason, 'untried'), r.best, r.second
         {BASE} AND {filter} ORDER BY t.title COLLATE NOCASE LIMIT 2000"
    )))
    .bind(q.library)
    .fetch_all(&state.db)
    .await?;
    let parse = |s: Option<String>| s.and_then(|s| serde_json::from_str(&s).ok());
    let items = rows
        .into_iter()
        .map(
            |(title_id, kind, title, year, folder, library, has_poster, reason, best, second)| {
                Item {
                    title_id,
                    kind,
                    title,
                    year,
                    folder,
                    library,
                    has_poster,
                    reason: reason.filter(|_| q.tab != Tab::Never),
                    best: parse(best),
                    second: parse(second),
                }
            },
        )
        .collect();
    let (unsure, none, never): (i64, i64, i64) = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT
           COALESCE(SUM({unsure}), 0),
           COALESCE(SUM({none}), 0),
           COALESCE(SUM(t.auto_never != 0), 0)
         {BASE}"
    )))
    .bind(q.library)
    .fetch_one(&state.db)
    .await?;
    let open: Vec<i64> = sqlx::query_scalar(sqlx::AssertSqlSafe(format!(
        "SELECT t.id {BASE} AND (({unsure}) OR ({none}))
         ORDER BY COALESCE(t.sort_title, t.title) COLLATE NOCASE"
    )))
    .bind(q.library)
    .fetch_all(&state.db)
    .await?;
    Ok(Json(Review {
        counts: Counts {
            unsure,
            none,
            never,
        },
        items,
        open,
    }))
}

/// „Passt“: übernimmt den besten Vorschlag mit den Einstellungen der Bibliothek.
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
    apply::apply(&state, title, &details, &episodes, &settings.options()).await?;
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
