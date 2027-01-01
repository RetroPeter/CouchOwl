//! Einlesen einer Bibliothek: Ordner durchgehen, Titel und Dateien in die Datenbank
//! übernehmen, NFO anderer Anbieter lesen, technische Daten der Dateien holen.

use crate::error::{ApiError, ApiResult};
use crate::scan::{Found, FoundFile, FoundTitle, LibraryKind};
use crate::sidecar::{self, Sidecar, SidecarEpisode};
use crate::state::AppState;
use crate::{nfo, now, probe, scan};
use serde::{Deserialize, Serialize};
use sqlx::{Sqlite, SqlitePool, Transaction};
use std::collections::HashMap;
use std::path::{Path, PathBuf};

/// So lange bleibt ein nicht mehr gefundener Titel erhalten (Merkliste, Fortschritt).
const KEEP_MISSING_SECS: i64 = 7 * 86_400;
/// So viele übergangene Einträge merkt sich der Server mit Pfad und Grund
const SKIPPED_KEPT: usize = 10_000;

/// Stand des Einlesens, liegt als JSON an der Bibliothek.
#[derive(Debug, Default, Clone, Serialize, Deserialize, PartialEq)]
#[serde(default)]
pub struct ScanReport {
    pub running: bool,
    /// Angestoßen, wartet aber, bis eine andere Bibliothek fertig eingelesen ist
    pub waiting: bool,
    pub started: Option<i64>,
    pub finished: Option<i64>,
    pub titles: i64,
    pub files: i64,
    /// Übergangene Ordner und Dateien; die Liste mit Gründen liefert
    /// `GET /libraries/<id>/skipped`
    pub unrecognized: i64,
    /// Ohne `ffprobe` fehlen Laufzeit, Auflösung, Ton und Untertitel
    pub ffprobe: bool,
    /// `library_not_found`, `library_empty`
    pub error: Option<String>,
}

pub fn kind_of(kind: &str) -> LibraryKind {
    if kind == "shows" {
        LibraryKind::Shows
    } else {
        LibraryKind::Movies
    }
}

async fn save_report(db: &SqlitePool, library: i64, report: &ScanReport) -> ApiResult<()> {
    let json = serde_json::to_string(report).map_err(|_| ApiError::INTERNAL)?;
    sqlx::query("UPDATE libraries SET scan = ? WHERE id = ?")
        .bind(json)
        .bind(library)
        .execute(db)
        .await?;
    Ok(())
}

/// Markiert die Bibliothek als „läuft“. `false`: Es läuft schon ein Einlesen.
pub async fn begin(db: &SqlitePool, library: i64) -> ApiResult<bool> {
    let started = ScanReport {
        running: true,
        waiting: true,
        started: Some(now()),
        ..Default::default()
    };
    let json = serde_json::to_string(&started).map_err(|_| ApiError::INTERNAL)?;
    let changed = sqlx::query(
        "UPDATE libraries SET scan = ?
         WHERE id = ? AND COALESCE(json_extract(scan, '$.running'), 0) = 0",
    )
    .bind(json)
    .bind(library)
    .execute(db)
    .await?
    .rows_affected();
    Ok(changed == 1)
}

/// Bricht das Einlesen von [library] ab, falls es gerade läuft (die Bibliothek wird gelöscht).
pub fn stop(state: &AppState, library: i64) {
    if let Ok(now) = state.scanning.lock()
        && let Some(scan) = now.as_ref().filter(|s| s.library == library)
    {
        scan.abort.abort();
    }
}

/// Wer gerade einliest; die Wartenden zeigen den Namen
pub fn scanning_name(state: &AppState) -> Option<String> {
    state.scanning.lock().ok()?.as_ref().map(|s| s.name.clone())
}

