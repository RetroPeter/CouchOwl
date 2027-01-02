//! Aufgaben, die der Verwalter anstößt und die im Hintergrund laufen.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::state::AppState;
use crate::{library, now, sidecar};
use axum::Json;
use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use serde::Serialize;
use serde_json::Value;

/// Alle Bibliotheken einlesen
const SCAN: &str = "scan";
/// Die eigene Metadaten-Datei für alle Titel schreiben
const FILES: &str = "files";
/// Intro und Abspann suchen (`segments.rs`)
pub const SEGMENTS: &str = "segments";
/// Plakate in den Kachelgrößen vorab verkleinern (`thumbs.rs`)
pub const THUMBS: &str = "thumbs";
/// Automatischer Abgleich (`meta::auto`); startet nach jedem Einlesen
pub const AUTO: &str = "auto_match";
/// Bilder in die Medienordner schreiben (`media_images`); startet beim Einschalten
pub const MEDIA_IMAGES: &str = "media_images";
/// Bewertungen aller Titel neu holen (`meta::ratings`); läuft nachts weiter, bis alle durch sind
pub const RATINGS: &str = "ratings";
/// Jahre aller abgeglichenen Titel bei der Quelle nachsehen (`meta::years`); startet nach dem
/// Serverstart, solange welche fehlen
pub const YEARS: &str = "years";
/// Helfer: alle abgeglichenen Titel einmal voll neu abgleichen, auch gesperrte Felder
/// (`meta::refresh`); nur von Hand, für die Korrektur nach 0.2.3
pub const REFRESH: &str = "refresh";
/// Ordner und Dateien umbenennen oder einen Lauf zurücknehmen (`rename`); startet nur über
/// die eigene Seite, nach Vorschau und Bestätigung
pub const RENAME: &str = "rename";
/// Gewählte Dateiarten löschen (`cleanup`); startet nur über die Seite „Bibliothek aufräumen“
pub const CLEANUP: &str = "cleanup";
/// Laufen nur über ihre eigene Seite, nie über „Starten“
const OWN_PAGE: [&str; 2] = [RENAME, CLEANUP];
/// Ändern Dateien und Datenbank in einem Zug; ein Abbruch mittendrin ließe beides uneins
const NO_CANCEL: [&str; 2] = [RENAME, MEDIA_IMAGES];
/// Fehlercode einer Aufgabe, die von Hand abgebrochen wurde
pub const CANCELLED: &str = "cancelled";
const ALL: [&str; 11] = [
    SCAN,
    AUTO,
    RATINGS,
    YEARS,
    FILES,
    SEGMENTS,
    THUMBS,
    MEDIA_IMAGES,
    RENAME,
    CLEANUP,
    REFRESH,
];

#[derive(Serialize, Clone, Default, Debug)]
pub struct TaskStatus {
    pub running: bool,
    pub started: Option<i64>,
    pub finished: Option<i64>,
    pub done: i64,
    pub total: i64,
    /// Was nicht ging, z. B. Titel ohne Treffer oder nicht beschreibbare Ordner
    pub skipped: i64,
    /// Beim Umbenennen: der Titel, der gerade dran ist
    #[serde(skip_serializing_if = "Option::is_none")]
    pub current: Option<String>,
    /// Läuft, wartet aber bis dahin auf eine Quelle (Unix-Zeit); `waiting_for` nennt sie
    #[serde(skip_serializing_if = "Option::is_none")]
    pub waiting: Option<i64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub waiting_for: Option<&'static str>,
    /// Abbrechen ist angefordert; die Aufgabe hört nach dem aktuellen Schritt auf
    pub stopping: bool,
    /// Lässt sich abbrechen (für die App: zeigt dann den Knopf)
    pub cancellable: bool,
    /// Fehlercode des letzten Laufs; nach einem Neustart aus dem Protokoll
    pub error: Option<String>,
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
        .find(|id| **id == name && !OWN_PAGE.contains(id))
        .ok_or(ApiError::not_found("not_found"))?;
    // Von Hand gestartet, prüft der Abgleich auch die Titel der Prüfliste neu (z. B. nach
    // einem neuen Schlüssel oder anderen Einstellungen)
    if id == AUTO && !running(&state, AUTO) {
        sqlx::query("DELETE FROM auto_review")
            .execute(&state.db)
            .await?;
        sqlx::query("UPDATE albums SET auto_tried = NULL")
            .execute(&state.db)
            .await?;
        sqlx::query("DELETE FROM album_review")
            .execute(&state.db)
            .await?;
    }
    // Von Hand gestartet, sieht die Aufgabe alle Jahre neu nach
    if id == YEARS && !running(&state, YEARS) {
        crate::meta::years::reset(&state.db).await?;
    }
    if start(&state, id) {
        Ok(StatusCode::ACCEPTED)
    } else {
        Err(ApiError::new(StatusCode::CONFLICT, "task_running"))
    }
}

