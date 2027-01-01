//! Bibliotheken verwalten und einlesen.

use crate::auth::{Admin, CurrentUser};
use crate::error::{ApiError, ApiResult};
use crate::library::{self, ScanReport};
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use serde::{Deserialize, Serialize};

#[derive(Serialize)]
pub struct Library {
    id: i64,
    name: String,
    kind: String,
    path: String,
    /// Titel, die es auf der Platte gibt; bei Musik die Alben
    titles: i64,
    scan: ScanReport,
    /// Cover auf der Titelseite zeigen
    show_poster: bool,
    /// Filme mit mehr als einer Datei (Fassungen); erklärt, warum es mehr Dateien als Titel gibt
    multi_file: i64,
    /// Nur solange sie wartet: die Bibliothek, die gerade einliest
    #[serde(skip_serializing_if = "Option::is_none")]
    waiting_for: Option<String>,
}

type Row = (i64, String, String, String, String, bool, i64, i64);

const SELECT: &str = "SELECT l.id, l.name, l.kind, l.path, l.scan, l.show_poster != 0,
    (SELECT COUNT(*) FROM titles t WHERE t.library_id = l.id AND t.missing_since IS NULL)
    + (SELECT COUNT(*) FROM albums a WHERE a.library_id = l.id),
    (SELECT COUNT(*) FROM titles t WHERE t.library_id = l.id AND t.kind = 'movie'
        AND t.missing_since IS NULL AND (SELECT COUNT(*) FROM files f WHERE f.title_id = t.id) > 1)
    FROM libraries l";

fn library(
    state: &AppState,
    (id, name, kind, path, scan, show_poster, titles, multi_file): Row,
) -> Library {
    let scan: ScanReport = serde_json::from_str(&scan).unwrap_or_default();
    Library {
        id,
        name,
        kind,
        path,
        titles,
        show_poster,
        multi_file,
        waiting_for: scan
            .waiting
            .then(|| library::scanning_name(state))
            .flatten(),
        scan,
    }
}

pub async fn list(
    State(state): State<AppState>,
    user: CurrentUser,
) -> ApiResult<Json<Vec<Library>>> {
    let rows: Vec<Row> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "{SELECT} WHERE {} ORDER BY l.name COLLATE NOCASE",
        user.sees_library("l.id")
    )))
    .fetch_all(&state.db)
    .await?;
    Ok(Json(rows.into_iter().map(|r| library(&state, r)).collect()))
}

#[derive(Deserialize)]
pub struct NewLibrary {
    name: String,
    kind: String,
    path: String,
    /// Cover auf der Titelseite; ohne Angabe an
    #[serde(default = "yes")]
    show_poster: bool,
    /// Automatischer Abgleich; ohne Angabe die Vorgaben. Gilt schon für das erste Einlesen.
    auto_match: Option<crate::meta::auto::Settings>,
}

fn yes() -> bool {
    true
}

/// Legt die Bibliothek mit ihren Einstellungen an und liest sie im Hintergrund ein.
pub async fn create(
    State(state): State<AppState>,
    _: Admin,
    Json(new): Json<NewLibrary>,
) -> ApiResult<(StatusCode, Json<Library>)> {
    let name = new.name.trim();
    if name.is_empty() || name.chars().count() > 100 {
        return Err(ApiError::bad_request("invalid_name"));
    }
    if !["movies", "shows", "music"].contains(&new.kind.as_str()) {
        return Err(ApiError::bad_request("invalid_kind"));
    }
    let path = new.path.trim_matches('/');
    // Die Medienordner selbst sind keine Bibliothek: Filme und Serien liegen darunter getrennt
    if path.is_empty() || library::resolve(&state.cfg.media_dir, path).is_none() {
        return Err(ApiError::bad_request("invalid_path"));
    }
    let auto_match = match &new.auto_match {
        Some(s) if !s.valid() => return Err(ApiError::bad_request("invalid_setting")),
        Some(s) => Some(serde_json::to_string(s).map_err(|_| ApiError::INTERNAL)?),
        None => None,
    };
    let id: i64 = sqlx::query_scalar(
        "INSERT INTO libraries (name, kind, path, created_at, show_poster, auto_match)
         VALUES (?, ?, ?, ?, ?, ?)
         ON CONFLICT(path) DO NOTHING RETURNING id",
    )
    .bind(name)
    .bind(&new.kind)
    .bind(path)
    .bind(now())
    .bind(new.show_poster)
    .bind(auto_match)
    .fetch_optional(&state.db)
    .await?
    .ok_or(ApiError::new(StatusCode::CONFLICT, "already_exists"))?;
    start(&state, id).await?;
    Ok((StatusCode::CREATED, Json(load(&state, id).await?)))
}

async fn load(state: &AppState, id: i64) -> ApiResult<Library> {
    let row: Option<Row> = sqlx::query_as(sqlx::AssertSqlSafe(format!("{SELECT} WHERE l.id = ?")))
        .bind(id)
        .fetch_optional(&state.db)
        .await?;
    row.map(|r| library(state, r))
        .ok_or(ApiError::not_found("not_found"))
}