/// Liest die Bibliothek ein; vorher [`begin`] aufrufen. Der Bericht wird immer gespeichert,
/// auch nach einem Fehler, damit „läuft“ nicht stehen bleibt.
pub async fn run(state: &AppState, library: i64) -> ScanReport {
    // Der Reihe nach: Eine angelegte oder angestoßene Bibliothek wartet, bis die vorige fertig ist
    let _turn = state.scans.lock().await;
    let name: String = sqlx::query_scalar("SELECT name FROM libraries WHERE id = ?")
        .bind(library)
        .fetch_optional(&state.db)
        .await
        .ok()
        .flatten()
        .unwrap_or_default();
    tracing::info!("Einlesen beginnt: „{name}“");
    // Jetzt ist sie dran: „wartet“ wird zu „läuft“
    if let Err(e) = sqlx::query(
        "UPDATE libraries SET scan = json_set(scan, '$.waiting', json('false')) WHERE id = ?",
    )
    .bind(library)
    .execute(&state.db)
    .await
    {
        tracing::warn!("Einlesen: Stand „läuft“ nicht gespeichert: {e:?}");
    }
    // Eigene Aufgabe, damit Löschen der Bibliothek das Einlesen abbrechen kann (`stop`)
    let work = tokio::spawn({
        let state = state.clone();
        async move { scan_library(&state, library).await }
    });
    if let Ok(mut now) = state.scanning.lock() {
        *now = Some(crate::state::Scanning {
            library,
            name: name.clone(),
            abort: work.abort_handle(),
        });
    }
    let result = work.await;
    if let Ok(mut now) = state.scanning.lock() {
        *now = None;
    }
    let mut report = match result {
        Ok(Ok(report)) => report,
        Ok(Err(code)) => ScanReport {
            error: Some(code.to_owned()),
            ..Default::default()
        },
        // Abgebrochen, weil die Bibliothek gelöscht wurde
        Err(_) => ScanReport {
            error: Some("library_not_found".to_owned()),
            ..Default::default()
        },
    };
    match &report.error {
        None => tracing::info!(
            "Einlesen fertig: „{name}“, {} Titel, {} Dateien",
            report.titles,
            report.files
        ),
        Some(code) => tracing::warn!("Einlesen abgebrochen: „{name}“ ({code})"),
    }
    // Nach dem Einlesen sind verschwundene Titel gelöscht; ihre Bilder gehen mit
    if report.error.is_none()
        && let Err(e) = crate::meta::images::sweep(state).await
    {
        tracing::warn!("Aufräumen der Bilder: {e:?}");
    }
    report.finished = Some(now());
    // Neue Plakate gleich in den Kachelgrößen bereitlegen; läuft sie schon, reicht das
    crate::routes::tasks::start(state, crate::routes::tasks::THUMBS);
    // Neue Titel abgleichen; läuft er schon, nimmt er sie in einer weiteren Runde mit
    if report.error.is_none() {
        crate::routes::tasks::start(state, crate::routes::tasks::AUTO);
    }
    if let Err(e) = save_report(&state.db, library, &report).await {
        tracing::error!("Bericht des Einlesens nicht gespeichert: {e:?}");
    }
    // Das Einlesen hält kurz die Angaben aller Titel im Speicher; danach wieder frei
    crate::memory::trim();
    report
}

async fn scan_library(state: &AppState, library: i64) -> Result<ScanReport, &'static str> {
    const DB: &str = "internal";
    let db = &state.db;
    let (kind, path, scan): (String, String, String) =
        sqlx::query_as("SELECT kind, path, scan FROM libraries WHERE id = ?")
            .bind(library)
            .fetch_optional(db)
            .await
            .map_err(|_| DB)?
            .ok_or("library_not_found")?;
    let started = serde_json::from_str::<ScanReport>(&scan)
        .ok()
        .and_then(|r| r.started);
    let root = state.cfg.media_dir.join(&path);
    if kind == "music" {
        return crate::music::scan(state, library, &root, started).await;
    }
    let kind = kind_of(&kind);
    let walk_root = root.clone();
    let found = tokio::task::spawn_blocking(move || scan::walk(&walk_root, kind))
        .await
        .map_err(|_| DB)?
        // Ordner weg oder nicht lesbar: nichts anfassen
        .map_err(|_| "library_not_found")?;

    // Auch wenn das Einlesen gleich abbricht, soll zu sehen sein, was übergangen wurde
    let skipped: Vec<_> = found.skipped.iter().take(SKIPPED_KEPT).collect();
    sqlx::query("UPDATE libraries SET skipped = ? WHERE id = ?")
        .bind(sqlx::types::Json(skipped))
        .bind(library)
        .execute(db)
        .await
        .map_err(|_| DB)?;

    // Ein nicht eingehängtes Laufwerk sieht aus wie ein leerer Ordner. Dann bleibt alles,
    // wie es ist, statt die ganze Bibliothek als verschwunden zu führen.
    let known: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM titles WHERE library_id = ?")
        .bind(library)
        .fetch_one(db)
        .await
        .map_err(|_| DB)?;
    if found.titles.is_empty() && known > 0 {
        return Err("library_empty");
    }

    let mut report = ScanReport {
        started,
        titles: found.titles.len() as i64,
        files: found.titles.iter().map(|t| t.files.len() as i64).sum(),
        unrecognized: found.skipped.len() as i64,
        ..Default::default()
    };
    store(db, library, kind, &root, found).await.map_err(|e| {
        tracing::error!("Einlesen: {e:?}");
        DB
    })?;
    report.ffprobe = probe_new_files(db, library, &root).await.map_err(|_| DB)?;
    store_resolution(db, library).await.map_err(|_| DB)?;
    color_titles(db, library, &root).await.map_err(|_| DB)?;
    Ok(report)
}