pub(crate) fn running(state: &AppState, id: &'static str) -> bool {
    state
        .tasks
        .lock()
        .is_ok_and(|t| t.get(id).is_some_and(|s| s.running))
}

/// Soll die Aufgabe aufhören? Die Schleifen fragen das zwischen zwei Schritten.
pub fn stopping(state: &AppState, id: &str) -> bool {
    state
        .tasks
        .lock()
        .is_ok_and(|t| t.get(id).is_some_and(|s| s.stopping))
}

/// Bricht eine laufende Aufgabe ab: Sie hört nach dem Titel, Album oder der Staffel auf,
/// an der sie gerade ist. Erledigtes bleibt, beim nächsten Start geht es dort weiter.
pub async fn cancel(
    State(state): State<AppState>,
    _: Admin,
    Path(name): Path<String>,
) -> ApiResult<StatusCode> {
    let Some(id) = ALL.into_iter().find(|id| *id == name) else {
        return Err(ApiError::not_found("not_found"));
    };
    if NO_CANCEL.contains(&id) {
        return Err(ApiError::new(StatusCode::CONFLICT, "not_cancellable"));
    }
    let mut tasks = state.tasks.lock().map_err(|_| ApiError::INTERNAL)?;
    match tasks.get_mut(id) {
        Some(s) if s.running => {
            s.stopping = true;
            Ok(StatusCode::ACCEPTED)
        }
        _ => Err(ApiError::new(StatusCode::CONFLICT, "not_running")),
    }
}

