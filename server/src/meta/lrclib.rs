//! LRCLIB: Songtexte, oft mit Zeitmarken. Ohne Schlüssel; der Server fragt erst, wenn
//! jemand im Player auf „Songtext“ tippt.

use super::{MetaError, MetaResult, json, list, text};
use crate::state::AppState;
use serde_json::Value;

/// Was LRCLIB zu einem Stück weiß; ohne Text ist es keins
#[derive(Debug, PartialEq)]
pub struct Found {
    pub text: String,
    pub synced: bool,
}

/// Der Text mit Zeitmarken, sonst der ohne
fn pick(v: &Value) -> Option<Found> {
    if let Some(text) = text(v, "syncedLyrics") {
        return Some(Found { text, synced: true });
    }
    text(v, "plainLyrics").map(|text| Found {
        text,
        synced: false,
    })
}

/// Sucht zuerst genau (mit Album und Länge), dann nur nach Künstler und Titel.
pub async fn find(
    state: &AppState,
    artist: &str,
    title: &str,
    album: &str,
    duration_s: Option<f64>,
) -> MetaResult<Found> {
    let base = &state.cfg.lrclib_url;
    let request = |path: &str| {
        state
            .http
            .get(format!("{base}{path}"))
            .header(reqwest::header::USER_AGENT, super::USER_AGENT)
            .query(&[("artist_name", artist), ("track_name", title)])
    };
    let mut exact = request("/get").query(&[("album_name", album)]);
    if let Some(seconds) = duration_s {
        exact = exact.query(&[("duration", (seconds.round() as i64).to_string())]);
    }
    match json("lrclib", exact).await {
        Ok(v) => {
            if let Some(found) = pick(&v) {
                return Ok(found);
            }
        }
        Err(MetaError::NotFound) => {}
        Err(e) => return Err(e),
    }
    let v = json("lrclib", request("/search")).await?;
    v.as_array()
        .into_iter()
        .flatten()
        .find_map(pick)
        .or_else(|| list(&v, "results").iter().find_map(pick))
        .ok_or(MetaError::NotFound)
}

#[cfg(test)]
mod tests {
    #[test]
    fn synced_before_plain() {
        let both = serde_json::json!({"syncedLyrics": "[00:01.00] A", "plainLyrics": "A"});
        assert!(super::pick(&both).unwrap().synced);
        let plain = serde_json::json!({"syncedLyrics": null, "plainLyrics": "A"});
        assert!(!super::pick(&plain).unwrap().synced);
        let none = serde_json::json!({"instrumental": true, "plainLyrics": ""});
        assert_eq!(super::pick(&none), None);
    }
}
