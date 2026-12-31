//! Aufgaben, die der Verwalter anstößt und die im Hintergrund laufen.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::meta::apply::{self, Options};
use crate::meta::{self, Keys, Kind, MetaError};
use crate::state::AppState;
use crate::{library, now, sidecar};
use axum::Json;
use axum::extract::{Path, State};
use axum::http::StatusCode;
use serde::Serialize;
use std::time::Duration;

/// Alle Bibliotheken einlesen
const SCAN: &str = "scan";
/// Titel mit bekannter Nummer aus dem Netz ergänzen, ohne etwas zu überschreiben
const ENRICH: &str = "enrich";
/// Die eigene Metadaten-Datei für alle Titel schreiben
const FILES: &str = "files";
/// Intro und Abspann suchen (`segments.rs`)
pub const SEGMENTS: &str = "segments";
/// Plakate in den Kachelgrößen vorab verkleinern (`thumbs.rs`)
pub const THUMBS: &str = "thumbs";
/// Automatischer Abgleich (`meta::auto`); startet nach jedem Einlesen
pub const AUTO: &str = "auto_match";
const ALL: [&str; 6] = [SCAN, ENRICH, AUTO, FILES, SEGMENTS, THUMBS];
/// Pause zwischen zwei Titeln, damit die Quellen den Server nicht ausbremsen
const PAUSE: Duration = Duration::from_millis(300);

#[derive(Serialize, Clone, Default, Debug)]
pub struct TaskStatus {
    pub running: bool,
    pub started: Option<i64>,
    pub finished: Option<i64>,
    pub done: i64,
    pub total: i64,
    /// Was nicht ging, z. B. Titel ohne Treffer oder nicht beschreibbare Ordner
    pub skipped: i64,
    pub error: Option<&'static str>,
}

#[derive(Serialize)]
pub struct Task {
    id: &'static str,
    #[serde(flatten)]
    status: TaskStatus,
}

pub async fn list(State(state): State<AppState>, _: Admin) -> ApiResult<Json<Vec<Task>>> {
    let tasks = state.tasks.lock().map_err(|_| ApiError::INTERNAL)?;
    Ok(Json(
        ALL.iter()
            .map(|id| Task {
                id,
                status: tasks.get(id).cloned().unwrap_or_default(),
            })
            .collect(),
    ))
}

fn update(state: &AppState, id: &'static str, change: impl FnOnce(&mut TaskStatus)) {
    if let Ok(mut tasks) = state.tasks.lock() {
        change(tasks.entry(id).or_default());
    }
}

pub async fn run(
    State(state): State<AppState>,
    _: Admin,
    Path(name): Path<String>,
) -> ApiResult<StatusCode> {
    let id = *ALL
        .iter()
        .find(|id| **id == name)
        .ok_or(ApiError::not_found("not_found"))?;
    // Von Hand gestartet, prüft der Abgleich auch die Titel der Prüfliste neu (z. B. nach
    // einem neuen Schlüssel oder anderen Einstellungen)
    if id == AUTO && !running(&state, AUTO) {
        sqlx::query("DELETE FROM auto_review")
            .execute(&state.db)
            .await?;
    }
    if start(&state, id) {
        Ok(StatusCode::ACCEPTED)
    } else {
        Err(ApiError::new(StatusCode::CONFLICT, "task_running"))
    }
}

fn running(state: &AppState, id: &'static str) -> bool {
    state
        .tasks
        .lock()
        .is_ok_and(|t| t.get(id).is_some_and(|s| s.running))
}

/// Startet die Aufgabe im Hintergrund; `false`, wenn sie schon läuft.
pub fn start(state: &AppState, id: &'static str) -> bool {
    {
        let Ok(mut tasks) = state.tasks.lock() else {
            return false;
        };
        let status = tasks.entry(id).or_default();
        if status.running {
            return false;
        }
        *status = TaskStatus {
            running: true,
            started: Some(now()),
            ..Default::default()
        };
    }
    let state = state.clone();
    tokio::spawn(async move {
        let error = match id {
            SCAN => scan_all(&state).await,
            ENRICH => enrich(&state).await,
            AUTO => {
                crate::meta::auto::run(&state, |done, total, skipped| {
                    update(&state, AUTO, |s| {
                        s.done = done;
                        s.total = total;
                        s.skipped = skipped;
                    })
                })
                .await
            }
            SEGMENTS => crate::segments::run(&state, |done, total| {
                update(&state, SEGMENTS, |s| {
                    s.done = done;
                    s.total = total;
                })
            })
            .await
            .map_err(|_| DB),
            THUMBS => crate::routes::titles::prepare_thumbs(&state, |done, total| {
                update(&state, THUMBS, |s| {
                    s.done = done;
                    s.total = total;
                })
            })
            .await
            .map_err(|_| DB),
            _ => write_files(&state).await,
        }
        .err();
        update(&state, id, |s| {
            s.running = false;
            s.finished = Some(now());
            s.error = error;
        });
    });
    true
}

type TaskResult = Result<(), &'static str>;
const DB: &str = "internal";