/// Merkt sich je Titel das größte Bild seiner Dateien, damit die Titelliste es nur abliest.
/// Dateien ändern sich nur beim Einlesen; danach stimmt der Wert wieder.
async fn store_resolution(db: &SqlitePool, library: i64) -> ApiResult<()> {
    sqlx::query(
        "UPDATE titles SET
           video_width = (SELECT MAX(json_extract(f.probe, '$.video.width')) FROM files f
             WHERE f.title_id = titles.id),
           video_height = (SELECT MAX(json_extract(f.probe, '$.video.height')) FROM files f
             WHERE f.title_id = titles.id)
         WHERE library_id = ?",
    )
    .bind(library)
    .execute(db)
    .await?;
    Ok(())
}

async fn store(
    db: &SqlitePool,
    library: i64,
    kind: LibraryKind,
    root: &Path,
    found: Found,
) -> ApiResult<()> {
    // NFO vorab lesen: In der Transaktion soll kein langsames Netzlaufwerk warten
    let mut paths: Vec<&String> = Vec::new();
    for title in &found.titles {
        paths.extend(&title.nfo);
        paths.extend(&title.sidecar);
        paths.extend(title.files.iter().filter_map(|f| f.nfo.as_ref()));
    }
    let mut texts = HashMap::new();
    for path in paths {
        if let Some(read) = read_nfo(root, path).await {
            texts.insert(path.clone(), read);
        }
    }

    // Gleich als Schreiber anmelden: Eine Transaktion, die erst liest und dann schreibt,
    // scheitert sofort, sobald währenddessen jemand anderes schreibt (Anmeldung, zweites
    // Einlesen). So wartet sie stattdessen, bis sie dran ist.
    let mut tx = db.begin_with("BEGIN IMMEDIATE").await?;
    let mut old: HashMap<String, i64> =
        sqlx::query_as::<_, (String, i64)>("SELECT path, id FROM files WHERE library_id = ?")
            .bind(library)
            .fetch_all(&mut *tx)
            .await?
            .into_iter()
            .collect();
    let mut old_extras: HashMap<String, i64> =
        sqlx::query_as::<_, (String, i64)>("SELECT path, id FROM extras WHERE library_id = ?")
            .bind(library)
            .fetch_all(&mut *tx)
            .await?
            .into_iter()
            .collect();
    for title in &found.titles {
        let (title_id, own_episodes) = store_title(&mut tx, library, kind, title, &texts).await?;
        store_season_art(&mut tx, title_id, &title.seasons).await?;
        for extra in &title.extras {
            old_extras.remove(&extra.path);
            sqlx::query(
                "INSERT INTO extras (library_id, title_id, path, kind, name, size)
                 VALUES (?, ?, ?, ?, ?, ?)
                 ON CONFLICT(library_id, path) DO UPDATE SET title_id = excluded.title_id,
                   kind = excluded.kind, name = excluded.name, size = excluded.size",
            )
            .bind(library)
            .bind(title_id)
            .bind(&extra.path)
            .bind(extra.kind)
            .bind(&extra.name)
            .bind(extra.size)
            .execute(&mut *tx)
            .await?;
        }
        for file in &title.files {
            let episode_id = match file.episode {
                Some(numbers) => {
                    Some(store_episode(&mut tx, title_id, numbers, file, &texts).await?)
                }
                None => None,
            };
            old.remove(&file.path);
            // Geänderte Datei: technische Daten neu lesen
            sqlx::query(
                "INSERT INTO files (library_id, title_id, episode_id, path, size, mtime)
                 VALUES (?, ?, ?, ?, ?, ?)
                 ON CONFLICT(library_id, path) DO UPDATE SET
                   title_id = excluded.title_id, episode_id = excluded.episode_id,
                   probe = CASE WHEN size = excluded.size AND mtime = excluded.mtime
                                THEN probe END,
                   size = excluded.size, mtime = excluded.mtime",
            )
            .bind(library)
            .bind(title_id)
            .bind(episode_id)
            .bind(&file.path)
            .bind(file.size)
            .bind(file.mtime)
            .execute(&mut *tx)
            .await?;
        }
        // Die eigene Datei kennt auch die Folgen; sie gilt vor deren NFO
        for e in own_episodes {
            sqlx::query(
                "UPDATE episodes SET name = COALESCE(?, name), plot = COALESCE(?, plot),
                   aired = COALESCE(?, aired) WHERE title_id = ? AND season = ? AND episode = ?",
            )
            .bind(e.name)
            .bind(e.plot)
            .bind(e.aired)
            .bind(title_id)
            .bind(e.season)
            .bind(e.episode)
            .execute(&mut *tx)
            .await?;
        }
    }
    for id in old_extras.into_values() {
        sqlx::query("DELETE FROM extras WHERE id = ?")
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }
    for id in old.into_values() {
        sqlx::query("DELETE FROM files WHERE id = ?")
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }
    sqlx::query(
        "DELETE FROM episodes WHERE id NOT IN (SELECT episode_id FROM files WHERE episode_id IS NOT NULL)
         AND title_id IN (SELECT id FROM titles WHERE library_id = ?)",
    )
    .bind(library)
    .execute(&mut *tx)
    .await?;
    // Titel ohne Dateien: erst merken, nach der Wartezeit löschen
    sqlx::query(
        "UPDATE titles SET missing_since = COALESCE(missing_since, ?)
         WHERE library_id = ? AND id NOT IN (SELECT title_id FROM files)",
    )
    .bind(now())
    .bind(library)
    .execute(&mut *tx)
    .await?;
    sqlx::query("DELETE FROM titles WHERE library_id = ? AND missing_since < ?")
        .bind(library)
        .bind(now() - KEEP_MISSING_SECS)
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;
    Ok(())
}

