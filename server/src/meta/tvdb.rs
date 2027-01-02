//! TheTVDB, Schnittstelle Version 4. Der Schlüssel gehört zum Projekt; verlangt er ein
//! Abo des Nutzers, kommt dessen Nummer (PIN) dazu.

use super::{
    Art, Candidate, Details, EpisodeMeta, Keys, Kind, MetaError, MetaResult, Person, id, json,
    list, text, year,
};
use crate::state::AppState;
use serde_json::{Value, json as object};

/// Mehr Seiten mit Folgen fragt der Server nicht ab (je Seite 500 Folgen)
const MAX_PAGES: usize = 10;

/// Meldet sich an und merkt sich das Token, solange Schlüssel und PIN dieselben sind.
async fn token(state: &AppState, keys: &Keys, fresh: bool) -> MetaResult<String> {
    let key = keys.tvdb().ok_or(MetaError::NoKey)?;
    let pin = keys.tvdb_pin.trim();
    let owner = crate::auth::digest(&format!("{key}\n{pin}"));
    let mut cache = state.tvdb_token.lock().await;
    if !fresh
        && let Some((known, token)) = cache.as_ref()
        && *known == owner
    {
        return Ok(token.clone());
    }
    let mut body = object!({ "apikey": key });
    if !pin.is_empty() {
        body["pin"] = pin.into();
    }
    let answer = json(
        "tvdb",
        state
            .http
            .post(format!("{}/login", state.cfg.tvdb_url))
            .json(&body),
    )
    .await?;
    let token = answer
        .get("data")
        .and_then(|d| text(d, "token"))
        .ok_or(MetaError::InvalidKey)?;
    *cache = Some((owner, token.clone()));
    Ok(token)
}

/// Ruft `path` ab. Ein abgelaufenes Token wird einmal erneuert.
async fn get(
    state: &AppState,
    keys: &Keys,
    path: &str,
    query: &[(&str, String)],
) -> MetaResult<Value> {
    let mut fresh = false;
    loop {
        let token = token(state, keys, fresh).await?;
        let answer = json(
            "tvdb",
            state
                .http
                .get(format!("{}{path}", state.cfg.tvdb_url))
                .bearer_auth(token)
                .query(query),
        )
        .await;
        match answer {
            Err(MetaError::InvalidKey) if !fresh => fresh = true,
            other => return other,
        }
    }
}

/// Der Text in der gewünschten Sprache aus `{"deu": "…", "eng": "…"}`
fn translated(value: &Value, key: &str, language: &str) -> Option<String> {
    text(value.get(key)?, language)
}

pub async fn search(
    state: &AppState,
    keys: &Keys,
    query: &str,
    year: Option<i64>,
) -> MetaResult<Vec<Candidate>> {
    let mut params = vec![
        ("query", query.to_owned()),
        ("type", "series".to_owned()),
        ("limit", "10".to_owned()),
    ];
    if let Some(year) = year {
        params.push(("year", year.to_string()));
    }
    let found = get(state, keys, "/search", &params).await?;
    let language = keys.tvdb_language();
    Ok(list(&found, "data")
        .iter()
        .filter_map(|v| {
            Some(Candidate {
                source: "tvdb",
                id: id(v, "tvdb_id")?,
                title: translated(v, "translations", language).or_else(|| text(v, "name"))?,
                original_title: text(v, "name"),
                year: text(v, "year").and_then(|y| y.parse().ok()),
                plot: translated(v, "overviews", language).or_else(|| text(v, "overview")),
                image: text(v, "image_url").or_else(|| text(v, "thumbnail")),
            })
        })
        .collect())
}

/// Name oder Beschreibung in der gewünschten Sprache aus dem Block `translations`
fn translation(v: &Value, block: &str, field: &str, language: &str) -> Option<String> {
    list(v.get("translations")?, block)
        .iter()
        .find(|t| t.get("language").and_then(Value::as_str) == Some(language))
        .and_then(|t| text(t, field))
}

/// Art des Logos bei TheTVDB (ClearLogo)
const fn logo_type(kind: Kind) -> i64 {
    match kind {
        Kind::Show => 23,
        Kind::Movie => 25,
    }
}

/// Das Logo in der eingestellten Sprache, sonst Englisch, sonst das beste
fn logo(v: &Value, kind: Kind, language: &str) -> Option<String> {
    list(v, "artworks")
        .iter()
        .filter(|a| a.get("type").and_then(Value::as_i64) == Some(logo_type(kind)))
        .min_by_key(|a| {
            let rank = match a.get("language").and_then(Value::as_str) {
                Some(l) if l == language => 0,
                Some("eng") => 1,
                _ => 2,
            };
            (rank, -a.get("score").and_then(Value::as_i64).unwrap_or(0))
        })
        .and_then(|a| text(a, "image"))
}

