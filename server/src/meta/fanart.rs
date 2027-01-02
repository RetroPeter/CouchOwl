//! fanart.tv: Logos, Hintergründe und Plakate für Filme (TMDB-Nummer) und Serien
//! (TheTVDB-Nummer), Hintergründe und Logos von Künstlern (MusicBrainz-Nummer). Braucht
//! einen kostenlosen Schlüssel von fanart.tv.

use super::{Art, Keys, Kind, MetaError, MetaResult, Picture, list, text};
use crate::probe::is_mbid;
use crate::state::AppState;
use serde_json::Value;

pub const SOURCE: &str = "fanart";

async fn get(state: &AppState, keys: &Keys, path: &str) -> MetaResult<Value> {
    let key = keys.fanart().ok_or(MetaError::NoKey)?;
    super::json(
        "fanart",
        state
            .http
            .get(format!("{}{path}", state.cfg.fanart_url))
            .query(&[("api_key", key)]),
    )
    .await
}

/// Die Listen einer Antwort für eine Art Bild, mit der Größe, die fanart.tv für sie vorgibt
fn kinds(kind: Kind, art: Art) -> &'static [(&'static str, i64, i64)] {
    match (kind, art) {
        (Kind::Movie, Art::Logo) => &[("hdmovielogo", 800, 310), ("movielogo", 400, 155)],
        (Kind::Movie, Art::Backdrop) => &[("moviebackground", 1920, 1080)],
        (Kind::Movie, Art::Poster) => &[("movieposter", 1000, 1426)],
        (Kind::Show, Art::Logo) => &[("hdtvlogo", 800, 310), ("clearlogo", 400, 155)],
        (Kind::Show, Art::Backdrop) => &[("showbackground", 1920, 1080)],
        (Kind::Show, Art::Poster) => &[("tvposter", 1000, 1426)],
    }
}

/// „00“ heißt bei fanart.tv: ohne Schrift
fn language(v: &Value) -> Option<String> {
    text(v, "lang").filter(|l| l != "00" && !l.is_empty())
}

/// Bilder aus den Listen `keys`: die eingestellte Sprache zuerst, dann Englisch, dann ohne
/// Schrift, innerhalb davon die beliebtesten
fn pictures(v: &Value, keys: &[(&str, i64, i64)], wanted: &str) -> Vec<Picture> {
    let mut found: Vec<(i64, i64, Picture)> = Vec::new();
    for (key, width, height) in keys {
        for p in list(v, key) {
            let Some(url) = text(&p, "url").filter(|u| u.starts_with("https://")) else {
                continue;
            };
            let language = language(&p);
            let rank = match language.as_deref() {
                Some(l) if l == wanted => 0,
                Some("en") => 1,
                None => 2,
                _ => 3,
            };
            let likes = super::id(&p, "likes")
                .and_then(|l| l.parse().ok())
                .unwrap_or(0);
            found.push((
                rank,
                -likes,
                Picture {
                    source: SOURCE,
                    preview: url.clone(),
                    url,
                    language,
                    width: *width,
                    height: *height,
                },
            ));
        }
    }
    found.sort_by_key(|(rank, likes, _)| (*rank, *likes));
    found.into_iter().map(|(_, _, p)| p).collect()
}

/// Bilder eines Films oder einer Serie. Filme über die TMDB-Nummer, Serien über TheTVDB.
pub async fn title_pictures(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    id: &str,
    art: Art,
) -> MetaResult<Vec<Picture>> {
    if id.is_empty() || !id.bytes().all(|b| b.is_ascii_digit()) {
        return Err(MetaError::NotFound);
    }
    let path = match kind {
        Kind::Movie => format!("/movies/{id}"),
        Kind::Show => format!("/tv/{id}"),
    };
    let v = get(state, keys, &path).await?;
    Ok(pictures(&v, kinds(kind, art), keys.code()))
}

/// Das beste Logo eines Titels, für Lücken beim Abgleich
pub async fn best_logo(state: &AppState, keys: &Keys, kind: Kind, id: &str) -> Option<String> {
    title_pictures(state, keys, kind, id, Art::Logo)
        .await
        .ok()?
        .into_iter()
        .next()
        .map(|p| p.url)
}

/// Hintergrund und Logo eines Künstlers
pub async fn artist(
    state: &AppState,
    keys: &Keys,
    mbid: &str,
) -> MetaResult<(Option<String>, Option<String>, Option<String>)> {
    if !is_mbid(mbid) {
        return Err(MetaError::NotFound);
    }
    let v = get(state, keys, &format!("/music/{mbid}")).await?;
    let first =
        |keys: &[(&str, i64, i64)]| pictures(&v, keys, "").into_iter().next().map(|p| p.url);
    Ok((
        first(&[("artistbackground", 1920, 1080)]),
        first(&[("hdmusiclogo", 800, 310), ("musiclogo", 400, 155)]),
        first(&[("artistthumb", 1000, 1000)]),
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn order_by_language_then_likes() {
        let v = serde_json::json!({
            "hdmovielogo": [
                {"url": "https://assets.fanart.tv/a.png", "lang": "en", "likes": "9"},
                {"url": "https://assets.fanart.tv/b.png", "lang": "de", "likes": "1"},
                {"url": "https://assets.fanart.tv/c.png", "lang": "00", "likes": "5"},
                {"url": "http://unsicher/d.png", "lang": "de", "likes": "50"}
            ],
            "movielogo": [{"url": "https://assets.fanart.tv/e.png", "lang": "de", "likes": "3"}]
        });
        let found = pictures(&v, kinds(Kind::Movie, Art::Logo), "de");
        let urls: Vec<&str> = found.iter().map(|p| p.url.as_str()).collect();
        assert_eq!(
            urls,
            [
                "https://assets.fanart.tv/e.png",
                "https://assets.fanart.tv/b.png",
                "https://assets.fanart.tv/a.png",
                "https://assets.fanart.tv/c.png"
            ]
        );
        assert_eq!(found[3].language, None);
        assert_eq!((found[1].width, found[0].width), (800, 400));
    }
}
