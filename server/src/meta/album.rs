//! Alben und Künstler aus dem Netz: suchen (MusicBrainz, TheAudioDB), Punkte zählen,
//! übernehmen und automatisch abgleichen. Was übernommen wird, steht in eigenen Spalten
//! (`name_web`, `cover_web` …) und geht beim Anzeigen vor; die Dateien bleiben unberührt.

use super::{Keys, MetaError, MetaResult, SourceError, audiodb, fanart, images, musicbrainz};
use crate::probe::is_mbid;
use crate::state::AppState;
use crate::{auth::random_token, now};
use serde::Serialize;
use std::collections::HashSet;
use std::time::Duration;

/// Was sich bei einem Album übernehmen lässt
pub const FIELDS: [&str; 8] = [
    "cover",
    "name",
    "artist",
    "year",
    "genre",
    "label",
    "tracks",
    "artist_info",
];
/// Der automatische Abgleich füllt nur, was fehlt; Name, Künstler und Stücke stehen in
/// den Dateien und bleiben
const AUTO_FIELDS: [&str; 5] = ["cover", "year", "genre", "label", "artist_info"];
/// So sicher muss ein Treffer beim automatischen Abgleich sein
const AUTO_MIN: i64 = 80;
const AUTO_LEAD: i64 = 15;
/// Pause zwischen zwei Alben, zusätzlich zur Sekunde von MusicBrainz
const PAUSE: Duration = Duration::from_millis(200);

/// Ein Treffer der Suche, mit Punkten
#[derive(Serialize, Debug, Clone, PartialEq)]
pub struct AlbumHit {
    pub source: &'static str,
    pub id: String,
    pub title: String,
    pub artist: String,
    pub year: Option<i64>,
    pub tracks: Option<i64>,
    /// „DE · CD · Koch Universal“
    pub info: Option<String>,
    pub image: Option<String>,
    pub score: i64,
}

#[derive(Serialize, Debug, Clone, PartialEq)]
pub struct RemoteTrack {
    pub disc: i64,
    pub number: i64,
    pub title: String,
    pub duration_s: Option<f64>,
}

/// Alles, was eine Quelle über ein Album weiß. Bilder sind Adressen bei der Quelle.
#[derive(Serialize, Debug, Clone, PartialEq, Default)]
pub struct AlbumDetails {
    pub source: &'static str,
    pub id: String,
    pub mbid: Option<String>,
    pub title: Option<String>,
    pub artist: Option<String>,
    pub artist_mbid: Option<String>,
    pub year: Option<i64>,
    pub genres: Vec<String>,
    pub label: Option<String>,
    pub cover: Option<String>,
    pub tracks: Vec<RemoteTrack>,
}

/// Was TheAudioDB und fanart.tv über einen Künstler wissen
#[derive(Debug, Clone, Default, PartialEq)]
pub struct ArtistInfo {
    pub name: Option<String>,
    pub mbid: Option<String>,
    pub country: Option<String>,
    pub genre: Option<String>,
    pub formed: Option<i64>,
    pub bio: Option<String>,
    pub photo: Option<String>,
    pub backdrop: Option<String>,
    pub logo: Option<String>,
}

/// Was hier über ein Album bekannt ist
#[derive(Debug, Clone, Default, sqlx::FromRow)]
pub struct Local {
    pub id: i64,
    pub library_id: i64,
    pub name: String,
    pub artist: String,
    pub year: Option<i64>,
    pub tracks: i64,
    pub mbid: Option<String>,
    pub artist_mbid: Option<String>,
}

/// Name, Künstler und Jahr, wie die App sie zeigt
pub const LOCAL: &str = "SELECT a.id, a.library_id, COALESCE(a.name_web, a.name) AS name,
    COALESCE(a.artist_web, a.artist) AS artist, COALESCE(a.year_web, a.year) AS year,
    (SELECT COUNT(*) FROM tracks t WHERE t.album_id = a.id) AS tracks, a.mbid, a.artist_mbid
    FROM albums a";

pub async fn local(state: &AppState, album: i64) -> sqlx::Result<Option<Local>> {
    sqlx::query_as(sqlx::AssertSqlSafe(format!("{LOCAL} WHERE a.id = ?")))
        .bind(album)
        .fetch_optional(&state.db)
        .await
}

