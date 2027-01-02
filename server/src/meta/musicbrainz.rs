//! MusicBrainz (Album, Künstler, Jahr, Titelliste) und Cover Art Archive (Cover). Beide
//! ohne Schlüssel. MusicBrainz erlaubt eine Anfrage je Sekunde und verlangt eine Kennung
//! mit Kontakt ([`super::USER_AGENT`]).

use super::album::{AlbumDetails, AlbumHit, RemoteTrack};
use super::{Keys, MetaError, MetaResult, id, list, text, year};
use crate::probe::is_mbid;
use crate::state::AppState;
use serde_json::Value;
use std::time::Duration;

pub const SOURCE: &str = "musicbrainz";
/// Etwas mehr als eine Sekunde zwischen zwei Anfragen
const GAP: Duration = Duration::from_millis(1100);
/// Wartezeit, bevor eine mit 503 abgelehnte Anfrage noch einmal gestellt wird
const RETRY: Duration = Duration::from_secs(2);

/// MusicBrainz hat mit 503 abgelehnt (zu viele Anfragen)
struct Busy;

async fn status_json(request: reqwest::RequestBuilder) -> Result<MetaResult<Value>, Busy> {
    let response = match request.send().await {
        Ok(r) => r,
        Err(_) => return Ok(Err(MetaError::Unreachable)),
    };
    if response.status() == reqwest::StatusCode::SERVICE_UNAVAILABLE {
        return Err(Busy);
    }
    Ok(super::response_json("musicbrainz", response).await)
}

/// Wartet, bis die letzte Anfrage lange genug her ist. Die Sperre gilt für den ganzen
/// Server: Abgleich von Hand und automatischer Abgleich teilen sich die eine Anfrage je
/// Sekunde.
async fn get(state: &AppState, path: &str, query: &[(&str, &str)]) -> MetaResult<Value> {
    let mut last = state.musicbrainz_gate.lock().await;
    if let Some(at) = *last {
        tokio::time::sleep_until(at + GAP).await;
    }
    let request = || {
        state
            .http
            .get(format!("{}{path}", state.cfg.musicbrainz_url))
            .header(reqwest::header::USER_AGENT, super::USER_AGENT)
            .query(&[("fmt", "json")])
            .query(query)
    };
    // Zu viele Anfragen beantwortet MusicBrainz mit 503: einmal kurz warten und neu fragen,
    // sonst „Limit erreicht“ statt „antwortet nicht“
    let mut result = status_json(request()).await;
    if matches!(result, Err(Busy)) {
        tokio::time::sleep(RETRY).await;
        result = status_json(request()).await;
    }
    *last = Some(tokio::time::Instant::now());
    result
        .map_err(|Busy| MetaError::RateLimited("musicbrainz"))
        .and_then(|r| r)
}

/// Ein Wort für die Suche: Anführungszeichen und Rückstrich dürfen im Satz nicht stören
fn phrase(text: &str) -> String {
    text.replace(['\\', '"'], " ").trim().to_owned()
}

/// „Atlantis“, bei mehreren Künstlern mit den Verbindungen der Quelle („ & “, „ feat. “)
fn credit(v: &Value) -> Option<String> {
    let parts = list(v, "artist-credit");
    let joined: String = parts
        .iter()
        .map(|p| {
            format!(
                "{}{}",
                text(p, "name").unwrap_or_default(),
                p.get("joinphrase").and_then(Value::as_str).unwrap_or("")
            )
        })
        .collect();
    Some(joined.trim().to_owned()).filter(|j| !j.is_empty())
}

fn first_artist_id(v: &Value) -> Option<String> {
    list(v, "artist-credit")
        .first()?
        .get("artist")
        .and_then(|a| id(a, "id"))
        .filter(|i| is_mbid(i))
}

fn label(v: &Value) -> Option<String> {
    list(v, "label-info")
        .iter()
        .find_map(|l| l.get("label").and_then(|l| text(l, "name")))
}

/// Cover in der Größe 250, 500 oder 1200 Pixel
pub fn cover(state: &AppState, mbid: &str, size: u32) -> String {
    format!("{}/release/{mbid}/front-{size}", state.cfg.caa_url)
}

fn hit(state: &AppState, v: &Value) -> Option<AlbumHit> {
    let mbid = id(v, "id").filter(|i| is_mbid(i))?;
    let media = list(v, "media");
    let format = media.first().and_then(|m| text(m, "format"));
    let extra = [
        text(v, "country"),
        format,
        label(v),
        // „Official“ ist der Regelfall und kein Hinweis wert
        text(v, "status").filter(|s| s != "Official"),
    ];
    Some(AlbumHit {
        source: SOURCE,
        image: Some(cover(state, &mbid, 250)),
        id: mbid,
        title: text(v, "title")?,
        artist: credit(v).unwrap_or_default(),
        year: year(text(v, "date").as_deref()),
        tracks: v.get("track-count").and_then(Value::as_i64),
        info: Some(extra.into_iter().flatten().collect::<Vec<_>>().join(" · "))
            .filter(|i| !i.is_empty()),
        score: 0,
    })
}

