//! Ausführen und Zurücknehmen: Schritt für Schritt auf der Platte, je Titel ganz oder gar
//! nicht, und danach die Pfade in der Datenbank.

use super::names::{base, join, same};
use super::{
    Item, Job, Plan, RUNS_KEPT, Step, StepKind, StepRow, UndoReport, moved, playing, reversed,
};
use crate::scan::stem;
use crate::state::AppState;
use crate::{library, now};
use sqlx::SqliteConnection;
use std::collections::HashSet;
use std::path::Path;

/// Meldet den Stand: erledigt, gesamt, nicht gegangen und der Titel, der gerade dran ist
type Tick<'a> = &'a (dyn Fn(i64, i64, i64, Option<&str>) + Sync);

fn exists(path: &Path) -> bool {
    path.symlink_metadata().is_ok()
}

/// Führt einen Schritt aus. Überschrieben wird nie: Ein belegtes Ziel ist ein Fehler. Ein
/// Ordner wird nur entfernt, wenn er leer ist.
fn perform(root: &Path, step: &Step) -> std::io::Result<()> {
    let to = root.join(&step.new);
    match step.kind {
        StepKind::Mkdir => return std::fs::create_dir(to),
        StepKind::Rmdir => return std::fs::remove_dir(root.join(&step.old)),
        StepKind::Dir | StepKind::File => {}
    }
    let from = root.join(&step.old);
    if !exists(&from) {
        return Err(std::io::ErrorKind::NotFound.into());
    }
    if same(&step.old, &step.new) {
        // Nur Groß- und Kleinschreibung: über einen Zwischennamen, für Netzlaufwerke
        let between = root.join(format!("{}.umbenennen", step.new));
        if exists(&between) {
            return Err(std::io::ErrorKind::AlreadyExists.into());
        }
        std::fs::rename(&from, &between)?;
        return std::fs::rename(&between, to);
    }
    if exists(&to) {
        return Err(std::io::ErrorKind::AlreadyExists.into());
    }
    std::fs::rename(from, to)
}

/// Nimmt einen ausgeführten Schritt zurück; ein angelegter Ordner geht nur leer wieder weg,
/// ein entfernter entsteht wieder
fn revert(root: &Path, step: &Step) -> std::io::Result<()> {
    match step.kind {
        StepKind::Mkdir => return std::fs::remove_dir(root.join(&step.new)),
        StepKind::Rmdir => {
            let dir = root.join(&step.old);
            return if dir.is_dir() {
                Ok(())
            } else {
                std::fs::create_dir(dir)
            };
        }
        StepKind::Dir | StepKind::File => {}
    }
    perform(
        root,
        &Step {
            kind: step.kind,
            old: step.new.clone(),
            new: step.old.clone(),
        },
    )
}

/// Alle Schritte eines Titels, ganz oder gar nicht: Scheitert einer, gehen die davor zurück.
fn perform_all(root: &Path, steps: &[Step], forward: bool) -> bool {
    let act = |step: &Step| {
        if forward {
            perform(root, step)
        } else {
            revert(root, step)
        }
    };
    let back = |step: &Step| {
        if forward {
            revert(root, step)
        } else {
            perform(root, step)
        }
    };
    let order: Vec<&Step> = if forward {
        steps.iter().collect()
    } else {
        steps.iter().rev().collect()
    };
    for (at, step) in order.iter().enumerate() {
        if let Err(e) = act(step) {
            tracing::warn!(
                "Umbenennen: „{}“ → „{}“ ging nicht ({e})",
                step.old,
                step.new
            );
            for done in order[..at].iter().rev() {
                let _ = back(done);
            }
            return false;
        }
    }
    true
}