/// Punkte eines Treffers, höchstens 100: Album 40, Künstler 30, Jahr 15, Zahl der Stücke 15
pub fn score(local: &Local, hit: &AlbumHit) -> i64 {
    if local.mbid.as_deref().is_some_and(|m| m == hit.id) {
        return 100;
    }
    let title = super::auto::title_points(&local.name, &hit.title);
    let artist = {
        let (a, b) = (
            super::auto::norm(&local.artist),
            super::auto::norm(&hit.artist),
        );
        if !a.is_empty() && a == b {
            30
        } else if !a.is_empty() && !b.is_empty() && (a.starts_with(&b) || b.starts_with(&a)) {
            15
        } else {
            0
        }
    };
    let year = match (local.year, hit.year) {
        (Some(a), Some(b)) if a == b => 15,
        (Some(a), Some(b)) if (a - b).abs() == 1 => 5,
        _ => 0,
    };
    let tracks = match hit.tracks {
        Some(n) if n == local.tracks => 15,
        Some(n) if (n - local.tracks).abs() <= 2 => 5,
        _ => 0,
    };
    (title + artist + year + tracks).min(100)
}

/// Sucht bei allen eingeschalteten Quellen; die besten Treffer zuerst
pub async fn search(
    state: &AppState,
    keys: &Keys,
    local: &Local,
    query: &str,
) -> (Vec<AlbumHit>, Vec<SourceError>) {
    let mut found = Vec::new();
    let mut errors = Vec::new();
    let mut take = |source: &'static str, result: MetaResult<Vec<AlbumHit>>| match result {
        Ok(list) => found.extend(list),
        Err(MetaError::NoKey | MetaError::NotFound) => {}
        Err(e) => errors.push(SourceError {
            source,
            code: e.code(),
        }),
    };
    // Eine Nummer von MusicBrainz meint genau ein Album
    if let Some(mbid) = crate::probe::mbid(query) {
        let one = musicbrainz::details(state, keys, &mbid).await.map(|d| {
            vec![AlbumHit {
                source: musicbrainz::SOURCE,
                id: d.id.clone(),
                title: d.title.clone().unwrap_or_default(),
                artist: d.artist.clone().unwrap_or_default(),
                year: d.year,
                tracks: Some(d.tracks.len() as i64),
                info: d.label.clone(),
                image: Some(musicbrainz::cover(state, &d.id, 250)),
                score: 0,
            }]
        });
        take(musicbrainz::SOURCE, one);
    } else {
        let artist = Some(local.artist.as_str()).filter(|a| *a != "?");
        // Der Künstler steht getrennt; im Suchtext zählt nur das Album
        let album = query.trim();
        let (from_mb, from_adb) = tokio::join!(
            musicbrainz::search(state, keys, album, artist),
            audiodb::search(state, keys, album, artist),
        );
        take(musicbrainz::SOURCE, from_mb);
        take(audiodb::SOURCE, from_adb);
    }
    for hit in &mut found {
        hit.score = score(local, hit);
    }
    found.sort_by_key(|h| -h.score);
    (found, errors)
}

pub async fn details(
    state: &AppState,
    keys: &Keys,
    source: &str,
    id: &str,
) -> MetaResult<AlbumDetails> {
    match source {
        musicbrainz::SOURCE => musicbrainz::details(state, keys, id).await,
        audiodb::SOURCE => audiodb::details(state, keys, id).await,
        _ => Err(MetaError::NotFound),
    }
}

/// Neuer Name für ein geladenes Bild; so zeigt kein Zwischenspeicher das alte
fn stem(prefix: &str) -> String {
    let salt: String = random_token()
        .chars()
        .filter(char::is_ascii_alphanumeric)
        .take(8)
        .collect();
    format!("{prefix}-{salt}")
}

async fn remove_image(state: &AppState, old: Option<String>, new: &str) {
    if let Some(old) = old.filter(|o| o != new) {
        tokio::fs::remove_file(images::dir(state).join(old))
            .await
            .ok();
    }
}