/// Was das letzte Einlesen übergangen hat, mit Grund
pub async fn skipped(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
) -> ApiResult<Json<Vec<crate::scan::Skipped>>> {
    let row: Option<(Option<sqlx::types::Json<Vec<crate::scan::Skipped>>>,)> =
        sqlx::query_as("SELECT skipped FROM libraries WHERE id = ?")
            .bind(id)
            .fetch_optional(&state.db)
            .await?;
    let (list,) = row.ok_or(ApiError::not_found("not_found"))?;
    Ok(Json(list.map(|l| l.0).unwrap_or_default()))
}

/// Filme mit mehreren Dateien, mit deren Namen
pub async fn multi_file(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
) -> ApiResult<Json<Vec<serde_json::Value>>> {
    // Die Dateien als ein Feld, durch Zeilenumbruch getrennt
    let rows: Vec<(i64, String, Option<i64>, String)> = sqlx::query_as(
        "SELECT t.id, t.title, t.year,
                (SELECT group_concat(name, char(10)) FROM
                    (SELECT f.path AS name FROM files f WHERE f.title_id = t.id ORDER BY f.path))
                AS names
         FROM titles t
         WHERE t.library_id = ? AND t.kind = 'movie' AND t.missing_since IS NULL
           AND (SELECT COUNT(*) FROM files f WHERE f.title_id = t.id) > 1
         ORDER BY COALESCE(t.sort_title, t.title) COLLATE NOCASE",
    )
    .bind(id)
    .fetch_all(&state.db)
    .await?;
    Ok(Json(
        rows.into_iter()
            .map(|(id, title, year, paths)| {
                let files: Vec<&str> = paths
                    .lines()
                    .map(|p| p.rsplit('/').next().unwrap_or(p))
                    .collect();
                serde_json::json!({"id": id, "title": title, "year": year, "files": files})
            })
            .collect(),
    ))
}

/// Entfernt die Bibliothek aus dem Server. Die Dateien auf der Platte bleiben.
#[derive(Deserialize)]
pub struct LibraryChange {
    show_poster: bool,
}

/// Einstellungen einer Bibliothek ändern (bisher: Cover auf der Titelseite)
pub async fn update(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
    Json(change): Json<LibraryChange>,
) -> ApiResult<StatusCode> {
    let changed = sqlx::query("UPDATE libraries SET show_poster = ? WHERE id = ?")
        .bind(change.show_poster)
        .bind(id)
        .execute(&state.db)
        .await?
        .rows_affected();
    if changed == 0 {
        return Err(ApiError::not_found("not_found"));
    }
    Ok(StatusCode::NO_CONTENT)
}

pub async fn delete(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
) -> ApiResult<StatusCode> {
    let deleted = sqlx::query("DELETE FROM libraries WHERE id = ?")
        .bind(id)
        .execute(&state.db)
        .await?
        .rows_affected();
    if deleted == 0 {
        return Err(ApiError::not_found("not_found"));
    }
    // Ein laufendes Einlesen hielte sonst die Reihe für alle anderen besetzt
    library::stop(&state, id);
    Ok(StatusCode::NO_CONTENT)
}

/// Startet das Einlesen im Hintergrund; der Stand steht danach an der Bibliothek.
pub async fn scan(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
) -> ApiResult<StatusCode> {
    load(&state, id).await?;
    start(&state, id).await?;
    Ok(StatusCode::ACCEPTED)
}

async fn start(state: &AppState, id: i64) -> ApiResult<()> {
    if !library::begin(&state.db, id).await? {
        return Err(ApiError::new(StatusCode::CONFLICT, "scan_running"));
    }
    let state = state.clone();
    tokio::spawn(async move {
        library::run(&state, id).await;
    });
    Ok(())
}

#[derive(Deserialize)]
pub struct FolderQuery {
    #[serde(default)]
    path: String,
}

#[derive(Serialize)]
pub struct Folders {
    path: String,
    folders: Vec<String>,
}

/// Unterordner im Medienordner, für die Auswahl beim Anlegen.
pub async fn folders(
    State(state): State<AppState>,
    _: Admin,
    Query(q): Query<FolderQuery>,
) -> ApiResult<Json<Folders>> {
    let path = q.path.trim_matches('/').to_owned();
    let dir = library::resolve(&state.cfg.media_dir, &path)
        .ok_or(ApiError::bad_request("invalid_path"))?;
    let folders = tokio::task::spawn_blocking(move || {
        let mut names: Vec<String> = std::fs::read_dir(dir)
            .into_iter()
            .flatten()
            .filter_map(Result::ok)
            .filter(|e| std::fs::metadata(e.path()).is_ok_and(|m| m.is_dir()))
            .filter_map(|e| e.file_name().into_string().ok())
            .filter(|n| !n.starts_with(['.', '@', '#']))
            .collect();
        names.sort_by_key(|n| n.to_lowercase());
        names
    })
    .await
    .map_err(|_| ApiError::INTERNAL)?;
    Ok(Json(Folders { path, folders }))
}