/// Zieht die Pfade eines Titels in der Datenbank nach. `folder`: der neue Wert von
/// `titles.folder`.
async fn remap(
    tx: &mut SqliteConnection,
    title: i64,
    folder: &str,
    map: &(dyn Fn(&str) -> String + Sync),
) -> sqlx::Result<()> {
    let (poster, backdrop, logo): (Option<String>, Option<String>, Option<String>) =
        sqlx::query_as("SELECT poster, backdrop, logo FROM titles WHERE id = ?")
            .bind(title)
            .fetch_one(&mut *tx)
            .await?;
    sqlx::query("UPDATE titles SET folder = ?, poster = ?, backdrop = ?, logo = ? WHERE id = ?")
        .bind(folder)
        .bind(poster.as_deref().map(map))
        .bind(backdrop.as_deref().map(map))
        .bind(logo.as_deref().map(map))
        .bind(title)
        .execute(&mut *tx)
        .await?;
    for (select, update, extras) in [
        (
            "SELECT id, path FROM files WHERE title_id = ?",
            "UPDATE files SET path = ? WHERE id = ?",
            false,
        ),
        (
            "SELECT id, path FROM extras WHERE title_id = ?",
            "UPDATE extras SET path = ? WHERE id = ?",
            true,
        ),
        (
            "SELECT id, thumb FROM episodes WHERE title_id = ?",
            "UPDATE episodes SET thumb = ? WHERE id = ?",
            false,
        ),
    ] {
        let rows: Vec<(i64, Option<String>)> = sqlx::query_as(select)
            .bind(title)
            .fetch_all(&mut *tx)
            .await?;
        let changed: Vec<(i64, String, String)> = rows
            .into_iter()
            .filter_map(|(id, old)| {
                let old = old?;
                let new = map(&old);
                (new != old).then_some((id, old, new))
            })
            .collect();
        // Erst auf einen Zwischenwert: Pfade sind je Bibliothek eindeutig, und ein neuer
        // Pfad kann der alte einer anderen Zeile sein
        for (id, _, _) in &changed {
            sqlx::query(update)
                .bind(format!("\u{1}umbenennen/{id}"))
                .bind(id)
                .execute(&mut *tx)
                .await?;
        }
        for (id, old, new) in &changed {
            sqlx::query(update)
                .bind(new)
                .bind(id)
                .execute(&mut *tx)
                .await?;
            // Zusatzmaterial heißt wie seine Datei
            if extras {
                sqlx::query("UPDATE extras SET name = ? WHERE id = ? AND name = ?")
                    .bind(stem(base(new)))
                    .bind(id)
                    .bind(stem(base(old)))
                    .execute(&mut *tx)
                    .await?;
            }
        }
    }
    let art: Vec<(i64, Option<String>)> =
        sqlx::query_as("SELECT season, local FROM season_art WHERE title_id = ?")
            .bind(title)
            .fetch_all(&mut *tx)
            .await?;
    for (season, local) in art {
        if let Some(old) = local {
            sqlx::query("UPDATE season_art SET local = ? WHERE title_id = ? AND season = ?")
                .bind(map(&old))
                .bind(title)
                .bind(season)
                .execute(&mut *tx)
                .await?;
        }
    }
    Ok(())
}

/// Räumt nach einem Absturz auf: Schritte, die eingetragen, aber nie bestätigt wurden, gehen
/// auf der Platte zurück. Die Datenbank kannte sie noch nicht.
pub async fn recover(state: &AppState) -> sqlx::Result<()> {
    let open: Vec<(String, String, String, String)> = sqlx::query_as(
        "SELECT l.path, s.kind, s.old, s.new FROM rename_steps s
         JOIN libraries l ON l.id = s.library_id
         WHERE s.done = 0 AND s.kind != 'folder' ORDER BY s.id DESC",
    )
    .fetch_all(&state.db)
    .await?;
    if !open.is_empty() {
        tracing::warn!(
            "Umbenennen: {} offene Schritte nach einem Abbruch zurückgenommen",
            open.len()
        );
        let media = state.cfg.media_dir.clone();
        let _ = tokio::task::spawn_blocking(move || {
            for (library, kind, old, new) in open {
                let (Some(root), Some(kind)) =
                    (library::resolve(&media, &library), StepKind::of(&kind))
                else {
                    continue;
                };
                // Nur was wirklich geschah: Das Neue ist da, das Alte nicht
                if kind == StepKind::Mkdir
                    || (exists(&root.join(&new)) && !exists(&root.join(&old)))
                {
                    let _ = revert(&root, &Step { kind, old, new });
                }
            }
        })
        .await;
    }
    sqlx::query("DELETE FROM rename_steps WHERE done = 0")
        .execute(&state.db)
        .await?;
    Ok(())
}