/// Sucht Veröffentlichungen nach Album und Künstler
pub async fn search(
    state: &AppState,
    keys: &Keys,
    album: &str,
    artist: Option<&str>,
) -> MetaResult<Vec<AlbumHit>> {
    if !keys.musicbrainz() {
        return Err(MetaError::NoKey);
    }
    let mut query = format!("release:\"{}\"", phrase(album));
    if let Some(artist) = artist.map(phrase).filter(|a| !a.is_empty()) {
        query.push_str(&format!(" AND artist:\"{artist}\""));
    }
    let v = get(state, "/release/", &[("query", &query), ("limit", "10")]).await?;
    Ok(list(&v, "releases")
        .iter()
        .filter_map(|r| hit(state, r))
        .collect())
}

/// Eine Veröffentlichung mit Titelliste, Label und Genres
pub async fn details(state: &AppState, keys: &Keys, mbid: &str) -> MetaResult<AlbumDetails> {
    if !keys.musicbrainz() {
        return Err(MetaError::NoKey);
    }
    if !is_mbid(mbid) {
        return Err(MetaError::NotFound);
    }
    let v = get(
        state,
        &format!("/release/{mbid}"),
        &[(
            "inc",
            "recordings+artist-credits+labels+genres+release-groups",
        )],
    )
    .await?;
    Ok(parse_details(state, &v, mbid))
}

fn parse_details(state: &AppState, v: &Value, mbid: &str) -> AlbumDetails {
    let mut tracks = Vec::new();
    for medium in list(v, "media") {
        let disc = medium.get("position").and_then(Value::as_i64).unwrap_or(1);
        for t in list(&medium, "tracks") {
            let Some(title) = text(&t, "title") else {
                continue;
            };
            tracks.push(RemoteTrack {
                disc,
                number: t.get("position").and_then(Value::as_i64).unwrap_or(0),
                title,
                duration_s: t
                    .get("length")
                    .and_then(Value::as_f64)
                    .map(|ms| ms / 1000.0),
            });
        }
    }
    // Genres der Veröffentlichung, sonst die ihrer Gruppe; die meistgenannten zuerst
    let mut genres = list(v, "genres");
    if genres.is_empty() {
        genres = v
            .get("release-group")
            .map(|g| list(g, "genres"))
            .unwrap_or_default();
    }
    genres.sort_by_key(|g| -g.get("count").and_then(Value::as_i64).unwrap_or(0));
    let has_cover = v
        .get("cover-art-archive")
        .and_then(|c| c.get("front"))
        .and_then(Value::as_bool)
        .unwrap_or(false);
    AlbumDetails {
        source: SOURCE,
        id: mbid.to_owned(),
        mbid: Some(mbid.to_owned()),
        title: text(v, "title"),
        artist: credit(v),
        artist_mbid: first_artist_id(v),
        year: year(text(v, "date").as_deref()),
        genres: genres
            .iter()
            .filter_map(|g| text(g, "name"))
            .map(|g| capitalized(&g))
            .take(4)
            .collect(),
        label: label(v),
        cover: has_cover.then(|| cover(state, mbid, 1200)),
        tracks,
    }
}

/// MusicBrainz schreibt Genres klein: „christmas music“ → „Christmas music“
fn capitalized(text: &str) -> String {
    let mut chars = text.chars();
    chars
        .next()
        .map(|c| c.to_uppercase().chain(chars).collect())
        .unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn small_helpers() {
        assert_eq!(phrase(r#"Say "Hi" \ now"#), "Say  Hi    now");
        assert_eq!(capitalized("christmas music"), "Christmas music");
        assert_eq!(capitalized(""), "");
        let v = serde_json::json!({"artist-credit": [
            {"name": "Liane", "joinphrase": " & ", "artist": {"id": "8ce3a3a0-b7a2-4a2e-9a3e-0f6f1d2b5c11"}},
            {"name": "Reiner Kirsten", "joinphrase": ""}
        ]});
        assert_eq!(credit(&v).as_deref(), Some("Liane & Reiner Kirsten"));
        assert_eq!(
            first_artist_id(&v).as_deref(),
            Some("8ce3a3a0-b7a2-4a2e-9a3e-0f6f1d2b5c11")
        );
    }
}
