//! Musik: Stücke einlesen und zu Alben ordnen. Die Angaben stehen in den Dateien selbst
//! (von Picard oder einem anderen Programm eingetragen); was aus dem Netz kommt, steht in
//! eigenen Spalten (`meta::album`) und bleibt beim Einlesen unberührt.

use crate::library::ScanReport;
use crate::now;
use crate::probe::{self, AudioTags};
use crate::scan::{self, FoundTrack};
use crate::state::AppState;
use regex::Regex;
use std::collections::{HashMap, HashSet};
use std::path::Path;
use std::sync::LazyLock;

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

/// Der Pfad des Ordners, in dem die Datei liegt („“ für die Wurzel)
fn parent(path: &str) -> &str {
    path.rsplit_once('/').map_or("", |(dir, _)| dir)
}

/// „Atlantis - Bald ist Weihnacht (2007)“ → Künstler, Album, Jahr. Nur mit Jahr am Ende,
/// damit „Holz - Weihnachtslied - Single“ ein Albumname bleibt.
fn artist_album_year(name: &str) -> Option<(String, String, i64)> {
    static PATTERN: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"^(.+?) - (.+) \((\d{4})\)$").expect("Muster"));
    let c = PATTERN.captures(name.trim())?;
    Some((
        c[1].trim().to_owned(),
        c[2].trim().to_owned(),
        c[3].parse().ok()?,
    ))
}

/// „Have a Fun Christmas (2004)“ → Name und Jahr
fn album_year(name: &str) -> (String, Option<i64>) {
    static PATTERN: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"^(.+?) \((\d{4})\)$").expect("Muster"));
    match PATTERN.captures(name.trim()) {
        Some(c) => (c[1].trim().to_owned(), c[2].parse().ok()),
        None => (name.trim().to_owned(), None),
    }
}

/// Sammelordner wie „Weihnachten“: Mindestens die Hälfte der Alben darin heißt
/// „Künstler - Album (Jahr)“. Ihr Name ist kein Künstler.
fn collections<'a>(paths: impl Iterator<Item = &'a str>) -> HashSet<String> {
    let mut albums: HashMap<&str, HashSet<&str>> = HashMap::new();
    for path in paths {
        let album = parent(path);
        if let Some((above, name)) = album.rsplit_once('/') {
            albums.entry(above).or_default().insert(name);
        } else if !album.is_empty() {
            albums.entry("").or_default().insert(album);
        }
    }
    albums
        .into_iter()
        .filter(|(_, names)| {
            let named = names
                .iter()
                .filter(|n| artist_album_year(n).is_some())
                .count();
            names.len() >= 2 && named * 2 >= names.len()
        })
        .map(|(folder, _)| folder.to_owned())
        .collect()
}

/// Wem ein Album gehört und wie es heißt
#[derive(Debug, PartialEq)]
struct AlbumKey {
    artist: String,
    name: String,
    year: Option<i64>,
    /// Der Künstler des Albums steht in der Datei; sonst fasst [`merge_folders`] zusammen
    own: bool,
}

/// Künstler und Name des Albums. Die Angaben in der Datei gelten zuerst; was fehlt, sagen
/// die Ordner: „Künstler - Album (Jahr)“, sonst „Künstler/Album/Stück“. Der Name eines
/// Sammelordners ist dabei kein Künstler.
fn album_of(
    path: &str,
    tags: &AudioTags,
    collections: &HashSet<String>,
    various: &str,
) -> AlbumKey {
    let album_folder = folder(path, 1);
    let parsed = album_folder.and_then(artist_album_year);
    let in_collection = album_folder.is_some() && collections.contains(parent(parent(path)));
    let own = tags.album_artist.is_some() || tags.compilation;
    let artist = tags
        .album_artist
        .clone()
        .or_else(|| tags.compilation.then(|| various.to_owned()))
        .or_else(|| tags.artist.clone())
        .or_else(|| parsed.as_ref().map(|(a, _, _)| a.clone()))
        .or_else(|| in_collection.then(|| various.to_owned()))
        .or_else(|| folder(path, 2).map(str::to_owned))
        .unwrap_or_else(|| "?".to_owned());
    let (folder_name, folder_year) = match (&parsed, album_folder) {
        (Some((_, album, year)), _) => (Some(album.clone()), Some(*year)),
        (None, Some(name)) => {
            let (name, year) = album_year(name);
            (Some(name), year)
        }
        (None, None) => (None, None),
    };
    AlbumKey {
        artist,
        name: tags
            .album
            .clone()
            .or(folder_name)
            .unwrap_or_else(|| "?".to_owned()),
        year: tags.year.or(folder_year),
        own,
    }
}