/// Inhalt und Änderungszeit einer NFO. Übergroße Dateien sind keine NFO.
async fn read_nfo(root: &Path, path: &str) -> Option<(i64, String)> {
    const MAX_BYTES: u64 = 2 * 1024 * 1024;
    let full = root.join(path);
    let meta = tokio::fs::metadata(&full).await.ok()?;
    if meta.len() > MAX_BYTES {
        return None;
    }
    let mtime = meta
        .modified()
        .ok()?
        .duration_since(std::time::UNIX_EPOCH)
        .ok()?
        .as_secs();
    let bytes = tokio::fs::read(&full).await.ok()?;
    Some((mtime as i64, String::from_utf8_lossy(&bytes).into_owned()))
}

type NfoTexts = HashMap<String, (i64, String)>;

/// Die NFO, falls sie sich seit dem letzten Übernehmen geändert hat.
fn changed_nfo(
    texts: &NfoTexts,
    path: Option<&String>,
    known_mtime: Option<i64>,
    kind: nfo::Kind,
) -> Option<(i64, nfo::Nfo)> {
    let (mtime, text) = texts.get(path?)?;
    if known_mtime == Some(*mtime) {
        return None;
    }
    Some((*mtime, nfo::parse(text, kind)?))
}

async fn store_title(
    tx: &mut Transaction<'_, Sqlite>,
    library: i64,
    kind: LibraryKind,
    title: &FoundTitle,
    texts: &NfoTexts,
) -> ApiResult<(i64, Vec<SidecarEpisode>)> {
    let (kind_name, nfo_kind) = match kind {
        LibraryKind::Movies => ("movie", nfo::Kind::Movie),
        LibraryKind::Shows => ("show", nfo::Kind::Show),
    };
    // Schon bekannt: Name und Jahr bleiben (sie können aus NFO oder Abgleich stammen),
    // Bilder folgen der Platte, eine ID im Ordnernamen hat Vorrang.
    type Known = (
        i64,
        Option<i64>,
        Option<i64>,
        sqlx::types::Json<Vec<String>>,
    );
    let (id, nfo_mtime, sidecar_mtime, locked): Known = sqlx::query_as(
        "INSERT INTO titles (library_id, kind, folder, title, year, tmdb_id, imdb_id, tvdb_id,
                             poster, backdrop, logo, added_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(library_id, folder) DO UPDATE SET
           poster = excluded.poster, backdrop = excluded.backdrop, logo = excluded.logo,
           missing_since = NULL,
           tmdb_id = COALESCE(excluded.tmdb_id, tmdb_id),
           imdb_id = COALESCE(excluded.imdb_id, imdb_id),
           tvdb_id = COALESCE(excluded.tvdb_id, tvdb_id)
         RETURNING id, nfo_mtime, sidecar_mtime, locked",
    )
    .bind(library)
    .bind(kind_name)
    .bind(&title.folder)
    .bind(&title.name)
    .bind(title.year)
    .bind(&title.tmdb_id)
    .bind(&title.imdb_id)
    .bind(&title.tvdb_id)
    .bind(&title.poster)
    .bind(&title.backdrop)
    .bind(&title.logo)
    .bind(now())
    .fetch_one(&mut **tx)
    .await?;
    // Die eigene Datei gilt ganz und vor der NFO
    if let Some((mtime, text)) = title.sidecar.as_ref().and_then(|p| texts.get(p))
        && sidecar_mtime != Some(*mtime)
        && let Some(own) = sidecar::parse(text)
    {
        return Ok((id, apply_sidecar(tx, id, own, *mtime).await?));
    }
    if title.sidecar.is_some() && sidecar_mtime.is_some() {
        return Ok((id, Vec::new()));
    }
    if let Some((mtime, mut n)) = changed_nfo(texts, title.nfo.as_ref(), nfo_mtime, nfo_kind) {
        // Alte NFO-Dateien tragen den Ordnernamen samt „(Jahr)“ als Titel
        if let Some(title) = n.title.take() {
            let (clean, year) = crate::meta::auto::split_year(&title);
            n.title = Some(clean);
            n.year = n.year.or(year);
        }
        // Von Hand gesperrte Felder ändert auch eine neue NFO nicht
        let is_locked = |field: &str| locked.iter().any(|l| l == field);
        if is_locked("title") {
            n.title = None;
        }
        if is_locked("original_title") {
            n.original_title = None;
        }
        if is_locked("sort_title") {
            n.sort_title = None;
        }
        if is_locked("year") {
            n.year = None;
        }
        if is_locked("plot") {
            n.plot = None;
        }
        if is_locked("tagline") {
            n.tagline = None;
        }
        if is_locked("age") {
            n.age = None;
        }
        if is_locked("runtime_min") {
            n.runtime_min = None;
        }
        if is_locked("premiered") {
            n.premiered = None;
        }
        if is_locked("genres") {
            n.genres.clear();
        }
        if is_locked("ratings") {
            n.rating = None;
        }
        let genres =
            (!n.genres.is_empty()).then(|| serde_json::to_string(&n.genres).unwrap_or_default());
        sqlx::query(
            "UPDATE titles SET
               title = COALESCE(?, title), original_title = COALESCE(?, original_title),
               sort_title = COALESCE(?, sort_title), year = COALESCE(?, year), plot = COALESCE(?, plot),
               tagline = COALESCE(?, tagline), age = COALESCE(?, age),
               runtime_min = COALESCE(?, runtime_min), rating = COALESCE(?, rating),
               premiered = COALESCE(?, premiered), genres = COALESCE(?, genres),
               tmdb_id = COALESCE(?, ?, tmdb_id), imdb_id = COALESCE(?, ?, imdb_id),
               tvdb_id = COALESCE(?, ?, tvdb_id), nfo_mtime = ?
             WHERE id = ?",
        )
        .bind(n.title)
        .bind(n.original_title)
        .bind(n.sort_title)
        .bind(n.year)
        .bind(n.plot)
        .bind(n.tagline)
        .bind(n.age)
        .bind(n.runtime_min)
        .bind(n.rating)
        .bind(n.premiered)
        .bind(genres)
        .bind(&title.tmdb_id)
        .bind(n.tmdb_id)
        .bind(&title.imdb_id)
        .bind(n.imdb_id)
        .bind(&title.tvdb_id)
        .bind(n.tvdb_id)
        .bind(mtime)
        .bind(id)
        .execute(&mut **tx)
        .await?;
    }
    Ok((id, Vec::new()))
}