/// Übernimmt die Felder `fields` in das Album. `only_empty`: nur, was noch fehlt (beim
/// automatischen Abgleich).
pub async fn apply(
    state: &AppState,
    keys: &Keys,
    local: &Local,
    d: &AlbumDetails,
    fields: &HashSet<&str>,
    only_empty: bool,
) -> MetaResult<()> {
    let db = |_| MetaError::Unreachable;
    let album = local.id;
    let (has_cover, old_cover, genre, label): (
        bool,
        Option<String>,
        Option<String>,
        Option<String>,
    ) = sqlx::query_as(
        "SELECT cover IS NOT NULL OR cover_dl IS NOT NULL OR cover_web IS NOT NULL,
                    cover_web, genre, label FROM albums WHERE id = ?",
    )
    .bind(album)
    .fetch_one(&state.db)
    .await
    .map_err(db)?;
    if fields.contains("cover")
        && !(only_empty && has_cover)
        && let Some(url) = &d.cover
        && let Some(name) = images::store(state, url, &stem(&format!("album-{album}-web"))).await
    {
        sqlx::query("UPDATE albums SET cover_web = ? WHERE id = ?")
            .bind(&name)
            .bind(album)
            .execute(&state.db)
            .await
            .map_err(db)?;
        remove_image(state, old_cover, &name).await;
    }
    let set = |column: &'static str, value: Option<String>| async move {
        // Der Spaltenname stammt aus dem Code, nie aus der Anfrage
        sqlx::query(sqlx::AssertSqlSafe(format!(
            "UPDATE albums SET {column} = ? WHERE id = ?"
        )))
        .bind(value)
        .bind(album)
        .execute(&state.db)
        .await
        .map(|_| ())
        .map_err(|_| MetaError::Unreachable)
    };
    let genres = Some(d.genres.join(", ")).filter(|g| !g.is_empty());
    if fields.contains("genre") && genres.is_some() && !(only_empty && genre.is_some()) {
        set("genre", genres).await?;
    }
    if fields.contains("label") && d.label.is_some() && !(only_empty && label.is_some()) {
        set("label", d.label.clone()).await?;
    }
    if !only_empty {
        if fields.contains("name") && d.title.is_some() {
            set("name_web", d.title.clone()).await?;
        }
        if fields.contains("artist") && d.artist.is_some() {
            set("artist_web", d.artist.clone()).await?;
        }
    }
    if fields.contains("year")
        && let Some(year) = d.year
        && !(only_empty && local.year.is_some())
    {
        sqlx::query("UPDATE albums SET year_web = ? WHERE id = ?")
            .bind(year)
            .bind(album)
            .execute(&state.db)
            .await
            .map_err(db)?;
    }
    if fields.contains("tracks") && !only_empty {
        apply_tracks(state, album, &d.tracks).await.map_err(db)?;
    }
    sqlx::query(
        "UPDATE albums SET matched_at = ?, mbid = COALESCE(?, mbid),
            artist_mbid = COALESCE(?, artist_mbid) WHERE id = ?",
    )
    .bind(now())
    .bind(d.mbid.as_deref().filter(|m| is_mbid(m)))
    .bind(d.artist_mbid.as_deref().filter(|m| is_mbid(m)))
    .bind(album)
    .execute(&state.db)
    .await
    .map_err(db)?;
    if fields.contains("artist_info") {
        let name = if fields.contains("artist") && !only_empty {
            d.artist.clone().unwrap_or_else(|| local.artist.clone())
        } else {
            local.artist.clone()
        };
        let mbid = d.artist_mbid.clone().or_else(|| local.artist_mbid.clone());
        // Der Künstler ist eine Zugabe: Fehlt er, gilt das Album trotzdem
        artist_info(state, keys, &name, mbid.as_deref(), only_empty)
            .await
            .ok();
        crate::media_images::sync(state, crate::media_images::Only::Artist(&name)).await;
    }
    crate::media_images::sync(state, crate::media_images::Only::Album(album)).await;
    Ok(())
}

/// Namen der Stücke nach Scheibe und Nummer; ohne Nummer in der Datei nach der Reihenfolge
async fn apply_tracks(state: &AppState, album: i64, remote: &[RemoteTrack]) -> sqlx::Result<()> {
    let local: Vec<(i64, i64, Option<i64>)> = sqlx::query_as(
        "SELECT id, disc_no, track_no FROM tracks WHERE album_id = ?
         ORDER BY disc_no, track_no IS NULL, track_no, path",
    )
    .bind(album)
    .fetch_all(&state.db)
    .await?;
    for (i, (id, disc, number)) in local.iter().enumerate() {
        let found = match number {
            Some(n) => remote.iter().find(|r| r.disc == *disc && r.number == *n),
            None => remote.get(i),
        };
        if let Some(r) = found {
            sqlx::query("UPDATE tracks SET title = ?1, title_web = ?1 WHERE id = ?2")
                .bind(&r.title)
                .bind(id)
                .execute(&state.db)
                .await?;
        }
    }
    Ok(())
}

