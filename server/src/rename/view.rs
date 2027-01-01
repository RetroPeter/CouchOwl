//! Was die App vom Umbenennen sieht: Vorschau, Zeilen eines Titels und das Protokoll.

use super::names::{base, join, parent};
use super::{Item, Plan, RUNS_KEPT, Skip, StepKind, StepRow, moved, reversed};
use crate::state::AppState;
use serde::Serialize;

/// Zeilen eines Laufs, die das Protokoll zeigt; alle stehen in der Textdatei
const ROWS_SHOWN: i64 = 50;

#[derive(Serialize, Debug, PartialEq)]
pub struct Row {
    pub old: String,
    pub new: String,
}

#[derive(Serialize)]
pub struct ItemView {
    id: i64,
    kind: String,
    library: String,
    /// Sammelordner, in dem der Titel liegt; leer, wenn er direkt in der Bibliothek liegt
    parent: String,
    old: String,
    new: String,
    files: i64,
    /// Ein Beispiel für das, was sich im Ordner ändert
    sample: Option<Row>,
}

#[derive(Serialize)]
pub struct PlanView {
    id: String,
    titles: usize,
    files: i64,
    unmatched: i64,
    items: Vec<ItemView>,
    skipped: Vec<Skip>,
}

/// Pfad eines Schritts, wie er vor dem ersten und nach dem letzten Schritt des Titels heißt
fn row_of(item: &Item, at: usize) -> Row {
    let step = &item.steps[at];
    let within = |path: &str, folder: &str| {
        path.strip_prefix(folder)
            .and_then(|rest| rest.strip_prefix('/'))
            .map_or_else(|| base(path).to_owned(), str::to_owned)
    };
    Row {
        old: within(
            &moved(&step.old, &reversed(&item.steps[..at])),
            &item.folder,
        ),
        new: within(&moved(&step.new, &item.steps[at + 1..]), &item.new_folder),
    }
}

impl Plan {
    pub fn view(&self) -> PlanView {
        PlanView {
            id: self.id.clone(),
            titles: self.items.len(),
            files: self.items.iter().map(Item::files).sum(),
            unmatched: self.unmatched,
            items: self
                .items
                .iter()
                .map(|item| ItemView {
                    id: item.title_id,
                    kind: item.kind.clone(),
                    library: item.library.clone(),
                    parent: parent(&item.folder).to_owned(),
                    old: base(&item.folder).to_owned(),
                    new: base(&item.new_folder).to_owned(),
                    files: item.files(),
                    sample: item
                        .steps
                        .iter()
                        .position(|s| s.kind == StepKind::File)
                        .map(|at| row_of(item, at)),
                })
                .collect(),
            skipped: self.skipped.clone(),
        }
    }

    /// Alle Zeilen eines Titels: zuerst der Ordner, dann jede Datei, alt → neu
    pub fn rows(&self, title: i64) -> Option<(Vec<Row>, Vec<String>)> {
        let item = self.items.iter().find(|item| item.title_id == title)?;
        let mut rows = Vec::new();
        if item.folder != item.new_folder {
            rows.push(Row {
                old: join(&item.library, &item.folder),
                new: join(&item.library, &item.new_folder),
            });
        }
        rows.extend(
            item.steps
                .iter()
                .enumerate()
                .filter(|(_, step)| step.kind == StepKind::File)
                .map(|(at, _)| row_of(item, at)),
        );
        Some((rows, item.stay.clone()))
    }
}

#[derive(Serialize, sqlx::FromRow)]
pub struct RunView {
    id: i64,
    started_at: i64,
    finished_at: Option<i64>,
    user: String,
    titles: i64,
    files: i64,
    skipped: i64,
    undone_at: Option<i64>,
    /// Titel, die sich noch zurücknehmen lassen
    open: i64,
    /// Einträge im Protokoll insgesamt
    entries: i64,
    #[sqlx(skip)]
    rows: Vec<Row>,
}

/// Die letzten Läufe, der neueste zuerst, mit den ersten Zeilen ihres Protokolls
pub async fn runs(state: &AppState) -> sqlx::Result<Vec<RunView>> {
    let mut runs: Vec<RunView> = sqlx::query_as(
        "SELECT r.id, r.started_at, r.finished_at, r.user_name AS user, r.titles, r.files,
                r.skipped, r.undone_at,
                (SELECT COUNT(*) FROM rename_steps s
                 WHERE s.run_id = r.id AND s.done = 1 AND s.kind = 'folder') AS open,
                (SELECT COUNT(*) FROM rename_steps s
                 WHERE s.run_id = r.id AND s.done = 1 AND s.kind != 'folder') AS entries
         FROM rename_runs r ORDER BY r.id DESC LIMIT ?",
    )
    .bind(RUNS_KEPT)
    .fetch_all(&state.db)
    .await?;
    for run in &mut runs {
        let rows: Vec<(String, String, String)> = sqlx::query_as(
            "SELECT l.path, s.old, s.new FROM rename_steps s
             JOIN libraries l ON l.id = s.library_id
             WHERE s.run_id = ? AND s.done = 1 AND s.kind = 'folder' ORDER BY s.id LIMIT ?",
        )
        .bind(run.id)
        .bind(ROWS_SHOWN)
        .fetch_all(&state.db)
        .await?;
        run.rows = rows
            .into_iter()
            .map(|(library, old, new)| Row {
                old: join(&library, &old),
                new: join(&library, &new),
            })
            .collect();
    }
    Ok(runs)
}

/// Das ganze Protokoll eines Laufs als Text, ein Schritt je Zeile
pub async fn log(state: &AppState, run: i64) -> sqlx::Result<Option<String>> {
    let Some((started, user)): Option<(i64, String)> =
        sqlx::query_as("SELECT started_at, user_name FROM rename_runs WHERE id = ?")
            .bind(run)
            .fetch_optional(&state.db)
            .await?
    else {
        return Ok(None);
    };
    let rows: Vec<StepRow> = sqlx::query_as(
        "SELECT s.title_id, l.path AS library, s.kind, s.old, s.new FROM rename_steps s
         JOIN libraries l ON l.id = s.library_id
         WHERE s.run_id = ? AND s.done = 1 AND s.kind != 'folder' ORDER BY s.id",
    )
    .bind(run)
    .fetch_all(&state.db)
    .await?;
    let when: String = sqlx::query_scalar("SELECT datetime(?, 'unixepoch', 'localtime')")
        .bind(started)
        .fetch_one(&state.db)
        .await?;
    let mut text = format!("CouchOwl · Ordner und Dateien umbenennen · {when} · {user}\r\n\r\n");
    for row in rows {
        let line = if row.kind == "mkdir" {
            format!("+ {}", join(&row.library, &row.new))
        } else {
            format!(
                "{} → {}",
                join(&row.library, &row.old),
                join(&row.library, &row.new)
            )
        };
        text.push_str(&line);
        text.push_str("\r\n");
    }
    Ok(Some(text))
}