/// Übernimmt die eigene Metadaten-Datei ganz und liefert ihre Folgen zurück.
async fn apply_sidecar(
    tx: &mut Transaction<'_, Sqlite>,
    id: i64,
    own: Sidecar,
    mtime: i64,
) -> ApiResult<Vec<SidecarEpisode>> {
    sqlx::query(
        "UPDATE titles SET title = COALESCE(?, title), original_title = ?, sort_title = ?,
           year = ?, plot = ?,
           tagline = ?, age = ?, runtime_min = ?, premiered = ?, genres = ?, studios = ?,
           ratings = ?, rating = COALESCE(?, rating), trailer = ?,
           tmdb_id = COALESCE(?, tmdb_id), imdb_id = COALESCE(?, imdb_id),
           tvdb_id = COALESCE(?, tvdb_id), locked = ?, sidecar_mtime = ?
         WHERE id = ?",
    )
    .bind(own.title.filter(|t| !t.trim().is_empty()))
    .bind(own.original_title)
    .bind(own.sort_title)
    .bind(own.year)
    .bind(own.plot)
    .bind(own.tagline)
    .bind(own.age)
    .bind(own.runtime_min)
    .bind(own.premiered)
    .bind(sqlx::types::Json(own.genres))
    .bind(sqlx::types::Json(own.studios))
    .bind(sqlx::types::Json(&own.ratings))
    .bind(
        own.ratings
            .get("tmdb")
            .or_else(|| own.ratings.get("imdb"))
            .copied(),
    )
    .bind(own.trailer)
    .bind(own.tmdb_id)
    .bind(own.imdb_id)
    .bind(own.tvdb_id)
    .bind(sqlx::types::Json(own.locked))
    .bind(mtime)
    .bind(id)
    .execute(&mut **tx)
    .await?;
    // Kennt die Datenbank die Besetzung schon, bleibt sie samt ihren Bildern
    let known: bool = sqlx::query_scalar("SELECT EXISTS (SELECT 1 FROM people WHERE title_id = ?)")
        .bind(id)
        .fetch_one(&mut **tx)
        .await?;
    if !known {
        let mut order = HashMap::<String, i64>::new();
        for person in own.people {
            let ord = order.entry(person.kind.clone()).or_default();
            sqlx::query(
                "INSERT INTO people (title_id, kind, ord, name, role, episodes)
                 VALUES (?, ?, ?, ?, ?, ?)",
            )
            .bind(id)
            .bind(&person.kind)
            .bind(*ord)
            .bind(&person.name)
            .bind(&person.role)
            .bind(person.episodes)
            .execute(&mut **tx)
            .await?;
            *ord += 1;
        }
    }
    Ok(own.episodes)
}

