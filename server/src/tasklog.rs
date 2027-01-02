//! Protokoll der Aufgaben: Start, Ende, Fehler und einzelne Probleme (etwa Dateien, die
//! sich nicht löschen ließen). Die App zeigt es unter „Laufende Aufgaben“.

use crate::now;
use serde::Serialize;
use serde_json::Value;
use sqlx::SqlitePool;

/// So viele Einträge bleiben; ältere fallen beim Schreiben weg
const KEEP: i64 = 5000;

/// Schreibt einen Eintrag. Ein Fehler dabei hält keine Aufgabe auf.
pub async fn add(db: &SqlitePool, action: &str, detail: Value) {
    let result = sqlx::query("INSERT INTO task_log (action, detail, created_at) VALUES (?, ?, ?)")
        .bind(action)
        .bind(detail.to_string())
        .bind(now())
        .execute(db)
        .await;
    if let Err(e) = result {
        tracing::warn!("Protokolleintrag fehlgeschlagen: {e}");
        return;
    }
    let _ = sqlx::query("DELETE FROM task_log WHERE id <= (SELECT MAX(id) FROM task_log) - ?")
        .bind(KEEP)
        .execute(db)
        .await;
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Entry {
    pub id: i64,
    pub action: String,
    #[sqlx(json)]
    pub detail: Value,
    pub created_at: i64,
}

/// Je Aufgabe der letzte Eintrag über ihr Ende (fertig, abgebrochen, pausiert, von Hand beendet)
pub async fn last_ends(db: &SqlitePool) -> sqlx::Result<Vec<Entry>> {
    sqlx::query_as(
        "SELECT id, action, detail, created_at FROM (
             SELECT *, ROW_NUMBER() OVER (
                 PARTITION BY json_extract(detail, '$.task') ORDER BY id DESC) AS n
             FROM task_log WHERE action IN ('task_done', 'task_failed', 'task_paused', 'task_cancelled'))
         WHERE n = 1",
    )
    .fetch_all(db)
    .await
}

/// Die neuesten Einträge, vor `before` (Nummer eines Eintrags) weiterblätternd
pub async fn page(db: &SqlitePool, before: Option<i64>, limit: i64) -> sqlx::Result<Vec<Entry>> {
    sqlx::query_as(
        "SELECT id, action, detail, created_at FROM task_log
         WHERE id < ? ORDER BY id DESC LIMIT ?",
    )
    .bind(before.unwrap_or(i64::MAX))
    .bind(limit)
    .fetch_all(db)
    .await
}
