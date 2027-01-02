//! Aufgabe „Bewertungen aktualisieren“: holt für alle Titel mit Nummer die Bewertung von
//! TMDB und über OMDb die von IMDb, Rotten Tomatoes und Metacritic. Titel ohne Werte von
//! OMDb kommen zuerst. Der kostenlose Schlüssel dort reicht für 1.000 Anfragen am Tag: Am
//! Limit hält der Lauf an, und [`nightly`] setzt die Runde fort, bis alle Titel durch sind.

use super::{Keys, Kind, MetaError, omdb, tmdb};
use crate::now;
use crate::routes::system::{set_setting, setting};
use crate::state::AppState;
use sqlx::types::Json;
use std::collections::BTreeMap;
use std::time::Duration;

/// Beginn der offenen Runde (Unixzeit); ohne Eintrag ist keine offen
const ROUND_KEY: &str = "ratings_round";
/// Stunde (Ortszeit), zu der eine offene Runde weiterläuft: nach der Suche nach Intro und
/// Abspann, und OMDb hat das Kontingent dann erneuert
const HOUR: i64 = 4;
/// Pause zwischen zwei Titeln, damit die Quellen den Server nicht ausbremsen
const PAUSE: Duration = Duration::from_millis(300);

/// Titel, die eine Quelle kennt und die noch da sind
const WITH_NUMBER: &str =
    "t.missing_since IS NULL AND (t.tmdb_id IS NOT NULL OR t.imdb_id IS NOT NULL)";

#[derive(sqlx::FromRow)]
struct Row {
    id: i64,
    kind: String,
    tmdb_id: Option<String>,
    imdb_id: Option<String>,
    ratings: Json<BTreeMap<String, f64>>,
    locked: Json<Vec<String>>,
    has_file: bool,
}

/// Code, mit dem der Lauf am Tageslimit von OMDb anhält; die App zeigt dann die Pause
pub const LIMIT: &str = "omdb_limit";

/// Die Werte der Quellen für einen Titel. Ein Fehler, der auch die nächsten Titel träfe
/// (Limit, Schlüssel, Erreichbarkeit), bricht mit seinem Code ab; ein fehlender Eintrag nicht.
async fn fetch(
    state: &AppState,
    keys: &Keys,
    row: &Row,
) -> Result<BTreeMap<String, f64>, &'static str> {
    let missing = |e: &MetaError| matches!(e, MetaError::NoKey | MetaError::NotFound);
    let mut ratings = BTreeMap::new();
    let mut imdb = row.imdb_id.clone();
    if let Some(id) = row.tmdb_id.as_deref() {
        match tmdb::details(state, keys, Kind::of(&row.kind), id).await {
            Ok(found) => {
                ratings.extend(found.ratings);
                imdb = imdb.or(found.imdb_id);
            }
            Err(e) if missing(&e) => {}
            Err(e) => return Err(e.code()),
        }
    }
    if let Some(id) = imdb {
        match omdb::details(state, keys, &id).await {
            Ok(found) => ratings.extend(found.ratings),
            Err(e) if missing(&e) => {}
            Err(MetaError::RateLimited(_)) => return Err(LIMIT),
            Err(e) => return Err(e.code()),
        }
    }
    Ok(ratings)
}

/// Trägt die neuen Werte ein; was die Quellen nicht mehr liefern, bleibt stehen. Ein
/// gesperrtes Feld bleibt, wie es ist. Liegt die eigene Metadaten-Datei neben dem Titel,
/// wird sie mitgeschrieben, sonst brächte ein neues Einlesen die alten Werte zurück.
async fn store(state: &AppState, row: &Row, fresh: BTreeMap<String, f64>) -> sqlx::Result<()> {
    let locked = row.locked.iter().any(|l| l == "ratings");
    let mut ratings = row.ratings.0.clone();
    if !locked {
        ratings.extend(fresh);
    }
    let changed = ratings != row.ratings.0;
    sqlx::query("UPDATE titles SET ratings = ?, ratings_at = ? WHERE id = ?")
        .bind(Json(&ratings))
        .bind(now())
        .bind(row.id)
        .execute(&state.db)
        .await?;
    if changed && row.has_file {
        let _ = crate::sidecar::write(state, row.id).await;
    }
    Ok(())
}

/// Setzt die offene Runde fort oder beginnt eine neue. `progress(done, total)` zählt die
/// ganze Runde, damit nach einer Pause am Limit der Stand stimmt.
pub async fn run(state: &AppState, progress: impl Fn(i64, i64)) -> Result<(), &'static str> {
    const DB: &str = "internal";
    let keys = Keys::load(&state.db).await.map_err(|_| DB)?;
    if keys.tmdb().is_none() && keys.omdb().is_none() {
        return Err(MetaError::NoKey.code());
    }
    let open = setting(&state.db, ROUND_KEY).await.map_err(|_| DB)?;
    let round = match open.and_then(|v| v.parse::<i64>().ok()) {
        Some(round) => round,
        None => {
            let round = now();
            set_setting(&state.db, ROUND_KEY, &round.to_string())
                .await
                .map_err(|_| DB)?;
            round
        }
    };
    let rows: Vec<Row> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "SELECT t.id, t.kind, t.tmdb_id, t.imdb_id, t.ratings, t.locked,
                t.sidecar_mtime IS NOT NULL AS has_file
         FROM titles t
         WHERE {WITH_NUMBER} AND (t.ratings_at IS NULL OR t.ratings_at < ?)
         ORDER BY json_extract(t.ratings, '$.imdb') IS NOT NULL, t.id"
    )))
    .bind(round)
    .fetch_all(&state.db)
    .await
    .map_err(|_| DB)?;
    let total: i64 = sqlx::query_scalar(sqlx::AssertSqlSafe(format!(
        "SELECT COUNT(*) FROM titles t WHERE {WITH_NUMBER}"
    )))
    .fetch_one(&state.db)
    .await
    .map_err(|_| DB)?;
    let mut done = total - rows.len() as i64;
    progress(done, total);
    for row in &rows {
        if crate::routes::tasks::stopping(state, crate::routes::tasks::RATINGS) {
            return Err(crate::routes::tasks::CANCELLED);
        }
        let fresh = fetch(state, &keys, row).await?;
        store(state, row, fresh).await.map_err(|_| DB)?;
        done += 1;
        progress(done, total);
        tokio::time::sleep(PAUSE).await;
    }
    sqlx::query("DELETE FROM settings WHERE key = ?")
        .bind(ROUND_KEY)
        .execute(&state.db)
        .await
        .map_err(|_| DB)?;
    Ok(())
}

/// Setzt eine offene Runde einmal am Tag fort. Von selbst beginnt keine.
pub async fn nightly(state: AppState) {
    let mut last_day = String::new();
    loop {
        tokio::time::sleep(Duration::from_secs(10 * 60)).await;
        let open = setting(&state.db, ROUND_KEY).await.ok().flatten().is_some();
        if let Some((hour, day)) = crate::segments::local_time(&state.db).await
            && open
            && hour == HOUR
            && day != last_day
        {
            last_day = day;
            crate::routes::tasks::start(&state, crate::routes::tasks::RATINGS);
        }
    }
}