/// Die Bilder der Staffeln folgen der Platte; geholte und gewählte bleiben stehen.
async fn store_season_art(
    tx: &mut Transaction<'_, Sqlite>,
    title_id: i64,
    seasons: &[(i64, String)],
) -> ApiResult<()> {
    sqlx::query("UPDATE season_art SET local = NULL WHERE title_id = ?")
        .bind(title_id)
        .execute(&mut **tx)
        .await?;
    for (season, path) in seasons {
        sqlx::query(
            "INSERT INTO season_art (title_id, season, local) VALUES (?, ?, ?)
             ON CONFLICT (title_id, season) DO UPDATE SET local = excluded.local",
        )
        .bind(title_id)
        .bind(season)
        .bind(path)
        .execute(&mut **tx)
        .await?;
    }
    sqlx::query("DELETE FROM season_art WHERE title_id = ? AND local IS NULL AND cover_dl IS NULL")
        .bind(title_id)
        .execute(&mut **tx)
        .await?;
    Ok(())
}

async fn store_episode(
    tx: &mut Transaction<'_, Sqlite>,
    title_id: i64,
    (season, episode): (i64, i64),
    file: &FoundFile,
    texts: &NfoTexts,
) -> ApiResult<i64> {
    let (id, nfo_mtime): (i64, Option<i64>) = sqlx::query_as(
        "INSERT INTO episodes (title_id, season, episode, thumb) VALUES (?, ?, ?, ?)
         ON CONFLICT(title_id, season, episode) DO UPDATE SET thumb = excluded.thumb
         RETURNING id, nfo_mtime",
    )
    .bind(title_id)
    .bind(season)
    .bind(episode)
    .bind(&file.thumb)
    .fetch_one(&mut **tx)
    .await?;
    if let Some((mtime, n)) = changed_nfo(texts, file.nfo.as_ref(), nfo_mtime, nfo::Kind::Episode) {
        sqlx::query(
            "UPDATE episodes SET name = COALESCE(?, name), plot = COALESCE(?, plot),
               aired = COALESCE(?, aired), nfo_mtime = ? WHERE id = ?",
        )
        .bind(n.title)
        .bind(n.plot)
        .bind(n.premiered)
        .bind(mtime)
        .bind(id)
        .execute(&mut **tx)
        .await?;
    }
    Ok(id)
}