fn artwork(v: &Value, kind: i64, textless: bool) -> Option<String> {
    list(v, "artworks")
        .iter()
        .filter(|a| a.get("type").and_then(Value::as_i64) == Some(kind))
        .filter(|a| !textless || a.get("language").is_none_or(Value::is_null))
        .max_by_key(|a| a.get("score").and_then(Value::as_i64).unwrap_or(0))
        .and_then(|a| text(a, "image"))
}

pub async fn details(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    tvdb_id: &str,
) -> MetaResult<Details> {
    let (part, poster_type, backdrop_type) = match kind {
        Kind::Show => ("series", 2, 3),
        Kind::Movie => ("movies", 14, 15),
    };
    let answer = get(
        state,
        keys,
        &format!("/{part}/{tvdb_id}/extended"),
        &[("meta", "translations".to_owned())],
    )
    .await?;
    let v = answer.get("data").ok_or(MetaError::NotFound)?;
    let language = keys.tvdb_language();
    let premiered = text(v, "firstAired").or_else(|| text(v.get("first_release")?, "date"));
    let remote = |source: &str| {
        list(v, "remoteIds")
            .iter()
            .find(|r| {
                r.get("sourceName")
                    .and_then(Value::as_str)
                    .is_some_and(|s| s.eq_ignore_ascii_case(source))
            })
            .and_then(|r| id(r, "id"))
    };
    let mut people: Vec<(i64, Person)> = list(v, "characters")
        .iter()
        .filter_map(|c| {
            let kind = match c.get("peopleType")?.as_str()? {
                "Actor" => "actor",
                "Director" => "director",
                "Writer" => "writer",
                "Creator" => "creator",
                _ => return None,
            };
            Some((
                c.get("sort").and_then(Value::as_i64).unwrap_or(i64::MAX),
                Person {
                    kind: kind.into(),
                    name: text(c, "personName")?,
                    role: text(c, "name").filter(|_| kind == "actor"),
                    image: text(c, "personImgURL").or_else(|| text(c, "image")),
                    episodes: None,
                    tmdb_id: None,
                },
            ))
        })
        .collect();
    people.sort_by_key(|(sort, _)| *sort);
    let studios = match kind {
        Kind::Show => v
            .get("originalNetwork")
            .and_then(|n| text(n, "name"))
            .into_iter()
            .collect(),
        Kind::Movie => v
            .get("companies")
            .map(|c| {
                list(c, "studio")
                    .iter()
                    .filter_map(|s| text(s, "name"))
                    .take(3)
                    .collect()
            })
            .unwrap_or_default(),
    };
    Ok(Details {
        source: "tvdb",
        id: tvdb_id.to_owned(),
        // „Ended“, „Continuing“ oder „Upcoming“; Filme haben andere Werte und zählen nicht
        ended: v
            .get("status")
            .and_then(|s| text(s, "name"))
            .and_then(|name| match name.as_str() {
                "Ended" => Some(true),
                "Continuing" | "Upcoming" => Some(false),
                _ => None,
            })
            .filter(|_| kind == Kind::Show),
        end_year: year(text(v, "lastAired").as_deref()),
        title: translation(v, "nameTranslations", "name", language).or_else(|| text(v, "name")),
        original_title: text(v, "name"),
        year: text(v, "year")
            .and_then(|y| y.parse().ok())
            .or_else(|| year(premiered.as_deref())),
        plot: translation(v, "overviewTranslations", "overview", language)
            .or_else(|| text(v, "overview")),
        tagline: None,
        age: list(v, "contentRatings")
            .iter()
            .find(|r| r.get("country").and_then(Value::as_str) == Some("deu"))
            .and_then(|r| super::age(&text(r, "name")?)),
        runtime_min: v
            .get("averageRuntime")
            .or_else(|| v.get("runtime"))
            .and_then(Value::as_i64)
            .filter(|m| *m > 0),
        premiered,
        genres: list(v, "genres")
            .iter()
            .filter_map(|g| text(g, "name"))
            .collect(),
        studios,
        ratings: Default::default(),
        people: people.into_iter().map(|(_, p)| p).take(30).collect(),
        poster: artwork(v, poster_type, false).or_else(|| text(v, "image")),
        textless: artwork(v, poster_type, true),
        backdrop: artwork(v, backdrop_type, false),
        logo: logo(v, kind, language),
        trailer: list(v, "trailers")
            .iter()
            .find_map(|t| text(t, "url"))
            .filter(|url| url.starts_with("https://")),
        tmdb_id: remote("TheMovieDB.com"),
        imdb_id: remote("IMDB"),
        tvdb_id: Some(tvdb_id.to_owned()),
        season_posters: list(v, "seasons")
            .iter()
            .filter(|s| aired_order(s))
            .filter_map(|s| Some((s.get("number")?.as_i64()?, text(s, "image")?)))
            .collect(),
        seasons: Some(
            list(v, "seasons")
                .iter()
                .filter(|s| aired_order(s))
                .filter(|s| s.get("number").and_then(Value::as_i64).unwrap_or(0) > 0)
                .count() as i64,
        )
        .filter(|n| *n > 0),
    })
}