/// Macht aus einer Fassung und dem Titel, zu dem sie kam, einen: Ihre Dateien gehören jetzt
/// ihm, Merkliste und Favoriten gehen mit, sie selbst ist ausgeblendet (verschwunden). Der
/// Gesehen-Stand hängt an der Datei und bleibt. Zurücknehmen macht sie wieder zu zweien.
async fn merge(tx: &mut SqliteConnection, run: i64, title: i64, into: i64) -> sqlx::Result<()> {
    sqlx::query("UPDATE files SET title_id = ? WHERE title_id = ?")
        .bind(into)
        .bind(title)
        .execute(&mut *tx)
        .await?;
    for copy in [
        "INSERT OR IGNORE INTO watchlist (user_id, title_id, added_at)
         SELECT user_id, ?, added_at FROM watchlist WHERE title_id = ?",
        "INSERT OR IGNORE INTO favorites (user_id, title_id, added_at)
         SELECT user_id, ?, added_at FROM favorites WHERE title_id = ?",
    ] {
        sqlx::query(copy)
            .bind(into)
            .bind(title)
            .execute(&mut *tx)
            .await?;
    }
    sqlx::query("UPDATE titles SET missing_since = ? WHERE id = ?")
        .bind(now())
        .bind(title)
        .execute(&mut *tx)
        .await?;
    sqlx::query("INSERT INTO rename_merges (run_id, title_id, into_id) VALUES (?, ?, ?)")
        .bind(run)
        .bind(title)
        .bind(into)
        .execute(&mut *tx)
        .await?;
    Ok(())
}

/// Entfernt Ordner, die nach dem Titel leer sind. Was nicht geht (es liegt doch noch etwas
/// darin), bleibt ohne Fehler stehen.
async fn tidy(state: &AppState, run: i64, item: &Item, root: &Path) -> sqlx::Result<()> {
    for dir in &item.tidy {
        let id = sqlx::query(
            "INSERT INTO rename_steps (run_id, library_id, title_id, kind, old, new)
             VALUES (?, ?, ?, 'rmdir', ?, '')",
        )
        .bind(run)
        .bind(item.library_id)
        .bind(item.title_id)
        .bind(dir)
        .execute(&state.db)
        .await?
        .last_insert_rowid();
        let path = root.join(dir);
        let gone = tokio::task::spawn_blocking(move || std::fs::remove_dir(path).is_ok())
            .await
            .unwrap_or(false);
        let confirm = if gone {
            "UPDATE rename_steps SET done = 1 WHERE id = ?"
        } else {
            "DELETE FROM rename_steps WHERE id = ?"
        };
        sqlx::query(confirm).bind(id).execute(&state.db).await?;
    }
    Ok(())
}

/// Benennt einen Titel um: `false`, wenn es nicht ging (dann ist alles wie vorher).
async fn rename_one(state: &AppState, run: i64, item: &Item) -> sqlx::Result<bool> {
    let busy = playing(state).await?;
    if busy.contains(&item.title_id) || item.into.is_some_and(|into| busy.contains(&into)) {
        return Ok(false);
    }
    let Some(root) = library::resolve(&state.cfg.media_dir, &item.library) else {
        return Ok(false);
    };
    // Erst eintragen, dann die Platte ändern: So lässt sich ein Absturz mittendrin aufräumen
    let mut tx = state.db.begin().await?;
    // Eine Fassung behält ihren Eintrag in `titles.folder`; der Ordner gehört dem anderen Titel
    let folder = Step {
        kind: StepKind::Dir,
        old: item.folder.clone(),
        new: if item.into.is_some() {
            item.folder.clone()
        } else {
            item.new_folder.clone()
        },
    };
    for (kind, step) in item
        .steps
        .iter()
        .map(|step| (step.kind.code(), step))
        .chain([("folder", &folder)])
    {
        sqlx::query(
            "INSERT INTO rename_steps (run_id, library_id, title_id, kind, old, new)
             VALUES (?, ?, ?, ?, ?, ?)",
        )
        .bind(run)
        .bind(item.library_id)
        .bind(item.title_id)
        .bind(kind)
        .bind(&step.old)
        .bind(&step.new)
        .execute(&mut *tx)
        .await?;
    }
    tx.commit().await?;
    let steps = item.steps.clone();
    let on = root.clone();
    let ok = tokio::task::spawn_blocking(move || perform_all(&on, &steps, true))
        .await
        .unwrap_or(false);
    if !ok {
        sqlx::query("DELETE FROM rename_steps WHERE run_id = ? AND title_id = ? AND done = 0")
            .bind(run)
            .bind(item.title_id)
            .execute(&state.db)
            .await?;
        return Ok(false);
    }
    let mut tx = state.db.begin_with("BEGIN IMMEDIATE").await?;
    remap(&mut tx, item.title_id, &folder.new, &|path| {
        moved(path, &item.steps)
    })
    .await?;
    if let Some(into) = item.into {
        merge(&mut tx, run, item.title_id, into).await?;
    }
    sqlx::query("UPDATE rename_steps SET done = 1 WHERE run_id = ? AND title_id = ?")
        .bind(run)
        .bind(item.title_id)
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;
    tidy(state, run, item, &root).await?;
    Ok(true)
}

