//! Sicherungen der Datenbank im Ordner `backups` des Datenordners. Eine entsteht jeden Tag
//! von selbst, weitere auf Knopfdruck. Zurückspielen legt die Sicherung bereit und beendet
//! den Server; Docker startet ihn neu, und beim Start tritt sie an die Stelle der Datenbank.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, State};
use axum::http::StatusCode;
use serde::Serialize;
use std::path::{Path as FsPath, PathBuf};

/// So viele Sicherungen bleiben liegen; die älteste weicht
const KEEP: usize = 10;
const DAY: i64 = 86_400;
/// Bereitgelegte Sicherung im Datenordner; der nächste Start übernimmt sie
const RESTORE: &str = "server.db.restore";

#[derive(Serialize, Debug, PartialEq)]
pub struct Backup {
    name: String,
    /// Sekunden seit 1970
    created: i64,
    size: u64,
}

fn dir(state: &AppState) -> PathBuf {
    state.cfg.data_dir.join("backups")
}

/// `couchowl-<Sekunden>.db`, sonst nichts: kein Weg hinaus aus dem Ordner
fn created_of(name: &str) -> Option<i64> {
    let digits = name.strip_prefix("couchowl-")?.strip_suffix(".db")?;
    (!digits.is_empty() && digits.len() <= 12 && digits.bytes().all(|b| b.is_ascii_digit()))
        .then(|| digits.parse().ok())?
}

async fn all(state: &AppState) -> Vec<Backup> {
    let mut out = Vec::new();
    let Ok(mut entries) = tokio::fs::read_dir(dir(state)).await else {
        return out;
    };
    while let Ok(Some(entry)) = entries.next_entry().await {
        let Some(name) = entry.file_name().to_str().map(str::to_owned) else {
            continue;
        };
        if let (Some(created), Ok(meta)) = (created_of(&name), entry.metadata().await) {
            out.push(Backup {
                name,
                created,
                size: meta.len(),
            });
        }
    }
    out.sort_by_key(|b| std::cmp::Reverse(b.created));
    out
}

pub async fn list(State(state): State<AppState>, _: Admin) -> ApiResult<Json<Vec<Backup>>> {
    Ok(Json(all(&state).await))
}

/// Schreibt eine vollständige, in sich stimmige Kopie der Datenbank.
pub async fn make(state: &AppState) -> ApiResult<()> {
    let dir = dir(state);
    tokio::fs::create_dir_all(&dir).await?;
    let file = dir.join(format!("couchowl-{}.db", now()));
    // Zwei Sicherungen in derselben Sekunde: Die erste gilt
    if tokio::fs::try_exists(&file).await.unwrap_or(false) {
        return Ok(());
    }
    let target = file.to_str().ok_or(ApiError::INTERNAL)?;
    sqlx::query("VACUUM INTO ?")
        .bind(target)
        .execute(&state.db)
        .await?;
    for old in all(state).await.into_iter().skip(KEEP) {
        tokio::fs::remove_file(dir.join(old.name)).await.ok();
    }
    Ok(())
}

pub async fn create(State(state): State<AppState>, _: Admin) -> ApiResult<Json<Vec<Backup>>> {
    make(&state).await?;
    Ok(Json(all(&state).await))
}

pub async fn delete(
    State(state): State<AppState>,
    _: Admin,
    Path(name): Path<String>,
) -> ApiResult<StatusCode> {
    let missing = ApiError::not_found("not_found");
    if created_of(&name).is_none() {
        return Err(missing);
    }
    tokio::fs::remove_file(dir(&state).join(name))
        .await
        .map_err(|_| missing)?;
    Ok(StatusCode::NO_CONTENT)
}