/// Holt Foto, Biografie und Logo eines Künstlers (TheAudioDB, fanart.tv) und legt sie ab.
/// `only_empty`: ein Künstler, über den schon etwas bekannt ist, bleibt, wie er ist.
pub async fn artist_info(
    state: &AppState,
    keys: &Keys,
    name: &str,
    mbid: Option<&str>,
    only_empty: bool,
) -> MetaResult<()> {
    let db = |_| MetaError::Unreachable;
    let known: Option<(Option<String>, Option<String>, Option<String>)> =
        sqlx::query_as("SELECT photo_dl, backdrop_dl, logo_dl FROM artists WHERE name = ?")
            .bind(name)
            .fetch_optional(&state.db)
            .await
            .map_err(db)?;
    if only_empty && known.is_some() {
        return Ok(());
    }
    let mut info = match audiodb::artist(state, keys, name, mbid).await {
        // Über den Namen gefunden: nur, wenn er auch so heißt
        Ok(i) if mbid.is_some() || i.name.as_deref().is_some_and(|n| same(n, name)) => i,
        Ok(_) | Err(MetaError::NotFound | MetaError::NoKey) => ArtistInfo::default(),
        Err(e) => return Err(e),
    };
    let mbid = mbid.map(str::to_owned).or(info.mbid.clone());
    let mut sources = Vec::new();
    if info.bio.is_some() || info.photo.is_some() {
        sources.push("TheAudioDB");
    }
    if let Some(mbid) = &mbid
        && let Ok((backdrop, logo, thumb)) = fanart::artist(state, keys, mbid).await
    {
        // fanart.tv hat die besseren Hintergründe; Logo und Foto nur, wo TheAudioDB keins hat
        if backdrop.is_some() || (info.logo.is_none() && logo.is_some()) {
            sources.push("fanart.tv");
        }
        info.backdrop = backdrop.or(info.backdrop);
        info.logo = info.logo.or(logo);
        info.photo = info.photo.or(thumb);
    }
    let key = crate::meta::images::person_stem(&name.to_lowercase());
    let load = |url: Option<String>, kind: &'static str| {
        let key = key.clone();
        async move {
            match url {
                Some(url) => {
                    images::store(state, &url, &stem(&format!("artist-{key}-{kind}"))).await
                }
                None => None,
            }
        }
    };
    let (photo, backdrop, logo) = tokio::join!(
        load(info.photo.clone(), "photo"),
        load(info.backdrop.clone(), "backdrop"),
        load(info.logo.clone(), "logo"),
    );
    sqlx::query(
        "INSERT INTO artists (name, mbid, country, genre, formed, bio, bio_source, photo_dl,
                              backdrop_dl, logo_dl, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT (name) DO UPDATE SET mbid = COALESCE(excluded.mbid, mbid),
           country = COALESCE(excluded.country, country), genre = COALESCE(excluded.genre, genre),
           formed = COALESCE(excluded.formed, formed), bio = COALESCE(excluded.bio, bio),
           bio_source = COALESCE(excluded.bio_source, bio_source),
           photo_dl = COALESCE(excluded.photo_dl, photo_dl),
           backdrop_dl = COALESCE(excluded.backdrop_dl, backdrop_dl),
           logo_dl = COALESCE(excluded.logo_dl, logo_dl), updated_at = excluded.updated_at",
    )
    .bind(name)
    .bind(&mbid)
    .bind(&info.country)
    .bind(&info.genre)
    .bind(info.formed)
    .bind(&info.bio)
    .bind(Some(sources.join(" · ")).filter(|s| !s.is_empty()))
    .bind(&photo)
    .bind(&backdrop)
    .bind(&logo)
    .bind(now())
    .execute(&state.db)
    .await
    .map_err(db)?;
    // Ersetzte Bilder räumt `images::sweep` auf; hier gleich, was sicher ersetzt ist
    if let Some((old_photo, old_backdrop, old_logo)) = known {
        for (old, new) in [
            (old_photo, &photo),
            (old_backdrop, &backdrop),
            (old_logo, &logo),
        ] {
            if let Some(new) = new {
                remove_image(state, old, new).await;
            }
        }
    }
    Ok(())
}

fn same(a: &str, b: &str) -> bool {
    let (a, b) = (super::auto::norm(a), super::auto::norm(b));
    !a.is_empty() && a == b
}

