//! Bibliothek aufräumen: Dateien in den Medienordnern, die CouchOwl nie liest (Texte,
//! Webseiten, Prüfsummen, Programme, Reste von Windows und macOS, Beispiel-Videos und
//! Bilder, auf die nichts verweist). Die Liste entsteht immer frisch von der Platte; die
//! App schickt nur die Arten, nie Pfade.

use crate::scan::{IMAGE, VIDEO, extension_in, stem};
use crate::state::AppState;
use serde::Serialize;
use std::collections::HashSet;
use std::path::Path;

/// So tief sucht das Aufräumen: Serie / Staffel / Unterordner und etwas Luft
const MAX_DEPTH: usize = 8;
/// So viele Dateien je Art zeigt die Vorschau einzeln
const SHOWN: usize = 200;

/// Die Arten, in der Reihenfolge der Seite
pub const KINDS: [&str; 7] = [
    "text",
    "web",
    "checksums",
    "programs",
    "system",
    "samples",
    "images",
];

/// Die Art einer Datei; `None`: gehört zu den Medien oder ist unbekannt
fn kind_of(name: &str, image_used: bool) -> Option<&'static str> {
    let lower = name.to_lowercase();
    if ["thumbs.db", "desktop.ini", ".ds_store"].contains(&lower.as_str()) {
        return Some("system");
    }
    if extension_in(name, &["txt"]) {
        return Some("text");
    }
    if extension_in(name, &["html", "htm", "url"]) {
        return Some("web");
    }
    if extension_in(name, &["sfv", "md5"]) {
        return Some("checksums");
    }
    if extension_in(name, &["exe"]) {
        return Some("programs");
    }
    let s = stem(&lower);
    if extension_in(name, &VIDEO) && (s.ends_with("-sample") || s == "sample") {
        return Some("samples");
    }
    if extension_in(name, &IMAGE) && !image_used {
        return Some("images");
    }
    None
}

#[derive(Serialize, Default, Debug)]
pub struct Kind {
    pub id: &'static str,
    pub count: usize,
    pub bytes: u64,
    /// Die ersten Dateien, ab dem Medienordner
    pub files: Vec<String>,
}

/// Eine gefundene Datei: Art, Pfad ab dem Medienordner, Größe
type Hit = (&'static str, String, u64);

fn walk(media: &Path, rel: &str, used: &HashSet<String>, depth: usize, out: &mut Vec<Hit>) {
    let Ok(entries) = std::fs::read_dir(media.join(rel)) else {
        return;
    };
    for entry in entries.filter_map(Result::ok) {
        let Ok(name) = entry.file_name().into_string() else {
            continue;
        };
        let path = if rel.is_empty() {
            name.clone()
        } else {
            format!("{rel}/{name}")
        };
        let Ok(meta) = entry.metadata() else {
            continue;
        };
        if meta.is_dir() {
            // Ordner der Synology (@eaDir, #recycle) und versteckte bleiben unberührt
            if depth < MAX_DEPTH && !name.starts_with(['.', '@', '#']) {
                walk(media, &path, used, depth + 1, out);
            }
        } else if meta.is_file()
            && let Some(kind) = kind_of(&name, used.contains(&path))
        {
            out.push((kind, path, meta.len()));
        }
    }
}

/// Bilder, die die Datenbank kennt (Plakat, Hintergrund, Logo, Staffel, Folge, Album), als
/// Pfade ab dem Medienordner
async fn used_images(state: &AppState) -> sqlx::Result<HashSet<String>> {
    let rows: Vec<(String, String)> = sqlx::query_as(
        "SELECT l.path, t.poster FROM titles t JOIN libraries l ON l.id = t.library_id WHERE t.poster IS NOT NULL
         UNION SELECT l.path, t.backdrop FROM titles t JOIN libraries l ON l.id = t.library_id WHERE t.backdrop IS NOT NULL
         UNION SELECT l.path, t.logo FROM titles t JOIN libraries l ON l.id = t.library_id WHERE t.logo IS NOT NULL
         UNION SELECT l.path, s.local FROM season_art s JOIN titles t ON t.id = s.title_id
               JOIN libraries l ON l.id = t.library_id WHERE s.local IS NOT NULL
         UNION SELECT l.path, e.thumb FROM episodes e JOIN titles t ON t.id = e.title_id
               JOIN libraries l ON l.id = t.library_id WHERE e.thumb IS NOT NULL
         UNION SELECT l.path, a.cover FROM albums a JOIN libraries l ON l.id = a.library_id WHERE a.cover IS NOT NULL",
    )
    .fetch_all(&state.db)
    .await?;
    Ok(rows
        .into_iter()
        .map(|(library, path)| format!("{library}/{path}"))
        .collect())
}

/// Sucht in allen Bibliotheken
async fn find(state: &AppState) -> sqlx::Result<Vec<Hit>> {
    let used = used_images(state).await?;
    let libraries: Vec<String> = sqlx::query_scalar("SELECT path FROM libraries ORDER BY path")
        .fetch_all(&state.db)
        .await?;
    let media = state.cfg.media_dir.clone();
    Ok(tokio::task::spawn_blocking(move || {
        let mut out = Vec::new();
        for library in libraries {
            walk(&media, &library, &used, 0, &mut out);
        }
        out.sort_by(|a, b| a.1.cmp(&b.1));
        out
    })
    .await
    .unwrap_or_default())
}

/// Die Vorschau: je Art Anzahl, Größe und die ersten Dateien
pub async fn preview(state: &AppState) -> sqlx::Result<Vec<Kind>> {
    let hits = find(state).await?;
    Ok(KINDS
        .iter()
        .map(|id| {
            let mut kind = Kind {
                id,
                ..Default::default()
            };
            for (_, path, bytes) in hits.iter().filter(|h| h.0 == *id) {
                kind.count += 1;
                kind.bytes += bytes;
                if kind.files.len() < SHOWN {
                    kind.files.push(path.clone());
                }
            }
            kind
        })
        .collect())
}

#[derive(Serialize, Default, Debug, Clone)]
pub struct Deleted {
    pub deleted: usize,
    pub bytes: u64,
    /// Was sich nicht löschen ließ, mit Grund; die ersten
    pub failed: Vec<Failed>,
    pub failed_count: usize,
}

#[derive(Serialize, Debug, Clone)]
pub struct Failed {
    pub path: String,
    /// `no_permission`, `read_only`, `gone` oder `other`
    pub reason: &'static str,
}

/// Was das Löschen als Nächstes tut und was es zuletzt ergab
#[derive(Default)]
pub struct Job {
    pub kinds: Vec<String>,
    pub last: Option<Deleted>,
}

/// So viele Fehlschläge je Lauf kommen einzeln ins Protokoll
const LOGGED: usize = 500;

fn reason(e: &std::io::Error) -> &'static str {
    match e.kind() {
        std::io::ErrorKind::PermissionDenied => "no_permission",
        std::io::ErrorKind::ReadOnlyFilesystem => "read_only",
        std::io::ErrorKind::NotFound => "gone",
        _ => "other",
    }
}

