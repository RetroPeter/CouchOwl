//! Musik: Stücke einlesen und zu Alben ordnen. Die Angaben stehen in den Dateien selbst
//! (von Picard oder einem anderen Programm eingetragen); aus dem Netz holt der Server nichts.

use crate::library::ScanReport;
use crate::now;
use crate::probe::{self, AudioTags};
use crate::scan::{self, FoundTrack};
use crate::state::AppState;
use std::collections::HashMap;
use std::path::Path;

/// So viele Dateien liest `ffprobe` gleichzeitig
const PARALLEL: usize = 4;

/// Name ohne Endung, für Stücke ohne Titel in der Datei
fn stem(path: &str) -> &str {
    let name = path.rsplit('/').next().unwrap_or(path);
    name.rsplit_once('.').map_or(name, |(stem, _)| stem)
}

/// Der Ordner `up` Ebenen über der Datei: 1 = Album, 2 = Künstler
fn folder(path: &str, up: usize) -> Option<&str> {
    path.rsplit('/').nth(up).filter(|f| !f.is_empty())
}

/// Künstler und Name des Albums. Fehlt etwas in der Datei, sagen es die Ordner
/// („Künstler/Album/Stück“).
fn album_of(path: &str, tags: &AudioTags) -> (String, String) {
    let artist = tags
        .album_artist
        .clone()
        .or_else(|| tags.artist.clone())
        .or_else(|| folder(path, 2).map(str::to_owned))
        .unwrap_or_else(|| "?".to_owned());
    let album = tags
        .album
        .clone()
        .or_else(|| folder(path, 1).map(str::to_owned))
        .unwrap_or_else(|| "?".to_owned());
    (artist, album)
}

pub async fn scan(
    state: &AppState,
    library: i64,
    root: &Path,
    started: Option<i64>,
) -> Result<ScanReport, &'static str> {
    const DB: &str = "internal";
    let db = &state.db;
    let walk_root = root.to_owned();
    let found = tokio::task::spawn_blocking(move || scan::walk_music(&walk_root))
        .await
        .map_err(|_| DB)?
        .map_err(|_| "library_not_found")?;
    let mut old: HashMap<String, (i64, i64, i64)> = sqlx::query_as::<_, (String, i64, i64, i64)>(
        "SELECT path, id, size, mtime FROM tracks WHERE library_id = ?",
    )
    .bind(library)
    .fetch_all(db)
    .await
    .map_err(|_| DB)?
    .into_iter()
    .map(|(path, id, size, mtime)| (path, (id, size, mtime)))
    .collect();
    // Ein nicht eingehängtes Laufwerk sieht aus wie ein leerer Ordner
    if found.is_empty() && !old.is_empty() {
        return Err("library_empty");
    }
    let ffprobe = probe::available().await;
    let total = found.len() as i64;
    let changed: Vec<FoundTrack> = found
        .into_iter()
        .filter(|track| {
            // Unveränderte Stücke bleiben, wie sie sind
            old.remove(&track.path)
                .is_none_or(|(_, size, mtime)| size != track.size || mtime != track.mtime)
        })
        .collect();

    let mut waiting = changed.into_iter();
    let mut running = tokio::task::JoinSet::new();
    loop {
        while running.len() < PARALLEL
            && let Some(track) = waiting.next()
        {
            let file = root.join(&track.path);
            running.spawn(async move {
                let tags = if ffprobe {
                    probe::tags(&file).await.unwrap_or_default()
                } else {
                    AudioTags::default()
                };
                (track, tags)
            });
        }
        let Some(done) = running.join_next().await else {
            break;
        };
        let (track, tags) = done.map_err(|_| DB)?;
        store(db, library, &track, &tags).await.map_err(|e| {
            tracing::error!("Musik einlesen: {e}");
            DB
        })?;
    }

    let cleanup = async {
        for (id, _, _) in old.into_values() {
            sqlx::query("DELETE FROM tracks WHERE id = ?")
                .bind(id)
                .execute(db)
                .await?;
        }
        sqlx::query(
            "DELETE FROM albums WHERE library_id = ?
             AND id NOT IN (SELECT album_id FROM tracks)",
        )
        .bind(library)
        .execute(db)
        .await?;
        sqlx::query_scalar::<_, i64>("SELECT COUNT(*) FROM albums WHERE library_id = ?")
            .bind(library)
            .fetch_one(db)
            .await
    };
    let albums = cleanup.await.map_err(|_| DB)?;
    if state.transcoder.encoder.is_some() {
        embedded_covers(state, library, root)
            .await
            .map_err(|_| DB)?;
    }
    Ok(ScanReport {
        started,
        titles: albums,
        files: total,
        ffprobe,
        ..Default::default()
    })
}

