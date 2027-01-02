//! Helfer-Aufgabe „Alles neu laden“: gleicht alle schon abgeglichenen Titel einmal voll neu
//! ab, über die gespeicherte Nummer. Titel, Jahr, Texte, Bilder, Besetzung, Bewertungen und
//! Folgen kommen frisch von der Quelle, auch in gesperrte Felder; die Schlösser bleiben.
//! Gedacht für die Korrektur nach 0.2.3 (Titel aus alten NFO-Dateien, Screenshots als
//! Cover); sie fliegt später wieder raus. Startet nur von Hand.

use super::{Keys, Kind, MetaError, apply};
use crate::state::AppState;
use std::time::Duration;

/// Pause zwischen zwei Titeln, damit die Quellen den Server nicht ausbremsen
const PAUSE: Duration = Duration::from_millis(250);

#[derive(sqlx::FromRow)]
struct Row {
    id: i64,
    kind: String,
    tmdb_id: Option<String>,
    imdb_id: Option<String>,
    tvdb_id: Option<String>,
}

/// `progress(done, total, skipped)`. Ein Fehler, der alle weiteren Titel auch träfe
/// (Schlüssel, Limit, Erreichbarkeit), hält an.
pub async fn run(state: &AppState, progress: impl Fn(i64, i64, i64)) -> Result<(), &'static str> {
    const DB: &str = "internal";
    let rows: Vec<Row> = sqlx::query_as(
        "SELECT id, kind, tmdb_id, imdb_id, tvdb_id FROM titles
         WHERE matched_at IS NOT NULL AND missing_since IS NULL
           AND (tmdb_id IS NOT NULL OR imdb_id IS NOT NULL OR tvdb_id IS NOT NULL)
         ORDER BY id",
    )
    .fetch_all(&state.db)
    .await
    .map_err(|_| DB)?;
    let keys = Keys::load(&state.db).await.map_err(|_| DB)?;
    let options = apply::Options {
        fields: None,
        only_empty: false,
        folder_title_empty: true,
        ignore_locks: true,
    };
    let total = rows.len() as i64;
    let mut skipped = 0;
    progress(0, total, 0);
    for (done, row) in rows.iter().enumerate() {
        if crate::routes::tasks::stopping(state, crate::routes::tasks::REFRESH) {
            return Err(crate::routes::tasks::CANCELLED);
        }
        match one(state, &keys, row, &options).await {
            Ok(()) => {
                // Die Metadaten-Datei bekommt die neuen Angaben auch, sonst brächte ein
                // späteres Einlesen die alten zurück
                let _ = crate::sidecar::write(state, row.id).await;
            }
            Err(MetaError::NotFound | MetaError::NoKey) => skipped += 1,
            Err(
                e @ (MetaError::InvalidKey | MetaError::Unreachable | MetaError::RateLimited(_)),
            ) => {
                return Err(e.task_code());
            }
        }
        progress(done as i64 + 1, total, skipped);
        tokio::time::sleep(PAUSE).await;
    }
    Ok(())
}

async fn one(
    state: &AppState,
    keys: &Keys,
    row: &Row,
    options: &apply::Options,
) -> super::MetaResult<()> {
    let kind = Kind::of(&row.kind);
    let mut details = super::by_ids_plain(
        state,
        keys,
        kind,
        row.tmdb_id.as_deref(),
        row.imdb_id.as_deref(),
        row.tvdb_id.as_deref(),
    )
    .await?;
    // Bewertungen von OMDb holt „Bewertungen aktualisieren“; das schont deren Tageslimit
    super::fill_logo(state, keys, kind, &mut details).await;
    let episodes = if kind == Kind::Show {
        let seasons: Vec<i64> =
            sqlx::query_scalar("SELECT DISTINCT season FROM episodes WHERE title_id = ?")
                .bind(row.id)
                .fetch_all(&state.db)
                .await
                .map_err(|_| MetaError::NotFound)?;
        let source = match (&details.tmdb_id, &details.tvdb_id) {
            (Some(id), _) => Some(("tmdb", id.clone())),
            (None, Some(id)) => Some(("tvdb", id.clone())),
            (None, None) => None,
        };
        match source {
            Some((source, id)) => super::episodes(state, keys, source, &id, &seasons)
                .await
                .unwrap_or_default(),
            None => Vec::new(),
        }
    } else {
        Vec::new()
    };
    apply::apply(state, row.id, &details, &episodes, options)
        .await
        .map_err(|_| MetaError::NotFound)
}