/// Löscht alle Dateien der Arten aus `state.cleanup`, frisch gesucht. `progress(done,
/// total, failed)`; das Ergebnis steht danach in `state.cleanup.last`.
pub async fn run(state: &AppState, progress: impl Fn(i64, i64, i64)) -> Result<(), &'static str> {
    let kinds: HashSet<String> = state
        .cleanup
        .lock()
        .map(|job| job.kinds.iter().cloned().collect())
        .unwrap_or_default();
    let hits: Vec<Hit> = find(state)
        .await
        .map_err(|_| "internal")?
        .into_iter()
        .filter(|h| kinds.contains(h.0))
        .collect();
    let total = hits.len() as i64;
    let mut out = Deleted::default();
    progress(0, total, 0);
    for (i, (_, path, bytes)) in hits.into_iter().enumerate() {
        if crate::routes::tasks::stopping(state, crate::routes::tasks::CLEANUP) {
            break;
        }
        match tokio::fs::remove_file(state.cfg.media_dir.join(&path)).await {
            Ok(()) => {
                out.deleted += 1;
                out.bytes += bytes;
            }
            Err(e) => {
                let reason = reason(&e);
                if out.failed_count < LOGGED {
                    crate::tasklog::add(
                        &state.db,
                        "file_not_deleted",
                        serde_json::json!({ "path": path, "reason": reason }),
                    )
                    .await;
                }
                out.failed_count += 1;
                if out.failed.len() < SHOWN {
                    out.failed.push(Failed { path, reason });
                }
            }
        }
        progress(i as i64 + 1, total, out.failed_count as i64);
    }
    if let Ok(mut job) = state.cleanup.lock() {
        job.last = Some(out);
    }
    if crate::routes::tasks::stopping(state, crate::routes::tasks::CLEANUP) {
        return Err(crate::routes::tasks::CANCELLED);
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::kind_of;

    #[test]
    fn kinds_of_files() {
        for (name, used, kind) in [
            ("Info.txt", false, Some("text")),
            ("Film.URL", false, Some("web")),
            ("readme.htm", false, Some("web")),
            ("a.sfv", false, Some("checksums")),
            ("setup.exe", false, Some("programs")),
            ("Thumbs.db", false, Some("system")),
            (".DS_Store", false, Some("system")),
            ("film-sample.mkv", false, Some("samples")),
            ("sample.mp4", false, Some("samples")),
            ("banner.jpg", false, Some("images")),
            ("poster.jpg", true, None),
            ("Film.mkv", false, None),
            ("Film-trailer.mkv", false, None),
            ("Film.de.srt", false, None),
            ("couchowl.json", false, None),
            ("movie.nfo", false, None),
        ] {
            assert_eq!(kind_of(name, used), kind, "{name}");
        }
    }
}
