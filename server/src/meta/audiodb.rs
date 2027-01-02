//! TheAudioDB: Künstlerfotos, Biografien und Logos, dazu Alben. Der Schlüssel steht in der
//! Adresse; ohne eigenen gilt der freie Testschlüssel (weniger Treffer, 30 Anfragen je
//! Minute).

use super::album::{AlbumDetails, AlbumHit, ArtistInfo, RemoteTrack};
use super::{Keys, MetaError, MetaResult, id, json, list, text};
use crate::probe::is_mbid;
use crate::state::AppState;
use serde_json::Value;
use std::time::Duration;

pub const SOURCE: &str = "audiodb";
/// Abstand zwischen zwei Anfragen: Der freie Schlüssel erlaubt 30 je Minute, ein eigener
/// deutlich mehr. Ohne Abstand nahm TheAudioDB nach einem Teil der Alben nichts mehr an.
const GAP_FREE: Duration = Duration::from_millis(2100);
const GAP_OWN: Duration = Duration::from_millis(600);

async fn get(
    state: &AppState,
    keys: &Keys,
    page: &str,
    query: &[(&str, &str)],
) -> MetaResult<Value> {
    let key = keys.audiodb().ok_or(MetaError::NoKey)?;
    // Der Schlüssel wird Teil des Pfads: nur Buchstaben und Ziffern
    if !key.bytes().all(|b| b.is_ascii_alphanumeric()) {
        return Err(MetaError::InvalidKey);
    }
    // Die Sperre gilt für den ganzen Server, wie bei MusicBrainz
    let mut last = state.audiodb_gate.lock().await;
    let gap = if keys.audiodb_key.trim().is_empty() {
        GAP_FREE
    } else {
        GAP_OWN
    };
    if let Some(at) = *last {
        tokio::time::sleep_until(at + gap).await;
    }
    let result = json(
        "audiodb",
        state
            .http
            .get(format!("{}/{key}/{page}", state.cfg.audiodb_url))
            .query(query),
    )
    .await;
    *last = Some(tokio::time::Instant::now());
    result
}

/// Zahl oder Zahl als Text („2008“)
fn number(v: &Value, key: &str) -> Option<i64> {
    id(v, key)?.parse().ok().filter(|n| *n > 0)
}

fn artist_info(v: &Value, language: &str) -> ArtistInfo {
    let bio = |code: &str| text(v, &format!("strBiography{}", code.to_uppercase()));
    ArtistInfo {
        name: text(v, "strArtist"),
        mbid: text(v, "strMusicBrainzID").filter(|m| is_mbid(m)),
        country: text(v, "strCountry"),
        genre: text(v, "strGenre"),
        formed: number(v, "intFormedYear"),
        bio: bio(language).or_else(|| bio("en")),
        photo: text(v, "strArtistThumb"),
        backdrop: text(v, "strArtistFanart"),
        logo: text(v, "strArtistLogo"),
    }
}

/// Ein Künstler über seine MusicBrainz-Nummer, sonst über den Namen
pub async fn artist(
    state: &AppState,
    keys: &Keys,
    name: &str,
    mbid: Option<&str>,
) -> MetaResult<ArtistInfo> {
    let v = match mbid.filter(|m| is_mbid(m)) {
        Some(mbid) => get(state, keys, "artist-mb.php", &[("i", mbid)]).await?,
        None => get(state, keys, "search.php", &[("s", name)]).await?,
    };
    list(&v, "artists")
        .first()
        .map(|a| artist_info(a, keys.code()))
        .ok_or(MetaError::NotFound)
}

fn hit(v: &Value) -> Option<AlbumHit> {
    Some(AlbumHit {
        source: SOURCE,
        id: id(v, "idAlbum").filter(|i| i.bytes().all(|b| b.is_ascii_digit()))?,
        title: text(v, "strAlbum")?,
        artist: text(v, "strArtist").unwrap_or_default(),
        year: number(v, "intYearReleased"),
        tracks: None,
        info: text(v, "strLabel"),
        image: text(v, "strAlbumThumb"),
        score: 0,
    })
}

/// Sucht Alben eines Künstlers mit diesem Namen
pub async fn search(
    state: &AppState,
    keys: &Keys,
    album: &str,
    artist: Option<&str>,
) -> MetaResult<Vec<AlbumHit>> {
    let Some(artist) = artist.filter(|a| !a.trim().is_empty()) else {
        // Ohne Künstler sucht TheAudioDB nicht nach Alben
        return Ok(Vec::new());
    };
    let v = get(
        state,
        keys,
        "searchalbum.php",
        &[("s", artist), ("a", album)],
    )
    .await?;
    Ok(list(&v, "album").iter().filter_map(hit).collect())
}

/// Ein Album mit seinen Stücken
pub async fn details(state: &AppState, keys: &Keys, album_id: &str) -> MetaResult<AlbumDetails> {
    if album_id.is_empty() || !album_id.bytes().all(|b| b.is_ascii_digit()) {
        return Err(MetaError::NotFound);
    }
    let v = get(state, keys, "album.php", &[("m", album_id)]).await?;
    let album = list(&v, "album")
        .into_iter()
        .next()
        .ok_or(MetaError::NotFound)?;
    // Die Stücke sind eine Zugabe: Ohne sie gilt der Rest
    let tracks = match get(state, keys, "track.php", &[("m", album_id)]).await {
        Ok(t) => list(&t, "track")
            .iter()
            .filter_map(|t| {
                Some(RemoteTrack {
                    disc: number(t, "intCD").unwrap_or(1),
                    number: number(t, "intTrackNumber")?,
                    title: text(t, "strTrack")?,
                    duration_s: number(t, "intDuration").map(|ms| ms as f64 / 1000.0),
                })
            })
            .collect(),
        Err(_) => Vec::new(),
    };
    Ok(AlbumDetails {
        source: SOURCE,
        id: album_id.to_owned(),
        mbid: text(&album, "strMusicBrainzID").filter(|m| is_mbid(m)),
        title: text(&album, "strAlbum"),
        artist: text(&album, "strArtist"),
        artist_mbid: text(&album, "strMusicBrainzArtistID").filter(|m| is_mbid(m)),
        year: number(&album, "intYearReleased"),
        genres: text(&album, "strGenre").into_iter().collect(),
        label: text(&album, "strLabel"),
        cover: text(&album, "strAlbumThumb"),
        tracks,
    })
}

#[cfg(test)]
mod tests {
    #[test]
    fn artist_fields_and_language() {
        let v = serde_json::json!({
            "strArtist": "Atlantis", "intFormedYear": "1998", "strCountry": "Deutschland",
            "strBiographyEN": "English text", "strBiographyDE": null,
            "strArtistThumb": "https://r2.theaudiodb.com/images/media/artist/thumb/a.jpg",
            "strMusicBrainzID": "kaputt"
        });
        let info = super::artist_info(&v, "de");
        assert_eq!(info.formed, Some(1998));
        assert_eq!(info.bio.as_deref(), Some("English text"));
        assert_eq!(info.mbid, None);
        assert!(info.photo.is_some() && info.logo.is_none());
    }
}