/// Alle Folgen einer Serie in der Reihenfolge der Ausstrahlung.
pub async fn episodes(
    state: &AppState,
    keys: &Keys,
    tvdb_id: &str,
) -> MetaResult<Vec<EpisodeMeta>> {
    let language = keys.tvdb_language();
    let mut out = Vec::new();
    for page in 0..MAX_PAGES {
        let answer = get(
            state,
            keys,
            &format!("/series/{tvdb_id}/episodes/default/{language}"),
            &[("page", page.to_string())],
        )
        .await?;
        let episodes = answer
            .get("data")
            .map(|d| list(d, "episodes"))
            .unwrap_or_default();
        out.extend(episodes.iter().filter_map(|e| {
            Some(EpisodeMeta {
                season: e.get("seasonNumber")?.as_i64()?,
                episode: e.get("number")?.as_i64()?,
                name: text(e, "name"),
                plot: text(e, "overview"),
                aired: text(e, "aired"),
                still: text(e, "image"),
            })
        }));
        let more = answer
            .get("links")
            .is_some_and(|l| text(l, "next").is_some());
        if episodes.is_empty() || !more {
            break;
        }
    }
    Ok(out)
}

/// Alle Plakate oder Hintergrundbilder eines Titels bei TheTVDB.
pub async fn pictures(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    tvdb_id: &str,
    art: Art,
) -> MetaResult<Vec<super::Picture>> {
    let (part, wanted) = match (kind, art) {
        (Kind::Show, Art::Poster) => ("series", 2),
        (Kind::Show, Art::Backdrop) => ("series", 3),
        (Kind::Movie, Art::Poster) => ("movies", 14),
        (Kind::Movie, Art::Backdrop) => ("movies", 15),
        (_, Art::Logo) => (
            if kind == Kind::Show {
                "series"
            } else {
                "movies"
            },
            logo_type(kind),
        ),
    };
    let answer = get(state, keys, &format!("/{part}/{tvdb_id}/extended"), &[]).await?;
    let v = answer.get("data").ok_or(MetaError::NotFound)?;
    let wanted = |a: &&Value| a.get("type").and_then(Value::as_i64) == Some(wanted);
    Ok(shots(list(v, "artworks").iter().filter(wanted)))
}

/// Die Cover einer Staffel in der Reihenfolge der Ausstrahlung. TheTVDB führt jede Staffel
/// als eigenen Eintrag; ihre Nummer dort steht in der Liste der Serie.
pub async fn season_pictures(
    state: &AppState,
    keys: &Keys,
    tvdb_id: &str,
    season: i64,
) -> MetaResult<Vec<super::Picture>> {
    let series = get(state, keys, &format!("/series/{tvdb_id}/extended"), &[]).await?;
    let id = list(series.get("data").ok_or(MetaError::NotFound)?, "seasons")
        .iter()
        .find(|s| aired_order(s) && s.get("number").and_then(Value::as_i64) == Some(season))
        .and_then(|s| s.get("id").and_then(Value::as_i64))
        .ok_or(MetaError::NotFound)?;
    let answer = get(state, keys, &format!("/seasons/{id}/extended"), &[]).await?;
    let v = answer.get("data").ok_or(MetaError::NotFound)?;
    Ok(shots(list(v, "artwork").iter()))
}

/// TheTVDB führt jede Staffel mehrfach (Ausstrahlung, DVD, absolut); hier zählt die Ausstrahlung
fn aired_order(season: &Value) -> bool {
    season.pointer("/type/type").and_then(Value::as_str) == Some("official")
}

fn shots<'a>(artworks: impl Iterator<Item = &'a Value>) -> Vec<super::Picture> {
    artworks
        .filter_map(|a| {
            let url = text(a, "image")?;
            Some(super::Picture {
                source: "tvdb",
                preview: text(a, "thumbnail").unwrap_or_else(|| url.clone()),
                url,
                // TheTVDB nennt Sprachen mit drei Buchstaben
                language: text(a, "language").map(|l| match l.as_str() {
                    "deu" => "de".to_owned(),
                    "eng" => "en".to_owned(),
                    _ => l,
                }),
                width: a.get("width").and_then(Value::as_i64).unwrap_or(0),
                height: a.get("height").and_then(Value::as_i64).unwrap_or(0),
            })
        })
        .take(60)
        .collect()
}
