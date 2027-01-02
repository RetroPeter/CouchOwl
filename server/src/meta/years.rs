//! Aufgabe „Jahre abgleichen“: holt für alle abgeglichenen Titel das Jahr bei der Quelle.
//! Das Jahr aus dem Ordnernamen stimmt oft nicht; seit 0.2.3 übernimmt der Abgleich das Jahr
//! immer, diese Aufgabe holt es für die Titel nach, die vorher abgeglichen wurden. Ein
//! gesperrtes Jahr bleibt.

use super::{Keys, Kind, MetaError};
use crate::now;
use crate::state::AppState;
use sqlx::types::Json;
use std::time::Duration;

/// Pause zwischen zwei Titeln, damit die Quellen den Server nicht ausbremsen
const PAUSE: Duration = Duration::from_millis(150);

#[derive(sqlx::FromRow)]
struct Row {
    id: i64,
    kind: String,
    tmdb_id: Option<String>,
    imdb_id: Option<String>,
    tvdb_id: Option<String>,
    year: Option<i64>,
    locked: Json<Vec<String>>,
}

/// Gibt es Titel, deren Jahr noch fehlt? Dann startet die Aufgabe nach dem Serverstart.
pub async fn pending(db: &sqlx::SqlitePool) -> sqlx::Result<bool> {
    let count: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM titles
         WHERE matched_at IS NOT NULL AND missing_since IS NULL AND year_checked IS NULL
           AND (tmdb_id IS NOT NULL OR imdb_id IS NOT NULL OR tvdb_id IS NOT NULL)",
    )
    .fetch_one(db)
    .await?;
    Ok(count > 0)
}

/// Von Hand gestartet, sieht die Aufgabe alle Titel neu nach
pub async fn reset(db: &sqlx::SqlitePool) -> sqlx::Result<()> {
    sqlx::query("UPDATE titles SET year_checked = NULL")
        .execute(db)
        .await?;
    Ok(())
}

/// `progress(done, total, skipped)`. Ein Fehler, der alle weiteren Titel auch träfe
/// (Schlüssel, Limit, Erreichbarkeit), hält an; die übrigen Titel kommen beim nächsten Start.
pub async fn run(state: &AppState, progress: impl Fn(i64, i64, i64)) -> Result<(), &'static str> {
    const DB: &str = "internal";
    let rows: Vec<Row> = sqlx::query_as(
        "SELECT id, kind, tmdb_id, imdb_id, tvdb_id, year, locked FROM titles
         WHERE matched_at IS NOT NULL AND missing_since IS NULL AND year_checked IS NULL
           AND (tmdb_id IS NOT NULL OR imdb_id IS NOT NULL OR tvdb_id IS NOT NULL)
         ORDER BY id",
    )
    .fetch_all(&state.db)
    .await
    .map_err(|_| DB)?;
    let keys = Keys::load(&state.db).await.map_err(|_| DB)?;
    let total = rows.len() as i64;
    let mut skipped = 0;
    progress(0, total, 0);
    for (done, row) in rows.iter().enumerate() {
        if crate::routes::tasks::stopping(state, crate::routes::tasks::YEARS) {
            return Err(crate::routes::tasks::CANCELLED);
        }
        let found = super::by_ids_plain(
            state,
            &keys,
            Kind::of(&row.kind),
            row.tmdb_id.as_deref(),
            row.imdb_id.as_deref(),
            row.tvdb_id.as_deref(),
        )
        .await;
        let year = match found {
            Ok(d) => d.year,
            Err(MetaError::NotFound | MetaError::NoKey) => None,
            Err(e) => return Err(e.code()),
        };
        skipped += i64::from(year.is_none());
        let locked = row.locked.iter().any(|l| l == "year");
        let changed = sqlx::query(
            "UPDATE titles SET year = CASE WHEN ? THEN year ELSE COALESCE(?, year) END,
                year_checked = ? WHERE id = ?
             RETURNING year IS NOT ?",
        )
        .bind(locked)
        .bind(year)
        .bind(now())
        .bind(row.id)
        .bind(row.year)
        .fetch_optional(&state.db)
        .await
        .map_err(|_| DB)?
        .is_some_and(|r| sqlx::Row::get::<bool, _>(&r, 0));
        // Die Metadaten-Datei neben dem Titel bekommt das neue Jahr auch, sonst brächte ein
        // späteres Einlesen das alte zurück
        if changed {
            let _ = crate::sidecar::write(state, row.id).await;
        }
        progress(done as i64 + 1, total, skipped);
        tokio::time::sleep(PAUSE).await;
    }
    Ok(())
}
