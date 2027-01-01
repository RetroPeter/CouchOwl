//! „Ordner und Dateien umbenennen“: Vorschau, Start, Protokoll und Zurücknehmen. Nur der
//! Verwalter. Ausgeführt wird als Aufgabe `rename` (`tasks.rs`), damit der Lauf unter
//! „Laufende Aufgaben“ steht.

use super::system;
use super::tasks::{self, RENAME};
use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::rename::{self, Job, PlanView, Row, RunView, ScanStatus, UndoReport};
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, State};
use axum::http::{StatusCode, header};
use axum::response::IntoResponse;
use serde::{Deserialize, Serialize};

#[derive(Serialize)]
pub struct Overview {
    scan: ScanStatus,
    plan: Option<PlanView>,
    /// Ergebnis des letzten Zurücknehmens
    report: Option<UndoReport>,
}

pub async fn overview(State(state): State<AppState>, _: Admin) -> ApiResult<Json<Overview>> {
    let shared = state.rename.lock().map_err(|_| ApiError::INTERNAL)?;
    Ok(Json(Overview {
        scan: shared.scan.clone(),
        plan: shared.plan.as_ref().map(|plan| plan.view()),
        report: shared.report.clone(),
    }))
}

/// Einstellungen des Umbenennens
#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Options {
    /// Sammelordner auflösen: Filme kommen direkt in die Bibliothek
    flat: bool,
}

pub async fn options(State(state): State<AppState>, _: Admin) -> ApiResult<Json<Options>> {
    let flat = system::setting(&state.db, rename::FLAT_KEY).await?;
    Ok(Json(Options {
        flat: flat.is_none_or(|v| v != "0"),
    }))
}

/// Speichert die Einstellungen. Die Vorschau galt für die alten und ist danach weg.
pub async fn set_options(
    State(state): State<AppState>,
    _: Admin,
    Json(new): Json<Options>,
) -> ApiResult<Json<Options>> {
    {
        let shared = state.rename.lock().map_err(|_| ApiError::INTERNAL)?;
        if shared.scan.running || tasks::running(&state, RENAME) {
            return Err(busy());
        }
    }
    let value = if new.flat { "1" } else { "0" };
    system::set_setting(&state.db, rename::FLAT_KEY, value).await?;
    if let Ok(mut shared) = state.rename.lock() {
        shared.plan = None;
    }
    Ok(Json(new))
}

fn busy() -> ApiError {
    ApiError::new(StatusCode::CONFLICT, "task_running")
}

/// „Neu suchen“: sieht alle abgeglichenen Titel an. Läuft im Hintergrund; der Stand steht
/// in der Übersicht.
pub async fn scan(State(state): State<AppState>, _: Admin) -> ApiResult<StatusCode> {
    if tasks::running(&state, RENAME) {
        return Err(busy());
    }
    {
        let mut shared = state.rename.lock().map_err(|_| ApiError::INTERNAL)?;
        if shared.scan.running {
            return Err(busy());
        }
        shared.plan = None;
        shared.scan = ScanStatus {
            running: true,
            ..Default::default()
        };
    }
    tokio::spawn(async move {
        let found = rename::plan(&state, |done, total| {
            if let Ok(mut shared) = state.rename.lock() {
                shared.scan.done = done;
                shared.scan.total = total;
            }
        })
        .await;
        crate::memory::trim();
        if let Ok(mut shared) = state.rename.lock() {
            shared.scan.running = false;
            match found {
                Ok(plan) => shared.plan = Some(plan.into()),
                Err(e) => {
                    tracing::error!("Umbenennen: Vorschau abgebrochen ({e})");
                    shared.scan.error = Some("internal");
                }
            }
        }
    });
    Ok(StatusCode::ACCEPTED)
}

#[derive(Serialize)]
pub struct TitleRows {
    rows: Vec<Row>,
    /// Dateien mit festem Namen, die bleiben
    stay: Vec<String>,
}

/// Alle Zeilen eines Titels aus der Vorschau
pub async fn title(
    State(state): State<AppState>,
    _: Admin,
    Path(id): Path<i64>,
) -> ApiResult<Json<TitleRows>> {
    let shared = state.rename.lock().map_err(|_| ApiError::INTERNAL)?;
    let (rows, stay) = shared
        .plan
        .as_ref()
        .and_then(|plan| plan.rows(id))
        .ok_or(ApiError::not_found("not_found"))?;
    Ok(Json(TitleRows { rows, stay }))
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RunRequest {
    /// Die Vorschau, die der Verwalter gesehen hat
    plan: String,
    /// Titel, bei denen er den Haken entfernt hat
    #[serde(default)]
    except: Vec<i64>,
}

/// Startet das Umbenennen nach der zweiten Bestätigung. Gilt nur für die Vorschau, die der
/// Verwalter gesehen hat: Eine neuere macht die alte ungültig.
pub async fn start(
    State(state): State<AppState>,
    Admin(user): Admin,
    Json(req): Json<RunRequest>,
) -> ApiResult<StatusCode> {
    let user: String = sqlx::query_scalar("SELECT display_name FROM users WHERE id = ?")
        .bind(user.id)
        .fetch_one(&state.db)
        .await?;
    {
        let mut shared = state.rename.lock().map_err(|_| ApiError::INTERNAL)?;
        let plan = shared
            .plan
            .clone()
            .filter(|plan| plan.id == req.plan && !shared.scan.running)
            .ok_or(ApiError::new(StatusCode::CONFLICT, "plan_outdated"))?;
        if tasks::running(&state, RENAME) {
            return Err(busy());
        }
        shared.job = Some(Job::Run {
            plan,
            except: req.except.into_iter().collect(),
            user,
        });
    }
    launch(&state)
}

fn launch(state: &AppState) -> ApiResult<StatusCode> {
    if tasks::start(state, RENAME) {
        Ok(StatusCode::ACCEPTED)
    } else {
        Err(busy())
    }
}

pub async fn runs(State(state): State<AppState>, _: Admin) -> ApiResult<Json<Vec<RunView>>> {
    Ok(Json(rename::runs(&state).await?))
}

/// Nimmt einen Lauf zurück, auch einen abgebrochenen: alles, was bis dahin umbenannt war.
pub async fn undo(
    State(state): State<AppState>,
    _: Admin,
    Path(run): Path<i64>,
) -> ApiResult<StatusCode> {
    let open: i64 =
        sqlx::query_scalar("SELECT COUNT(*) FROM rename_steps WHERE run_id = ? AND done = 1")
            .bind(run)
            .fetch_one(&state.db)
            .await?;
    if open == 0 {
        return Err(ApiError::not_found("not_found"));
    }
    {
        let mut shared = state.rename.lock().map_err(|_| ApiError::INTERNAL)?;
        if tasks::running(&state, RENAME) || shared.scan.running {
            return Err(busy());
        }
        shared.job = Some(Job::Undo { run });
    }
    launch(&state)
}

/// Das ganze Protokoll eines Laufs als Textdatei
pub async fn log(
    State(state): State<AppState>,
    _: Admin,
    Path(run): Path<i64>,
) -> ApiResult<impl IntoResponse> {
    let text = rename::log(&state, run)
        .await?
        .ok_or(ApiError::not_found("not_found"))?;
    Ok((
        [
            (header::CONTENT_TYPE, "text/plain; charset=utf-8".to_owned()),
            (
                header::CONTENT_DISPOSITION,
                format!("attachment; filename=\"couchowl-umbenennen-{run}.txt\""),
            ),
        ],
        text,
    ))
}