async fn scan_all(state: &AppState) -> TaskResult {
    let libraries: Vec<i64> = sqlx::query_scalar("SELECT id FROM libraries ORDER BY id")
        .fetch_all(&state.db)
        .await
        .map_err(|_| DB)?;
    update(state, SCAN, |s| s.total = libraries.len() as i64);
    for id in libraries {
        // Läuft das Einlesen dieser Bibliothek schon, zählt sie als übersprungen
        if library::begin(&state.db, id).await.map_err(|_| DB)? {
            let report = library::run(state, id).await;
            update(state, SCAN, |s| {
                s.skipped += i64::from(report.error.is_some())
            });
        } else {
            update(state, SCAN, |s| s.skipped += 1);
        }
        update(state, SCAN, |s| s.done += 1);
    }
    Ok(())
}

async fn enrich(state: &AppState) -> TaskResult {
    let keys = Keys::load(&state.db).await.map_err(|_| DB)?;
    if keys.tmdb().is_none() && keys.tvdb().is_none() && keys.omdb().is_none() {
        return Err(MetaError::NoKey.code());
    }
    type Row = (i64, String, Option<String>, Option<String>, Option<String>);
    let titles: Vec<Row> = sqlx::query_as(
        "SELECT id, kind, tmdb_id, imdb_id, tvdb_id FROM titles
         WHERE missing_since IS NULL AND matched_at IS NULL
           AND (tmdb_id IS NOT NULL OR imdb_id IS NOT NULL OR tvdb_id IS NOT NULL)
         ORDER BY id",
    )
    .fetch_all(&state.db)
    .await
    .map_err(|_| DB)?;
    update(state, ENRICH, |s| s.total = titles.len() as i64);
    for (id, kind, tmdb, imdb, tvdb) in titles {
        let kind = Kind::of(&kind);
        let found = meta::by_ids(
            state,
            &keys,
            kind,
            tmdb.as_deref(),
            imdb.as_deref(),
            tvdb.as_deref(),
        )
        .await;
        match found {
            Ok(details) => {
                let episodes = if kind == Kind::Show {
                    let seasons: Vec<i64> = sqlx::query_scalar(
                        "SELECT DISTINCT season FROM episodes WHERE title_id = ?",
                    )
                    .bind(id)
                    .fetch_all(&state.db)
                    .await
                    .map_err(|_| DB)?;
                    meta::episodes(state, &keys, details.source, &details.id, &seasons)
                        .await
                        .unwrap_or_default()
                } else {
                    Vec::new()
                };
                let options = Options {
                    fields: None,
                    only_empty: true,
                    folder_title_empty: false,
                };
                if apply::apply(state, id, &details, &episodes, &options)
                    .await
                    .is_err()
                {
                    update(state, ENRICH, |s| s.skipped += 1);
                }
            }
            // Ein falscher Schlüssel oder eine ausgefallene Quelle trifft alle weiteren auch
            Err(e @ (MetaError::InvalidKey | MetaError::Unreachable | MetaError::RateLimited)) => {
                return Err(e.code());
            }
            Err(_) => update(state, ENRICH, |s| s.skipped += 1),
        }
        update(state, ENRICH, |s| s.done += 1);
        tokio::time::sleep(PAUSE).await;
    }
    Ok(())
}

async fn write_files(state: &AppState) -> TaskResult {
    let titles: Vec<i64> =
        sqlx::query_scalar("SELECT t.id FROM titles t WHERE t.missing_since IS NULL ORDER BY t.id")
            .fetch_all(&state.db)
            .await
            .map_err(|_| DB)?;
    update(state, FILES, |s| s.total = titles.len() as i64);
    for id in titles {
        let written = sidecar::write(state, id).await.unwrap_or(false);
        update(state, FILES, |s| {
            s.done += 1;
            s.skipped += i64::from(!written);
        });
    }
    Ok(())
}

#[derive(serde::Deserialize, Serialize)]
pub struct SegmentSchedule {
    /// Stunde (Ortszeit) der nächtlichen Suche nach Intro und Abspann; `null` aus
    hour: Option<i64>,
}

pub async fn get_segment_schedule(
    State(state): State<AppState>,
    _: Admin,
) -> ApiResult<Json<SegmentSchedule>> {
    Ok(Json(SegmentSchedule {
        hour: crate::segments::schedule(&state).await,
    }))
}

pub async fn put_segment_schedule(
    State(state): State<AppState>,
    _: Admin,
    Json(new): Json<SegmentSchedule>,
) -> ApiResult<Json<SegmentSchedule>> {
    if new.hour.is_some_and(|h| !(0..24).contains(&h)) {
        return Err(ApiError::bad_request("invalid_setting"));
    }
    sqlx::query(
        "INSERT INTO settings (key, value) VALUES (?, ?)
         ON CONFLICT(key) DO UPDATE SET value = excluded.value",
    )
    .bind(crate::segments::SCHEDULE_KEY)
    .bind(new.hour.map_or_else(|| "off".to_owned(), |h| h.to_string()))
    .execute(&state.db)
    .await?;
    Ok(Json(new))
}