async fn run(
    state: &AppState,
    plan: &Plan,
    except: &HashSet<i64>,
    user: &str,
    tick: Tick<'_>,
) -> sqlx::Result<()> {
    // Ohne den Titel, zu dem eine Fassung kommt, bleibt auch die Fassung
    let items: Vec<&Item> = plan
        .items
        .iter()
        .filter(|item| {
            !except.contains(&item.title_id) && item.into.is_none_or(|into| !except.contains(&into))
        })
        .collect();
    let run =
        sqlx::query("INSERT INTO rename_runs (started_at, user_name, skipped) VALUES (?, ?, ?)")
            .bind(now())
            .bind(user)
            .bind(plan.skipped.len() as i64)
            .execute(&state.db)
            .await?
            .last_insert_rowid();
    sqlx::query(
        "DELETE FROM rename_runs WHERE id NOT IN
         (SELECT id FROM rename_runs ORDER BY id DESC LIMIT ?)",
    )
    .bind(RUNS_KEPT)
    .execute(&state.db)
    .await?;
    let total = items.len() as i64;
    let mut failed = 0;
    for (done, item) in items.into_iter().enumerate() {
        tick(done as i64, total, failed, Some(base(&item.new_folder)));
        let renamed = match rename_one(state, run, item).await {
            Ok(renamed) => renamed,
            Err(e) => {
                tracing::warn!("Umbenennen: „{}“ ging nicht ({e})", item.folder);
                // Die Platte kann schon geändert sein; die Datenbank ist es nicht
                recover(state).await?;
                false
            }
        };
        if renamed {
            sqlx::query(
                "UPDATE rename_runs SET titles = titles + 1, files = files + ? WHERE id = ?",
            )
            .bind(item.files())
            .bind(run)
            .execute(&state.db)
            .await?;
        } else {
            failed += 1;
            sqlx::query("UPDATE rename_runs SET skipped = skipped + 1 WHERE id = ?")
                .bind(run)
                .execute(&state.db)
                .await?;
        }
    }
    sqlx::query("UPDATE rename_runs SET finished_at = ? WHERE id = ?")
        .bind(now())
        .bind(run)
        .execute(&state.db)
        .await?;
    tick(total, total, failed, None);
    Ok(())
}

/// Trennt eine Fassung wieder von dem Titel, zu dem sie kam: Ihre Dateien (dort, wo der Lauf
/// sie hinlegte) gehören wieder ihr, und sie ist wieder da. Merkliste und Favoriten, die mit
/// zum anderen Titel gingen, bleiben dort auch.
async fn split(
    tx: &mut SqliteConnection,
    run: i64,
    title: i64,
    into: i64,
    steps: &[Step],
) -> sqlx::Result<()> {
    for step in steps.iter().filter(|s| s.kind == StepKind::File) {
        sqlx::query("UPDATE files SET title_id = ? WHERE title_id = ? AND path = ?")
            .bind(title)
            .bind(into)
            .bind(&step.new)
            .execute(&mut *tx)
            .await?;
    }
    sqlx::query("UPDATE titles SET missing_since = NULL WHERE id = ?")
        .bind(title)
        .execute(&mut *tx)
        .await?;
    sqlx::query("DELETE FROM rename_merges WHERE run_id = ? AND title_id = ?")
        .bind(run)
        .bind(title)
        .execute(&mut *tx)
        .await?;
    Ok(())
}

