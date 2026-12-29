//! Sicherungen der Datenbank im Ordner `backups` des Datenordners. Eine entsteht jeden Tag
//! von selbst, weitere auf Knopfdruck. Zurückgespielt wird von Hand: Server anhalten und
//! die Sicherung als `server.db` in den Datenordner legen.

use crate::auth::Admin;
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, State};
use axum::http::StatusCode;
use serde::Serialize;
use std::path::PathBuf;

/// So viele Sicherungen bleiben liegen; die älteste weicht
const KEEP: usize = 10;
const DAY: i64 = 86_400;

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
