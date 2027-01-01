//! Die eigene Metadaten-Datei neben den Medien: `couchowl.json` im Ordner eines Titels,
//! bei einem Film ohne eigenen Ordner `<Name>.couchowl.json`. Sie löst die NFO anderer Anbieter
//! ab und enthält alles, was der Server über den Titel weiß, auch die Sperren.

use crate::error::{ApiError, ApiResult};
use crate::state::AppState;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

pub const FILE: &str = "couchowl.json";
const VERSION: u32 = 1;

#[derive(Serialize, Deserialize, Default, Debug, PartialEq)]
#[serde(default)]
pub struct Sidecar {
    /// Fassung des Formats
    pub couchowl: u32,
    pub title: Option<String>,
    pub original_title: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub sort_title: Option<String>,
    pub year: Option<i64>,
    pub plot: Option<String>,
    pub tagline: Option<String>,
    pub age: Option<i64>,
    pub runtime_min: Option<i64>,
    pub premiered: Option<String>,
    pub genres: Vec<String>,
    pub studios: Vec<String>,
    pub ratings: BTreeMap<String, f64>,
    pub trailer: Option<String>,
    pub tmdb_id: Option<String>,
    pub imdb_id: Option<String>,
    pub tvdb_id: Option<String>,
    pub locked: Vec<String>,
    pub people: Vec<SidecarPerson>,
    pub episodes: Vec<SidecarEpisode>,
}

#[derive(Serialize, Deserialize, Debug, PartialEq, sqlx::FromRow)]
pub struct SidecarPerson {
    pub kind: String,
    pub name: String,
    pub role: Option<String>,
    /// Bei Serien: in so vielen Folgen dabei
    #[serde(skip_serializing_if = "Option::is_none", default)]
    pub episodes: Option<i64>,
}

#[derive(Serialize, Deserialize, Debug, PartialEq, sqlx::FromRow)]
pub struct SidecarEpisode {
    pub season: i64,
    pub episode: i64,
    pub name: Option<String>,
    pub plot: Option<String>,
    pub aired: Option<String>,
}

/// Liest eine Metadaten-Datei. Fremdes JSON und neuere Fassungen zählen nicht.
pub fn parse(text: &str) -> Option<Sidecar> {
    serde_json::from_str::<Sidecar>(text)
        .ok()
        .filter(|s| (1..=VERSION).contains(&s.couchowl))
}

/// Wo die Datei eines Titels liegt, ab dem Ordner der Bibliothek. `folder` ist der Ordner
/// des Titels oder, bei einem Film ohne Ordner, die Videodatei.
pub fn path_of(root: &Path, folder: &str) -> String {
    if root.join(folder).is_dir() {
        format!("{folder}/{FILE}")
    } else {
        let stem = folder.rsplit_once('.').map_or(folder, |(stem, _)| stem);
        format!("{stem}.{FILE}")
    }
}

#[derive(sqlx::FromRow)]
struct Row {
    library: String,
    folder: String,
    title: String,
    original_title: Option<String>,
    sort_title: Option<String>,
    year: Option<i64>,
    plot: Option<String>,
    tagline: Option<String>,
    age: Option<i64>,
    runtime_min: Option<i64>,
    premiered: Option<String>,
    genres: sqlx::types::Json<Vec<String>>,
    studios: sqlx::types::Json<Vec<String>>,
    ratings: sqlx::types::Json<BTreeMap<String, f64>>,
    trailer: Option<String>,
    tmdb_id: Option<String>,
    imdb_id: Option<String>,
    tvdb_id: Option<String>,
    locked: sqlx::types::Json<Vec<String>>,
}

/// Schreibt die Datei eines Titels. `false`: Der Medienordner ist nicht beschreibbar
/// (etwa nur lesend eingehängt); die Angaben bleiben dann nur in der Datenbank.
pub async fn write(state: &AppState, title_id: i64) -> ApiResult<bool> {
    let db = &state.db;
    let row: Row = sqlx::query_as(
        "SELECT l.path AS library, t.folder, t.title, t.original_title, t.sort_title, t.year,
                t.plot,
                t.tagline, t.age, t.runtime_min, t.premiered, t.genres, t.studios, t.ratings,
                t.trailer, t.tmdb_id, t.imdb_id, t.tvdb_id, t.locked
         FROM titles t JOIN libraries l ON l.id = t.library_id WHERE t.id = ?",
    )
    .bind(title_id)
    .fetch_optional(db)
    .await?
    .ok_or(ApiError::not_found("not_found"))?;
    let people = sqlx::query_as(
        "SELECT kind, name, role, episodes FROM people WHERE title_id = ? ORDER BY kind, ord",
    )
    .bind(title_id)
    .fetch_all(db)
    .await?;
    let episodes = sqlx::query_as(
        "SELECT season, episode, name, plot, aired FROM episodes
         WHERE title_id = ? AND (name IS NOT NULL OR plot IS NOT NULL OR aired IS NOT NULL)
         ORDER BY season, episode",
    )
    .bind(title_id)
    .fetch_all(db)
    .await?;
    let sidecar = Sidecar {
        couchowl: VERSION,
        title: Some(row.title),
        original_title: row.original_title,
        sort_title: row.sort_title,
        year: row.year,
        plot: row.plot,
        tagline: row.tagline,
        age: row.age,
        runtime_min: row.runtime_min,
        premiered: row.premiered,
        genres: row.genres.0,
        studios: row.studios.0,
        ratings: row.ratings.0,
        trailer: row.trailer,
        tmdb_id: row.tmdb_id,
        imdb_id: row.imdb_id,
        tvdb_id: row.tvdb_id,
        locked: row.locked.0,
        people,
        episodes,
    };
    let root = state.cfg.media_dir.join(row.library);
    let file: PathBuf = root.join(path_of(&root, &row.folder));
    let text = serde_json::to_string_pretty(&sidecar).map_err(|_| ApiError::INTERNAL)?;
    // Erst daneben schreiben, dann umbenennen: nie eine halbe Datei
    let temp = file.with_extension("json.tmp");
    if tokio::fs::write(&temp, text).await.is_err() {
        return Ok(false);
    }
    if tokio::fs::rename(&temp, &file).await.is_err() {
        tokio::fs::remove_file(&temp).await.ok();
        return Ok(false);
    }
    // Der eigene Stand ist bekannt: Das nächste Einlesen muss die Datei nicht übernehmen
    let mtime = tokio::fs::metadata(&file)
        .await
        .ok()
        .and_then(|m| m.modified().ok())
        .and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok())
        .map(|d| d.as_secs() as i64);
    sqlx::query("UPDATE titles SET sidecar_mtime = ? WHERE id = ?")
        .bind(mtime)
        .bind(title_id)
        .execute(db)
        .await?;
    Ok(true)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn foreign_and_newer_files_are_ignored() {
        assert!(parse(r#"{"couchowl":1,"title":"Rostrot","locked":["title"]}"#).is_some());
        // Irgendein JSON im Ordner ist keine Metadaten-Datei
        assert_eq!(parse(r#"{"title":"Rostrot"}"#), None);
        assert_eq!(parse(r#"{"couchowl":99,"title":"Rostrot"}"#), None);
        assert_eq!(parse("kein json"), None);
    }
}