/// Nimmt einen Lauf zurück, Titel für Titel in umgekehrter Reihenfolge. Was sich seitdem
/// geändert hat (verschoben, gelöscht, alter Name wieder belegt), bleibt und wird gemeldet.
async fn undo(state: &AppState, run: i64, tick: Tick<'_>) -> sqlx::Result<()> {
    let rows: Vec<StepRow> = sqlx::query_as(
        "SELECT s.title_id, l.path AS library, s.kind, s.old, s.new FROM rename_steps s
         JOIN libraries l ON l.id = s.library_id
         WHERE s.run_id = ? AND s.done = 1 ORDER BY s.id",
    )
    .bind(run)
    .fetch_all(&state.db)
    .await?;
    // Je Titel seine Schritte in der Reihenfolge der Ausführung; die Titel rückwärts
    let mut titles: Vec<(i64, Vec<StepRow>)> = Vec::new();
    for row in rows {
        match titles.last_mut() {
            Some((id, steps)) if *id == row.title_id => steps.push(row),
            _ => titles.push((row.title_id, vec![row])),
        }
    }
    titles.reverse();
    let total = titles.len() as i64;
    let mut report = UndoReport {
        run,
        ..Default::default()
    };
    let busy = playing(state).await?;
    for (done, (title, rows)) in titles.into_iter().enumerate() {
        let folder = rows.iter().find(|row| row.kind == "folder");
        let label = folder.map_or_else(String::new, |row| join(&row.library, &row.new));
        tick(
            done as i64,
            total,
            report.skipped.len() as i64,
            Some(&label),
        );
        let steps: Vec<Step> = rows
            .iter()
            .filter_map(|row| {
                Some(Step {
                    kind: StepKind::of(&row.kind)?,
                    old: row.old.clone(),
                    new: row.new.clone(),
                })
            })
            .collect();
        let root = rows
            .first()
            .and_then(|row| library::resolve(&state.cfg.media_dir, &row.library));
        // Eine Fassung lässt sich nur trennen, solange es ihren Titel noch gibt
        let into: Option<i64> = sqlx::query_scalar(
            "SELECT into_id FROM rename_merges WHERE run_id = ? AND title_id = ?",
        )
        .bind(run)
        .bind(title)
        .fetch_optional(&state.db)
        .await?;
        let exists = sqlx::query_scalar::<_, i64>("SELECT COUNT(*) FROM titles WHERE id = ?")
            .bind(title)
            .fetch_one(&state.db)
            .await?
            > 0;
        let (Some(root), Some(folder), false, true) = (
            root,
            folder,
            busy.contains(&title),
            into.is_none() || exists,
        ) else {
            report.skipped.push(label);
            continue;
        };
        let back = steps.clone();
        let ok = tokio::task::spawn_blocking(move || perform_all(&root, &back, false))
            .await
            .unwrap_or(false);
        if !ok {
            report.skipped.push(label);
            continue;
        }
        let back = reversed(&steps);
        let mut tx = state.db.begin_with("BEGIN IMMEDIATE").await?;
        if let Some(into) = into {
            split(&mut tx, run, title, into, &steps).await?;
        }
        if exists {
            remap(&mut tx, title, &folder.old, &|path| moved(path, &back)).await?;
        }
        sqlx::query("DELETE FROM rename_steps WHERE run_id = ? AND title_id = ?")
            .bind(run)
            .bind(title)
            .execute(&mut *tx)
            .await?;
        tx.commit().await?;
        report.undone += 1;
    }
    // Ganz zurückgenommen ist der Lauf erst, wenn kein Schritt mehr offen ist
    sqlx::query(
        "UPDATE rename_runs SET undone_at = ? WHERE id = ?
         AND NOT EXISTS (SELECT 1 FROM rename_steps WHERE run_id = ?)",
    )
    .bind(now())
    .bind(run)
    .bind(run)
    .execute(&state.db)
    .await?;
    tick(total, total, report.skipped.len() as i64, None);
    if let Ok(mut shared) = state.rename.lock() {
        shared.report = Some(report);
    }
    Ok(())
}

/// Die Aufgabe `rename`: führt aus, was der Verwalter gestartet hat. Solange sie läuft,
/// liest keine Bibliothek ein.
pub async fn job(
    state: &AppState,
    tick: impl Fn(i64, i64, i64, Option<&str>) + Sync,
) -> Result<(), &'static str> {
    const DB: &str = "internal";
    let job = state
        .rename
        .lock()
        .ok()
        .and_then(|mut shared| shared.job.take())
        .ok_or(DB)?;
    let _scans = state.scans.lock().await;
    recover(state).await.map_err(|_| DB)?;
    let result = match &job {
        Job::Run { plan, except, user } => run(state, plan, except, user, &tick).await,
        Job::Undo { run } => undo(state, *run, &tick).await,
    };
    // Der Plan ist verbraucht: Die Platte sieht jetzt anders aus
    if let Ok(mut shared) = state.rename.lock() {
        shared.plan = None;
    }
    result.map_err(|e| {
        tracing::error!("Umbenennen abgebrochen: {e}");
        DB
    })
}