/// Der sichere Treffer: eine Nummer von Picard, sonst die Suche mit Punkten.
async fn one(state: &AppState, keys: &Keys, local: &Local) -> MetaResult<bool> {
    let fields: HashSet<&str> = AUTO_FIELDS.into_iter().collect();
    if let Some(mbid) = &local.mbid {
        match musicbrainz::details(state, keys, mbid).await {
            Ok(d) => {
                return apply(state, keys, local, &d, &fields, true)
                    .await
                    .map(|()| true);
            }
            Err(MetaError::NotFound) => {}
            Err(e) => return Err(e),
        }
    }
    let artist = Some(local.artist.as_str()).filter(|a| *a != "?");
    let mut hits = match musicbrainz::search(state, keys, &local.name, artist).await {
        Ok(h) => h,
        Err(MetaError::NotFound) => Vec::new(),
        Err(e) => return Err(e),
    };
    for hit in &mut hits {
        hit.score = score(local, hit);
    }
    hits.sort_by_key(|h| -h.score);
    let scores: Vec<i64> = hits.iter().map(|h| h.score).collect();
    let sure = scores.first().is_some_and(|best| {
        *best >= AUTO_MIN
            && scores
                .get(1)
                .is_none_or(|second| best - second >= AUTO_LEAD)
    });
    if !sure {
        return Ok(false);
    }
    let d = musicbrainz::details(state, keys, &hits[0].id).await?;
    apply(state, keys, local, &d, &fields, true)
        .await
        .map(|()| true)
}

/// Gleicht die Alben ab, die noch nie abgeglichen und nicht schon erfolglos versucht
/// wurden, in Musik-Bibliotheken mit eingeschaltetem Abgleich. Unsichere bleiben für den
/// Abgleich von Hand. `progress(done, total, skipped)`.
pub async fn run(state: &AppState, progress: impl Fn(i64, i64, i64)) -> Result<(), &'static str> {
    const DB: &str = "internal";
    let keys = Keys::load(&state.db).await.map_err(|_| DB)?;
    if !keys.musicbrainz() {
        return Ok(());
    }
    let libraries: Vec<i64> = sqlx::query_scalar("SELECT id FROM libraries WHERE kind = 'music'")
        .fetch_all(&state.db)
        .await
        .map_err(|_| DB)?;
    let mut enabled = Vec::new();
    for id in libraries {
        if super::auto::Settings::load(&state.db, id)
            .await
            .map_err(|_| DB)?
            .enabled
        {
            enabled.push(id.to_string());
        }
    }
    if enabled.is_empty() {
        return Ok(());
    }
    // Die Nummern der Bibliotheken stammen aus der Datenbank, nie aus der Anfrage
    let pending: Vec<Local> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "{LOCAL} WHERE a.library_id IN ({}) AND a.matched_at IS NULL AND a.auto_tried IS NULL
         ORDER BY a.mbid IS NULL, a.id",
        enabled.join(",")
    )))
    .fetch_all(&state.db)
    .await
    .map_err(|_| DB)?;
    let total = pending.len() as i64;
    let (mut done, mut skipped) = (0, 0);
    progress(0, total, 0);
    for local in &pending {
        match one(state, &keys, local).await {
            Ok(true) => {}
            Ok(false) | Err(MetaError::NotFound) => {
                skipped += 1;
                sqlx::query("UPDATE albums SET auto_tried = ? WHERE id = ?")
                    .bind(now())
                    .bind(local.id)
                    .execute(&state.db)
                    .await
                    .map_err(|_| DB)?;
            }
            Err(e @ (MetaError::InvalidKey | MetaError::Unreachable | MetaError::RateLimited)) => {
                return Err(e.code());
            }
            Err(_) => skipped += 1,
        }
        done += 1;
        progress(done, total, skipped);
        tokio::time::sleep(PAUSE).await;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn hit(title: &str, artist: &str, year: Option<i64>, tracks: Option<i64>) -> AlbumHit {
        AlbumHit {
            source: "musicbrainz",
            id: "x".into(),
            title: title.into(),
            artist: artist.into(),
            year,
            tracks,
            info: None,
            image: None,
            score: 0,
        }
    }

    #[test]
    fn points_for_albums() {
        let mine = Local {
            name: "Bald ist Weihnacht".into(),
            artist: "Atlantis".into(),
            year: Some(2008),
            tracks: 14,
            ..Default::default()
        };
        assert_eq!(
            score(
                &mine,
                &hit("Bald ist Weihnacht", "Atlantis", Some(2008), Some(14))
            ),
            100
        );
        assert_eq!(
            score(
                &mine,
                &hit("Bald ist Weihnacht", "Atlantis", Some(2011), Some(16))
            ),
            75
        );
        assert_eq!(
            score(
                &mine,
                &hit("Weihnachten mit Atlantis", "Atlantis", Some(2008), None)
            ),
            45
        );
        // Die Nummer von Picard entscheidet allein
        let picard = Local {
            mbid: Some("x".into()),
            ..Local::default()
        };
        assert_eq!(score(&picard, &hit("Anders", "Andere", None, None)), 100);
    }
}
