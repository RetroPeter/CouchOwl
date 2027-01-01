//! „Ordner und Dateien umbenennen“: gibt abgeglichenen Filmen und Serien die Namen
//! `Titel (Jahr)/Titel (Jahr).mkv` und `Serie (2005 - 2019)/Staffel 01/S01E02 - Folge.mkv`.
//! Erst planen ([`plan`]), dann ausführen ([`job`]). Jeder Schritt steht im Protokoll
//! (`rename_steps`) und lässt sich zurücknehmen. Die Zeilen der Datenbank bleiben dieselben;
//! nur ihre Pfade ziehen nach. So bleiben Gesehen-Stand, Fortsetzen und Downloads erhalten.

mod names;
mod plan;
mod run;
mod view;

pub use names::clean;
pub use plan::plan;
pub use run::{job, recover};
pub use view::{PlanView, Row, RunView, log, runs};

use crate::now;
use crate::state::AppState;
use names::join;
use serde::Serialize;
use std::collections::HashSet;
use std::sync::Arc;

/// Wer in den letzten Minuten einen Stand gespeichert hat, schaut gerade
const PLAYING_SECS: i64 = 120;

/// So viele Läufe bleiben im Protokoll
const RUNS_KEPT: i64 = 10;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum StepKind {
    Dir,
    File,
    Mkdir,
}

impl StepKind {
    const fn code(self) -> &'static str {
        match self {
            Self::Dir => "dir",
            Self::File => "file",
            Self::Mkdir => "mkdir",
        }
    }

    fn of(code: &str) -> Option<Self> {
        match code {
            "dir" => Some(Self::Dir),
            "file" => Some(Self::File),
            "mkdir" => Some(Self::Mkdir),
            _ => None,
        }
    }
}

/// Ein Schritt auf der Platte; Pfade ab dem Ordner der Bibliothek. `Mkdir` legt `new` an.
#[derive(Clone, PartialEq, Eq, Debug)]
pub struct Step {
    pub kind: StepKind,
    pub old: String,
    pub new: String,
}

/// Ein Titel, der andere Namen bekäme
#[derive(Debug)]
pub struct Item {
    pub title_id: i64,
    pub library_id: i64,
    /// Ordner der Bibliothek unter dem Medienordner
    pub library: String,
    pub kind: String,
    /// `titles.folder` heute und danach
    pub folder: String,
    pub new_folder: String,
    pub steps: Vec<Step>,
    /// Dateien mit festem Namen, die bleiben
    pub stay: Vec<String>,
}

impl Item {
    fn files(&self) -> i64 {
        self.steps
            .iter()
            .filter(|s| s.kind == StepKind::File)
            .count() as i64
    }
}

/// Ein abgeglichener Titel, der nicht umbenannt wird. `reason`: `same_name`, `playing`,
/// `no_year`, `no_end` (Ende der Serie unbekannt), `stale` (Platte und Datenbank passen nicht
/// zusammen, erst neu einlesen), `bad_name`.
#[derive(Serialize, Clone, Debug, PartialEq)]
pub struct Skip {
    pub reason: &'static str,
    pub title: String,
    /// Ordner des Titels oder das belegte Ziel, mit dem Ordner der Bibliothek davor
    pub path: String,
}

#[derive(Debug)]
pub struct Plan {
    pub id: String,
    pub items: Vec<Item>,
    pub skipped: Vec<Skip>,
    /// Titel ohne Abgleich; sie fasst das Umbenennen nicht an
    pub unmatched: i64,
}

/// Was der Verwalter gestartet hat; die Aufgabe `rename` holt es sich ab
pub enum Job {
    Run {
        plan: Arc<Plan>,
        except: HashSet<i64>,
        user: String,
    },
    Undo {
        run: i64,
    },
}

#[derive(Serialize, Clone, Default, Debug)]
pub struct ScanStatus {
    pub running: bool,
    pub done: i64,
    pub total: i64,
    pub error: Option<&'static str>,
}

/// Ergebnis des letzten Zurücknehmens: was nicht ging, nennt die App beim Namen
#[derive(Serialize, Clone, Default, Debug)]
pub struct UndoReport {
    pub run: i64,
    pub undone: i64,
    pub skipped: Vec<String>,
}

/// Stand des Umbenennens zwischen den Anfragen
#[derive(Default)]
pub struct Shared {
    pub scan: ScanStatus,
    pub plan: Option<Arc<Plan>>,
    pub job: Option<Job>,
    pub report: Option<UndoReport>,
}

/// Wo `path` nach den Schritten liegt
pub fn moved(path: &str, steps: &[Step]) -> String {
    let mut path = path.to_owned();
    for step in steps {
        match step.kind {
            StepKind::Mkdir => {}
            _ if path == step.old => path = step.new.clone(),
            StepKind::Dir => {
                if let Some(rest) = path
                    .strip_prefix(&step.old)
                    .and_then(|rest| rest.strip_prefix('/'))
                {
                    path = join(&step.new, rest);
                }
            }
            StepKind::File => {}
        }
    }
    path
}

/// Die Schritte rückwärts, jeder umgedreht: So nimmt man sie zurück
fn reversed(steps: &[Step]) -> Vec<Step> {
    steps
        .iter()
        .rev()
        .map(|step| Step {
            kind: step.kind,
            old: step.new.clone(),
            new: step.old.clone(),
        })
        .collect()
}

/// Titel, die gerade jemand schaut
async fn playing(state: &AppState) -> sqlx::Result<HashSet<i64>> {
    let ids: Vec<i64> = sqlx::query_scalar(
        "SELECT DISTINCT f.title_id FROM progress p JOIN files f ON f.id = p.file_id
         WHERE p.updated_at > ?",
    )
    .bind(now() - PLAYING_SECS)
    .fetch_all(&state.db)
    .await?;
    Ok(ids.into_iter().collect())
}

#[derive(sqlx::FromRow)]
struct StepRow {
    title_id: i64,
    library: String,
    kind: String,
    old: String,
    new: String,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn paths_follow_the_steps_and_back() {
        let step = |kind, old: &str, new: &str| Step {
            kind,
            old: old.into(),
            new: new.into(),
        };
        let steps = [
            step(StepKind::Mkdir, "", "Serie/Staffel 02"),
            step(
                StepKind::File,
                "Serie/s02e01.mkv",
                "Serie/Staffel 02/S02E01.mkv",
            ),
            step(StepKind::Dir, "Serie/Season 1", "Serie/Staffel 01"),
            step(StepKind::Dir, "Serie", "Serie (2005 - )"),
        ];
        assert_eq!(
            moved("Serie/s02e01.mkv", &steps),
            "Serie (2005 - )/Staffel 02/S02E01.mkv"
        );
        assert_eq!(
            moved("Serie/Season 1/a.mkv", &steps),
            "Serie (2005 - )/Staffel 01/a.mkv"
        );
        assert_eq!(
            moved("Serie/poster.jpg", &steps),
            "Serie (2005 - )/poster.jpg"
        );
        // Ein Ordner, der nur so anfängt, bleibt
        assert_eq!(moved("Serie 2/a.mkv", &steps), "Serie 2/a.mkv");
        let back = reversed(&steps);
        assert_eq!(
            moved("Serie (2005 - )/Staffel 02/S02E01.mkv", &back),
            "Serie/s02e01.mkv"
        );
        assert_eq!(
            moved("Serie (2005 - )/Staffel 01/a.mkv", &back),
            "Serie/Season 1/a.mkv"
        );
    }
}