/// Der Hauptkünstler: „Kollegah feat. Farid Bang“ → „kollegah“
fn primary(artist: &str) -> String {
    let lower = artist.to_lowercase();
    let cut = [" feat. ", " feat ", " ft. ", " featuring "]
        .iter()
        .filter_map(|s| lower.find(s))
        .min()
        .unwrap_or(lower.len());
    lower[..cut].trim().to_owned()
}

/// Stücke ohne Albumkünstler in der Datei, die im selben Ordner unter demselben Albumnamen
/// liegen, werden ein Album: mit verschiedenen Interpreten ein Sampler, sonst das Album des
/// gemeinsamen Hauptkünstlers.
async fn merge_folders(db: &sqlx::SqlitePool, library: i64, various: &str) -> sqlx::Result<()> {
    type Row = (
        i64,
        String,
        i64,
        String,
        String,
        Option<i64>,
        Option<String>,
        i64,
    );
    let rows: Vec<Row> = sqlx::query_as(
        "SELECT t.id, t.path, a.id, a.artist, a.name, a.year, a.cover, a.added_at FROM tracks t
         JOIN albums a ON a.id = t.album_id
         WHERE t.library_id = ? AND t.own_album_artist = 0",
    )
    .bind(library)
    .fetch_all(db)
    .await?;
    let mut groups: HashMap<(&str, &str), Vec<&Row>> = HashMap::new();
    for row in &rows {
        groups
            .entry((parent(&row.1), &row.4))
            .or_default()
            .push(row);
    }
    for ((_, name), tracks) in groups {
        let artists: HashSet<&str> = tracks.iter().map(|r| r.3.as_str()).collect();
        if artists.len() < 2 {
            continue;
        }
        let primaries: HashSet<String> = artists.iter().map(|a| primary(a)).collect();
        let target = if primaries.len() == 1 {
            // Alle vom selben Künstler, nur mit Gästen: der kürzeste Name ist der ohne Gast
            artists
                .iter()
                .min_by_key(|a| a.len())
                .map_or(various, |a| a)
                .to_owned()
        } else {
            various.to_owned()
        };
        let year = tracks.iter().find_map(|r| r.5);
        let cover = tracks.iter().find_map(|r| r.6.clone());
        // Das Album ist nicht neu, nur anders zusammengefasst
        let added = tracks.iter().map(|r| r.7).min().unwrap_or_else(now);
        let album: i64 = sqlx::query_scalar(
            "INSERT INTO albums (library_id, artist, name, year, cover, added_at)
             VALUES (?, ?, ?, ?, ?, ?)
             ON CONFLICT(library_id, artist, name) DO UPDATE SET
               year = COALESCE(year, excluded.year), cover = COALESCE(cover, excluded.cover),
               added_at = MIN(added_at, excluded.added_at)
             RETURNING id",
        )
        .bind(library)
        .bind(&target)
        .bind(name)
        .bind(year)
        .bind(&cover)
        .bind(added)
        .fetch_one(db)
        .await?;
        for row in tracks {
            sqlx::query("UPDATE tracks SET album_id = ? WHERE id = ?")
                .bind(album)
                .bind(row.0)
                .execute(db)
                .await?;
        }
    }
    Ok(())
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
    let collections = collections(found.iter().map(|t| t.path.as_str()));
    let various = match crate::meta::Keys::load(db).await.map_err(|_| DB)?.code() {
        "de" => "Verschiedene Interpreten",
        _ => "Various Artists",
    };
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
        let key = album_of(&track.path, &tags, &collections, various);
        store(db, library, &track, &tags, &key).await.map_err(|e| {
            tracing::error!("Musik einlesen: {e}");
            DB
        })?;
    }

    let cleanup = async {
        merge_folders(db, library, various).await?;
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
    key: &AlbumKey,
) -> sqlx::Result<()> {
    let AlbumKey {
        artist,
        name: album,
        year,
        own,
    } = key;
    let album_id: i64 = sqlx::query_scalar(
        "INSERT INTO albums (library_id, artist, name, year, cover, added_at, mbid, artist_mbid)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(library_id, artist, name) DO UPDATE SET
           year = COALESCE(excluded.year, year), cover = COALESCE(excluded.cover, cover),
           mbid = COALESCE(mbid, excluded.mbid),
           artist_mbid = COALESCE(artist_mbid, excluded.artist_mbid)
         RETURNING id",
    )
    .bind(library)
    .bind(artist)
    .bind(album)
    .bind(year)
    .bind(&track.cover)
    .bind(now())
    .bind(&tags.mb_album)
    .bind(&tags.mb_album_artist)
    .fetch_one(db)
    .await?;
    sqlx::query(
        "INSERT INTO tracks (library_id, album_id, path, size, mtime, title, artist, disc_no,
                             track_no, duration_s, codec, genre, track_gain, album_gain,
                             own_album_artist)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(library_id, path) DO UPDATE SET
           album_id = excluded.album_id, size = excluded.size, mtime = excluded.mtime,
           title = COALESCE(tracks.title_web, excluded.title), artist = excluded.artist,
           disc_no = excluded.disc_no,
           track_no = excluded.track_no, duration_s = excluded.duration_s,
           codec = excluded.codec, genre = excluded.genre,
           track_gain = excluded.track_gain, album_gain = excluded.album_gain,
           own_album_artist = excluded.own_album_artist",
    )
    .bind(library)
    .bind(album_id)
    .bind(&track.path)
    .bind(track.size)
    .bind(track.mtime)
    .bind(tags.title.as_deref().unwrap_or_else(|| stem(&track.path)))
    .bind(tags.artist.as_deref().unwrap_or(artist))
    .bind(tags.disc_no.unwrap_or(1))
    .bind(tags.track_no)
    .bind(tags.duration_s)
    .bind(&tags.codec)
    .bind(&tags.genre)
    .bind(tags.track_gain)
    .bind(tags.album_gain)
    .bind(own)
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
            crate::media_images::sync(state, crate::media_images::Only::Album(album)).await;
        } else {
            tokio::fs::remove_file(&temp).await.ok();
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn key(artist: &str, name: &str, year: Option<i64>, own: bool) -> AlbumKey {
        AlbumKey {
            artist: artist.into(),
            name: name.into(),
            year,
            own,
        }
    }

    #[test]
    fn albums_from_tags_or_folders() {
        let none = HashSet::new();
        let va = "Verschiedene Interpreten";
        let path = "Vektor 84/Blaue Stunde/03 Spiegelsee.flac";
        assert_eq!(stem(path), "03 Spiegelsee");
        // Ohne Angaben in der Datei zählen die Ordner
        assert_eq!(
            album_of(path, &AudioTags::default(), &none, va),
            key("Vektor 84", "Blaue Stunde", None, false)
        );
        // Sammlungen: Der Künstler des Albums gilt, nicht der des Stücks
        let tags = AudioTags {
            artist: Some("Ida Sand".into()),
            album_artist: Some("Verschiedene".into()),
            album: Some("Sommer 98".into()),
            ..Default::default()
        };
        assert_eq!(
            album_of(path, &tags, &none, va),
            key("Verschiedene", "Sommer 98", None, true)
        );
        // Sampler-Kennzeichen ohne Albumkünstler
        let tags = AudioTags {
            artist: Some("Ida Sand".into()),
            album: Some("Sommer 98".into()),
            compilation: true,
            ..Default::default()
        };
        assert_eq!(
            album_of(path, &tags, &none, va),
            key(va, "Sommer 98", None, true)
        );
        assert_eq!(
            album_of("lose.mp3", &AudioTags::default(), &none, va),
            key("?", "?", None, false)
        );
    }

    #[test]
    fn folder_names_and_collections() {
        let va = "Verschiedene Interpreten";
        let paths = [
            "Weihnachten/Atlantis - Bald ist Weihnacht (2007)/01.mp3",
            "Weihnachten/Amy Grant - A Christmas To Remember (1999)/01.mp3",
            "Weihnachten/Have a Fun Christmas (2004)/01.mp3",
            "Diskographien/257ers/Alpaka/01.mp3",
            "Diskographien/257ers/Holz - Weihnachtslied - Single/01.mp3",
        ];
        let found = collections(paths.iter().copied());
        assert!(found.contains("Weihnachten"));
        assert!(!found.contains("Diskographien/257ers"));
        let empty = AudioTags::default();
        // „Künstler - Album (Jahr)“
        assert_eq!(
            album_of(paths[0], &empty, &found, va),
            key("Atlantis", "Bald ist Weihnacht", Some(2007), false)
        );
        // Im Sammelordner ohne Künstler im Namen: kein Künstler „Weihnachten“
        assert_eq!(
            album_of(paths[2], &empty, &found, va),
            key(va, "Have a Fun Christmas", Some(2004), false)
        );
        // Diskografie: Künstlerordner, „- Single“ bleibt Teil des Namens
        assert_eq!(
            album_of(paths[4], &empty, &found, va),
            key("257ers", "Holz - Weihnachtslied - Single", None, false)
        );
        // Angaben in der Datei gehen vor
        let tags = AudioTags {
            artist: Some("Atlantis".into()),
            album: Some("Bald ist Weihnacht".into()),
            year: Some(2008),
            ..Default::default()
        };
        assert_eq!(
            album_of(paths[0], &tags, &found, va),
            key("Atlantis", "Bald ist Weihnacht", Some(2008), false)
        );
        assert_eq!(primary("Kollegah feat. Farid Bang"), "kollegah");
        assert_eq!(primary("Liane & Reiner Kirsten"), "liane & reiner kirsten");
    }

    #[tokio::test]
    async fn compilations_become_one_album() {
        let db = sqlx::sqlite::SqlitePoolOptions::new()
            .max_connections(1)
            .connect("sqlite::memory:")
            .await
            .unwrap();
        sqlx::migrate!().run(&db).await.unwrap();
        sqlx::query("INSERT INTO libraries (id, name, kind, path, created_at) VALUES (1, 'M', 'music', 'M', 0)")
            .execute(&db)
            .await
            .unwrap();
        let tracks = [
            ("Sampler/01.mp3", "Vilsbiburger Stubenmusi", "Volksmusik"),
            ("Sampler/02.mp3", "Allgäuer Harfenduo", "Volksmusik"),
            ("Kollegah/Album/01.mp3", "Kollegah", "Album"),
            (
                "Kollegah/Album/02.mp3",
                "Kollegah feat. Farid Bang",
                "Album",
            ),
            ("Solo/01.mp3", "Ida Sand", "Solo"),
        ];
        for (i, (path, artist, album)) in tracks.iter().enumerate() {
            let album_id: i64 = sqlx::query_scalar(
                "INSERT INTO albums (library_id, artist, name, added_at) VALUES (1, ?, ?, 0)
                 ON CONFLICT(library_id, artist, name) DO UPDATE SET name = excluded.name
                 RETURNING id",
            )
            .bind(artist)
            .bind(album)
            .fetch_one(&db)
            .await
            .unwrap();
            sqlx::query(
                "INSERT INTO tracks (library_id, album_id, path, size, mtime, title, artist)
                 VALUES (1, ?, ?, 1, 1, ?, ?)",
            )
            .bind(album_id)
            .bind(path)
            .bind(format!("Stück {i}"))
            .bind(artist)
            .execute(&db)
            .await
            .unwrap();
        }
        merge_folders(&db, 1, "Verschiedene Interpreten")
            .await
            .unwrap();
        let albums: Vec<(String, String, i64)> = sqlx::query_as(
            "SELECT a.artist, a.name, COUNT(*) FROM tracks t JOIN albums a ON a.id = t.album_id
             GROUP BY a.id ORDER BY a.name, a.artist",
        )
        .fetch_all(&db)
        .await
        .unwrap();
        assert_eq!(
            albums,
            vec![
                ("Kollegah".into(), "Album".into(), 2),
                ("Ida Sand".into(), "Solo".into(), 1),
                ("Verschiedene Interpreten".into(), "Volksmusik".into(), 2),
            ]
        );
        // Jedes Stück behält seinen Interpreten
        let artist: String =
            sqlx::query_scalar("SELECT artist FROM tracks WHERE path = 'Sampler/02.mp3'")
                .fetch_one(&db)
                .await
                .unwrap();
        assert_eq!(artist, "Allgäuer Harfenduo");
    }
}