/// Spielt eine Sicherung zurück. Vorher sichert der Server den jetzigen Stand, damit sich
/// auch das Zurückspielen rückgängig machen lässt. Danach endet er; Docker startet ihn neu
/// (`restart: unless-stopped` in der Compose-Datei).
pub async fn restore(
    State(state): State<AppState>,
    _: Admin,
    Path(name): Path<String>,
) -> ApiResult<StatusCode> {
    let missing = ApiError::not_found("not_found");
    if created_of(&name).is_none() {
        return Err(missing);
    }
    let source = dir(&state).join(&name);
    if !tokio::fs::try_exists(&source).await.unwrap_or(false) {
        return Err(missing);
    }
    make(&state).await?;
    // Erst ganz kopieren, dann umbenennen: Ein halber Stand wird nie übernommen
    let staged = state.cfg.data_dir.join(RESTORE);
    let partial = staged.with_extension("part");
    tokio::fs::copy(&source, &partial).await?;
    tokio::fs::rename(&partial, &staged).await?;
    tracing::warn!("Sicherung {name} wird zurückgespielt; der Server startet neu");
    tokio::spawn(async move {
        // Die Antwort soll noch hinausgehen
        tokio::time::sleep(std::time::Duration::from_millis(500)).await;
        // Schließen schreibt das Protokoll (WAL) in die Datenbank zurück
        state.db.close().await;
        std::process::exit(0);
    });
    Ok(StatusCode::ACCEPTED)
}

/// Beim Start: Liegt eine Sicherung bereit, tritt sie an die Stelle der Datenbank. Das
/// WAL-Protokoll der alten gehört nicht zu ihr und fliegt hinaus.
pub fn take_restore(data_dir: &FsPath) -> std::io::Result<()> {
    let staged = data_dir.join(RESTORE);
    if !staged.exists() {
        return Ok(());
    }
    for leftover in ["server.db-wal", "server.db-shm"] {
        match std::fs::remove_file(data_dir.join(leftover)) {
            Err(e) if e.kind() != std::io::ErrorKind::NotFound => return Err(e),
            _ => {}
        }
    }
    std::fs::rename(staged, data_dir.join("server.db"))?;
    tracing::warn!("Sicherung zurückgespielt");
    Ok(())
}

/// Läuft neben dem Server: einmal am Tag eine Sicherung, wenn die jüngste älter ist.
pub async fn daily(state: AppState) {
    loop {
        let newest = all(&state).await.first().map_or(0, |b| b.created);
        if now() - newest >= DAY
            && let Err(e) = make(&state).await
        {
            tracing::warn!("Tägliche Sicherung fehlgeschlagen: {e:?}");
        }
        tokio::time::sleep(std::time::Duration::from_secs(3600)).await;
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn staged_backup_replaces_database_and_its_log() {
        let dir = std::env::temp_dir().join(format!("couchowl-restore-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        // Ohne bereitgelegte Sicherung bleibt alles, wie es ist
        std::fs::write(dir.join("server.db"), "alt").unwrap();
        std::fs::write(dir.join("server.db-wal"), "protokoll").unwrap();
        super::take_restore(&dir).unwrap();
        assert!(dir.join("server.db-wal").exists());
        std::fs::write(dir.join(super::RESTORE), "neu").unwrap();
        super::take_restore(&dir).unwrap();
        assert_eq!(
            std::fs::read_to_string(dir.join("server.db")).unwrap(),
            "neu"
        );
        assert!(!dir.join("server.db-wal").exists() && !dir.join(super::RESTORE).exists());
        std::fs::remove_dir_all(dir).ok();
    }

    #[test]
    fn only_own_file_names() {
        assert_eq!(
            super::created_of("couchowl-1798560000.db"),
            Some(1_798_560_000)
        );
        for bad in [
            "server.db",
            "couchowl-.db",
            "couchowl-12a.db",
            "../couchowl-1.db",
            "couchowl-1.db/..",
            "couchowl-1234567890123.db",
        ] {
            assert_eq!(super::created_of(bad), None, "{bad}");
        }
    }
}