async fn store(
    db: &sqlx::SqlitePool,
    library: i64,
    track: &FoundTrack,
    tags: &AudioTags,
) -> sqlx::Result<()> {
    let (artist, album) = album_of(&track.path, tags);
    let album_id: i64 = sqlx::query_scalar(
        "INSERT INTO albums (library_id, artist, name, year, cover, added_at)
         VALUES (?, ?, ?, ?, ?, ?)
         ON CONFLICT(library_id, artist, name) DO UPDATE SET
           year = COALESCE(excluded.year, year), cover = COALESCE(excluded.cover, cover)
         RETURNING id",
    )
    .bind(library)
    .bind(&artist)
    .bind(&album)
    .bind(tags.year)
    .bind(&track.cover)
    .bind(now())
    .fetch_one(db)
    .await?;
    sqlx::query(
        "INSERT INTO tracks (library_id, album_id, path, size, mtime, title, artist, disc_no,
                             track_no, duration_s, codec, genre, track_gain, album_gain)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(library_id, path) DO UPDATE SET
           album_id = excluded.album_id, size = excluded.size, mtime = excluded.mtime,
           title = excluded.title, artist = excluded.artist, disc_no = excluded.disc_no,
           track_no = excluded.track_no, duration_s = excluded.duration_s,
           codec = excluded.codec, genre = excluded.genre,
           track_gain = excluded.track_gain, album_gain = excluded.album_gain",
    )
    .bind(library)
    .bind(album_id)
    .bind(&track.path)
    .bind(track.size)
    .bind(track.mtime)
    .bind(tags.title.as_deref().unwrap_or_else(|| stem(&track.path)))
    .bind(tags.artist.as_deref().unwrap_or(&artist))
    .bind(tags.disc_no.unwrap_or(1))
    .bind(tags.track_no)
    .bind(tags.duration_s)
    .bind(&tags.codec)
    .bind(&tags.genre)
    .bind(tags.track_gain)
    .bind(tags.album_gain)
    .execute(db)
    .await?;
    Ok(())
}

/// Alben ohne Bild im Ordner bekommen das Bild, das in ihrem ersten Stück steckt.
/// `ffmpeg` holt es heraus und verkleinert es; ohne Bild im Stück bleibt das Album ohne.
async fn embedded_covers(state: &AppState, library: i64, root: &Path) -> sqlx::Result<()> {
    let albums: Vec<(i64, String)> = sqlx::query_as(
        "SELECT a.id, MIN(t.path) FROM albums a JOIN tracks t ON t.album_id = a.id
         WHERE a.library_id = ? AND a.cover IS NULL AND a.cover_dl IS NULL GROUP BY a.id",
    )
    .bind(library)
    .fetch_all(&state.db)
    .await?;
    let dir = crate::meta::images::dir(state);
    if albums.is_empty() || tokio::fs::create_dir_all(&dir).await.is_err() {
        return Ok(());
    }
    for (album, track) in albums {
        let name = format!("album-{album}.jpg");
        let temp = dir.join(format!("{name}.tmp.jpg"));
        let mut command = tokio::process::Command::new("ffmpeg");
        command
            .args(["-hide_banner", "-loglevel", "error", "-nostdin", "-y", "-i"])
            .arg(root.join(&track))
            .args(["-an", "-map", "0:v:0", "-frames:v", "1"])
            .args(["-vf", "scale='min(1000,iw)':-2", "-q:v", "3"])
            .arg(&temp)
            .stdin(std::process::Stdio::null())
            .stdout(std::process::Stdio::null())
            .stderr(std::process::Stdio::null())
            .kill_on_drop(true);
        let done = tokio::time::timeout(std::time::Duration::from_secs(30), command.status())
            .await
            .is_ok_and(|status| status.is_ok_and(|s| s.success()));
        if done && tokio::fs::rename(&temp, dir.join(&name)).await.is_ok() {
            sqlx::query("UPDATE albums SET cover_dl = ? WHERE id = ?")
                .bind(&name)
                .bind(album)
                .execute(&state.db)
                .await?;
        } else {
            tokio::fs::remove_file(&temp).await.ok();
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn albums_from_tags_or_folders() {
        let path = "Vektor 84/Blaue Stunde/03 Spiegelsee.flac";
        assert_eq!(stem(path), "03 Spiegelsee");
        // Ohne Angaben in der Datei zählen die Ordner
        assert_eq!(
            album_of(path, &AudioTags::default()),
            ("Vektor 84".to_owned(), "Blaue Stunde".to_owned())
        );
        // Sammlungen: Der Künstler des Albums gilt, nicht der des Stücks
        let tags = AudioTags {
            artist: Some("Ida Sand".into()),
            album_artist: Some("Verschiedene".into()),
            album: Some("Sommer 98".into()),
            ..Default::default()
        };
        assert_eq!(
            album_of(path, &tags),
            ("Verschiedene".to_owned(), "Sommer 98".to_owned())
        );
        assert_eq!(
            album_of("lose.mp3", &AudioTags::default()),
            ("?".to_owned(), "?".to_owned())
        );
    }
}