/// Holt nach dem Serverstart den letzten Stand jeder Aufgabe aus dem Protokoll, damit die
/// Liste nicht „Noch nicht gelaufen“ zeigt. Vor dem Start der ersten Aufgabe aufrufen.
pub async fn restore(state: &AppState) {
    let entries = crate::tasklog::last_ends(&state.db)
        .await
        .unwrap_or_default();
    let Ok(mut tasks) = state.tasks.lock() else {
        return;
    };
    for e in entries {
        let number = |key: &str| e.detail.get(key).and_then(Value::as_i64).unwrap_or(0);
        let Some(id) = ALL
            .into_iter()
            .find(|id| e.detail.get("task").and_then(Value::as_str) == Some(*id))
        else {
            continue;
        };
        let status = tasks.entry(id).or_default();
        if status.running {
            continue;
        }
        *status = TaskStatus {
            finished: Some(e.created_at),
            done: number("done"),
            total: number("total"),
            skipped: number("skipped"),
            error: match e.action.as_str() {
                "task_paused" => Some(crate::meta::ratings::LIMIT.to_owned()),
                "task_cancelled" => Some(CANCELLED.to_owned()),
                _ => e
                    .detail
                    .get("error")
                    .and_then(Value::as_str)
                    .map(str::to_owned),
            },
            ..Default::default()
        };
    }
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
            cancellable: !NO_CANCEL.contains(&id),
            ..Default::default()
        };
    }
    let state = state.clone();
    tokio::spawn(async move {
        crate::tasklog::add(&state.db, "task_started", serde_json::json!({ "task": id })).await;
        let error = match id {
            SCAN => scan_all(&state).await,
            AUTO => {
                let films = crate::meta::auto::run(&state, |done, total, skipped| {
                    update(&state, AUTO, |s| {
                        s.done = done;
                        s.total = total;
                        s.skipped = skipped;
                    })
                })
                .await;
                // Danach die Alben; ihr Fortschritt zählt zu dem der Titel dazu
                let before = state
                    .tasks
                    .lock()
                    .ok()
                    .and_then(|t| t.get(AUTO).map(|s| (s.done, s.total, s.skipped)))
                    .unwrap_or_default();
                let albums = crate::meta::album_auto::run(
                    &state,
                    |done, total, skipped| {
                        update(&state, AUTO, |s| {
                            s.done = before.0 + done;
                            s.total = before.1 + total;
                            s.skipped = before.2 + skipped;
                        })
                    },
                    |until| {
                        update(&state, AUTO, |s| {
                            s.waiting = until;
                            s.waiting_for = until.map(|_| "musicbrainz");
                        })
                    },
                )
                .await;
                films.and(albums)
            }
            RENAME => {
                crate::rename::job(&state, |done, total, skipped, current| {
                    update(&state, RENAME, |s| {
                        s.done = done;
                        s.total = total;
                        s.skipped = skipped;
                        s.current = current.map(str::to_owned);
                    })
                })
                .await
            }
            RATINGS => {
                crate::meta::ratings::run(&state, |done, total| {
                    update(&state, RATINGS, |s| {
                        s.done = done;
                        s.total = total;
                    })
                })
                .await
            }
            YEARS => {
                crate::meta::years::run(&state, |done, total, skipped| {
                    update(&state, YEARS, |s| {
                        s.done = done;
                        s.total = total;
                        s.skipped = skipped;
                    })
                })
                .await
            }
            REFRESH => {
                crate::meta::refresh::run(&state, |done, total, skipped| {
                    update(&state, REFRESH, |s| {
                        s.done = done;
                        s.total = total;
                        s.skipped = skipped;
                    })
                })
                .await
            }
            SEGMENTS => {
                crate::segments::run(&state, |done, total, current| {
                    update(&state, SEGMENTS, |s| {
                        s.done = done;
                        s.total = total;
                        s.current = current;
                    })
                })
                .await
            }
            MEDIA_IMAGES => {
                crate::media_images::run_all(&state, |done, total, failed| {
                    update(&state, MEDIA_IMAGES, |s| {
                        s.done = done;
                        s.total = total;
                        s.skipped = failed;
                    })
                })
                .await
            }
            CLEANUP => {
                crate::cleanup::run(&state, |done, total, failed| {
                    update(&state, CLEANUP, |s| {
                        s.done = done;
                        s.total = total;
                        s.skipped = failed;
                    })
                })
                .await
            }
            THUMBS => crate::routes::titles::prepare_thumbs(&state, |done, total| {
                update(&state, THUMBS, |s| {
                    s.done = done;
                    s.total = total;
                })
            })
            .await
            .map_err(|e| if e.code == CANCELLED { CANCELLED } else { DB }),
            _ => write_files(&state).await,
        }
        .err();
        // Was die Aufgabe belegt hatte, geht ans System zurück
        crate::memory::trim();
        let mut done = TaskStatus::default();
        update(&state, id, |s| {
            s.running = false;
            s.finished = Some(now());
            s.error = error.map(str::to_owned);
            done = s.clone();
        });
        let (action, detail) = match error {
            Some(CANCELLED) => (
                "task_cancelled",
                serde_json::json!({ "task": id, "done": done.done, "total": done.total }),
            ),
            // Am Tageslimit hält die Runde nur an und macht nachts weiter
            Some(crate::meta::ratings::LIMIT) => (
                "task_paused",
                serde_json::json!({ "task": id, "done": done.done, "total": done.total }),
            ),
            Some(code) => (
                "task_failed",
                serde_json::json!({
                    "task": id, "error": code, "done": done.done, "total": done.total,
                }),
            ),
            None => (
                "task_done",
                serde_json::json!({
                    "task": id, "done": done.done, "total": done.total, "skipped": done.skipped,
                }),
            ),
        };
        crate::tasklog::add(&state.db, action, detail).await;
    });
    true
}

/// Das Protokoll, neueste zuerst; `before` blättert weiter
pub async fn log(
    State(state): State<AppState>,
    _: Admin,
    Query(q): Query<LogQuery>,
) -> ApiResult<Json<Vec<crate::tasklog::Entry>>> {
    let limit = q.limit.unwrap_or(100).clamp(1, 500);
    Ok(Json(
        crate::tasklog::page(&state.db, q.before, limit).await?,
    ))
}

#[derive(serde::Deserialize)]
pub struct LogQuery {
    before: Option<i64>,
    limit: Option<i64>,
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
        if stopping(state, SCAN) {
            return Err(CANCELLED);
        }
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

async fn write_files(state: &AppState) -> TaskResult {
    let titles: Vec<i64> =
        sqlx::query_scalar("SELECT t.id FROM titles t WHERE t.missing_since IS NULL ORDER BY t.id")
            .fetch_all(&state.db)
            .await
            .map_err(|_| DB)?;
    update(state, FILES, |s| s.total = titles.len() as i64);
    for id in titles {
        if stopping(state, FILES) {
            return Err(CANCELLED);
        }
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
    let value = new.hour.map_or_else(|| "off".to_owned(), |h| h.to_string());
    super::system::set_setting(&state.db, crate::segments::SCHEDULE_KEY, &value).await?;
    Ok(Json(new))
}