/// Holt die technischen Daten aller Dateien, die noch keine haben. `false`: kein `ffprobe`.
async fn probe_new_files(db: &SqlitePool, library: i64, root: &Path) -> ApiResult<bool> {
    if !probe::available().await {
        return Ok(false);
    }
    let files: Vec<(i64, String)> =
        sqlx::query_as("SELECT id, path FROM files WHERE library_id = ? AND probe IS NULL")
            .bind(library)
            .fetch_all(db)
            .await?;
    for (id, path) in files {
        // Unlesbare Datei: leere Angaben, damit nicht jedes Einlesen es wieder versucht.
        // Ändert sich die Datei, wird sie neu gelesen.
        let info = probe::run(&root.join(path)).await.unwrap_or_default();
        sqlx::query("UPDATE files SET probe = ? WHERE id = ?")
            .bind(serde_json::to_string(&info).map_err(|_| ApiError::INTERNAL)?)
            .bind(id)
            .execute(db)
            .await?;
    }
    Ok(true)
}

/// Bestimmt die Farbe jedes Titels aus seinem Plakat, sonst aus dem Hintergrundbild.
/// Gerechnet wird nur, wenn das Bild neu ist oder sich geändert hat.
async fn color_titles(db: &SqlitePool, library: i64, root: &Path) -> ApiResult<()> {
    let titles: Vec<(i64, String, Option<i64>)> = sqlx::query_as(
        "SELECT id, COALESCE(poster, backdrop), color_mtime FROM titles
         WHERE library_id = ? AND COALESCE(poster, backdrop) IS NOT NULL",
    )
    .bind(library)
    .fetch_all(db)
    .await?;
    for (id, image, known) in titles {
        let file = root.join(image);
        let Some(mtime) = tokio::fs::metadata(&file)
            .await
            .ok()
            .and_then(|m| m.modified().ok())
            .and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok())
            .map(|d| d.as_secs() as i64)
        else {
            continue;
        };
        if known == Some(mtime) {
            continue;
        }
        // Bilder entpacken ist Rechenarbeit und gehört nicht auf die Fäden der Anfragen
        let color = tokio::task::spawn_blocking(move || crate::color::of_image(&file))
            .await
            .map_err(|_| ApiError::INTERNAL)?;
        sqlx::query("UPDATE titles SET color = ?, color_mtime = ? WHERE id = ?")
            .bind(color)
            .bind(mtime)
            .bind(id)
            .execute(db)
            .await?;
    }
    Ok(())
}

/// Ordner einer Bibliothek unterhalb des Medienordners; `None`, wenn `path` hinausführt
/// oder kein Ordner ist.
pub fn resolve(media_dir: &Path, path: &str) -> Option<PathBuf> {
    let media = media_dir.canonicalize().ok()?;
    let full = media.join(path.trim_matches('/')).canonicalize().ok()?;
    (full.starts_with(&media) && full.is_dir()).then_some(full)
}
