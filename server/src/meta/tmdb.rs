//! The Movie Database (TMDB), Schnittstelle Version 3.

use super::{
    Art, Candidate, Details, EpisodeMeta, Keys, Kind, MetaError, MetaResult, Person, PersonInfo,
    id, json, list, text, year,
};
use crate::state::AppState;
use serde_json::Value;

/// So viele Darsteller übernimmt der Server je Titel
const MAX_CAST: usize = 20;

fn request(state: &AppState, keys: &Keys, path: &str) -> MetaResult<reqwest::RequestBuilder> {
    request_in(state, keys, path, keys.tmdb_language())
}

fn request_in(
    state: &AppState,
    keys: &Keys,
    path: &str,
    language: &str,
) -> MetaResult<reqwest::RequestBuilder> {
    let key = keys.tmdb().ok_or(MetaError::NoKey)?;
    let request = state
        .http
        .get(format!("{}{path}", state.cfg.tmdb_url))
        .query(&[("language", language)]);
    // Der lange Schlüssel („API Read Access Token“) gehört in die Kopfzeile, der kurze in
    // die Adresse
    Ok(if key.len() > 60 {
        request.bearer_auth(key)
    } else {
        request.query(&[("api_key", key)])
    })
}

fn part(kind: Kind) -> &'static str {
    match kind {
        Kind::Movie => "movie",
        Kind::Show => "tv",
    }
}

fn image(state: &AppState, size: &str, value: &Value, key: &str) -> Option<String> {
    Some(format!(
        "{}/{size}{}",
        state.cfg.tmdb_image_url,
        text(value, key)?
    ))
}

/// Logos liegen bei TMDB oft als SVG; der Bildrechner liefert sie unter `.png` als PNG.
fn logo_image(state: &AppState, size: &str, value: &Value) -> Option<String> {
    let path = text(value, "file_path")?;
    let path = match path.strip_suffix(".svg") {
        Some(stem) => format!("{stem}.png"),
        None => path,
    };
    Some(format!("{}/{size}{path}", state.cfg.tmdb_image_url))
}

/// Rang der Sprache eines Bilds: die eingestellte zuerst, dann Englisch, dann ohne
fn language_rank(language: Option<&str>, wanted: &str) -> i64 {
    match language {
        Some(l) if l == wanted => 0,
        Some("en") => 1,
        None => 2,
        _ => 3,
    }
}

/// Das Logo in der passenden Sprache mit der besten Bewertung.
fn logo(state: &AppState, v: &Value, wanted: &str) -> Option<String> {
    let logos = list(v.get("images")?, "logos");
    let best = logos.iter().min_by(|a, b| {
        let rank = |p: &Value| language_rank(p.get("iso_639_1").and_then(Value::as_str), wanted);
        let score = |p: &Value| p.get("vote_average").and_then(Value::as_f64).unwrap_or(0.0);
        rank(a).cmp(&rank(b)).then(score(b).total_cmp(&score(a)))
    })?;
    logo_image(state, "w500", best)
}

/// Bilder in der eingestellten Sprache, auf Englisch und ohne Schrift
fn images_in(keys: &Keys) -> String {
    format!("{},en,null", keys.code())
}

fn title_of(v: &Value) -> Option<String> {
    text(v, "title").or_else(|| text(v, "name"))
}

fn date_of(v: &Value) -> Option<String> {
    text(v, "release_date").or_else(|| text(v, "first_air_date"))
}

fn candidate(state: &AppState, v: &Value) -> Option<Candidate> {
    Some(Candidate {
        source: "tmdb",
        id: id(v, "id")?,
        title: title_of(v)?,
        original_title: text(v, "original_title").or_else(|| text(v, "original_name")),
        year: year(date_of(v).as_deref()),
        plot: text(v, "overview"),
        image: image(state, "w185", v, "poster_path"),
    })
}

pub async fn search(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    query: &str,
    year: Option<i64>,
) -> MetaResult<Vec<Candidate>> {
    let year_key = match kind {
        Kind::Movie => "year",
        Kind::Show => "first_air_date_year",
    };
    let mut request = request(state, keys, &format!("/search/{}", part(kind)))?
        .query(&[("query", query), ("include_adult", "false")]);
    if let Some(year) = year {
        request = request.query(&[(year_key, year)]);
    }
    let found = json("tmdb", request).await?;
    Ok(list(&found, "results")
        .iter()
        .filter_map(|v| candidate(state, v))
        .take(10)
        .collect())
}

/// Der Titel zu einer fremden Nummer (`imdb_id` oder `tvdb_id`).
pub async fn find(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    source: &str,
    external: &str,
) -> MetaResult<Details> {
    let found = json(
        "tmdb",
        request(state, keys, &format!("/find/{external}"))?.query(&[("external_source", source)]),
    )
    .await?;
    let results = match kind {
        Kind::Movie => "movie_results",
        Kind::Show => "tv_results",
    };
    let first = list(&found, results)
        .first()
        .and_then(|v| id(v, "id"))
        .ok_or(MetaError::NotFound)?;
    details(state, keys, kind, &first).await
}

/// Deutsche Altersfreigabe: bei Filmen je Veröffentlichung, bei Serien eine je Land.
fn german_age(v: &Value, kind: Kind) -> Option<i64> {
    let (block, country) = match kind {
        Kind::Movie => ("release_dates", "DE"),
        Kind::Show => ("content_ratings", "DE"),
    };
    let entry = list(v.get(block)?, "results")
        .into_iter()
        .find(|r| r.get("iso_3166_1").and_then(Value::as_str) == Some(country))?;
    match kind {
        Kind::Movie => list(&entry, "release_dates")
            .iter()
            .find_map(|r| super::age(&text(r, "certification")?)),
        Kind::Show => super::age(&text(&entry, "rating")?),
    }
}

fn people(state: &AppState, v: &Value) -> Vec<Person> {
    let mut out = Vec::new();
    // Regie, Buch und Erfinder mit Bild und Nummer, damit auch zu ihnen Lebensdaten und
    // Biografie gezeigt werden können
    let crew_person = |kind: &str, c: &Value| {
        Some(Person {
            kind: kind.into(),
            name: text(c, "name")?,
            role: None,
            image: image(state, "w185", c, "profile_path"),
            episodes: None,
            tmdb_id: id(c, "id"),
        })
    };
    for creator in list(v, "created_by") {
        out.extend(crew_person("creator", &creator));
    }
    let Some(credits) = v.get("credits") else {
        return out;
    };
    let crew = list(credits, "crew");
    let job = |kind: &str, wanted: &dyn Fn(&Value) -> bool, max: usize| -> Vec<Person> {
        crew.iter()
            .filter(|c| wanted(c))
            .filter_map(|c| crew_person(kind, c))
            .take(max)
            .collect()
    };
    out.extend(job(
        "director",
        &|c| c.get("job").and_then(Value::as_str) == Some("Director"),
        3,
    ));
    out.extend(job(
        "writer",
        &|c| c.get("department").and_then(Value::as_str) == Some("Writing"),
        3,
    ));
    // Serien nennen ihre Besetzung über alle Staffeln, samt der Zahl der Folgen
    let whole_run = list(v.get("aggregate_credits").unwrap_or(&Value::Null), "cast");
    if !whole_run.is_empty() {
        out.extend(whole_run.iter().take(MAX_CAST).filter_map(|c| {
            Some(Person {
                kind: "actor".into(),
                name: text(c, "name")?,
                role: list(c, "roles").first().and_then(|r| text(r, "character")),
                image: image(state, "w185", c, "profile_path"),
                episodes: c.get("total_episode_count").and_then(Value::as_i64),
                tmdb_id: id(c, "id"),
            })
        }));
        return out;
    }
    out.extend(list(credits, "cast").iter().take(MAX_CAST).filter_map(|c| {
        Some(Person {
            kind: "actor".into(),
            name: text(c, "name")?,
            role: text(c, "character"),
            image: image(state, "w185", c, "profile_path"),
            episodes: None,
            tmdb_id: id(c, "id"),
        })
    }));
    out
}

/// Lebensdaten und Biografie einer Person. Fehlt die Biografie in der eingestellten
/// Sprache, gilt die englische.
pub async fn person(state: &AppState, keys: &Keys, tmdb_id: &str) -> MetaResult<PersonInfo> {
    let path = format!("/person/{tmdb_id}");
    let v = json("tmdb", request(state, keys, &path)?).await?;
    let bio = match text(&v, "biography") {
        Some(bio) => Some(bio),
        None if keys.code() != "en" => text(
            &json("tmdb", request_in(state, keys, &path, "en-US")?).await?,
            "biography",
        ),
        None => None,
    };
    Ok(PersonInfo {
        birthday: text(&v, "birthday"),
        deathday: text(&v, "deathday"),
        place: text(&v, "place_of_birth"),
        bio,
    })
}

/// Das am besten bewertete Plakat ohne Schriftzug (bei TMDB: ohne Sprache).
fn textless(state: &AppState, v: &Value) -> Option<String> {
    let posters = list(v.get("images")?, "posters");
    let best = posters
        .iter()
        .filter(|p| p.get("iso_639_1").is_some_and(Value::is_null))
        .max_by(|a, b| {
            let score = |p: &Value| p.get("vote_average").and_then(Value::as_f64).unwrap_or(0.0);
            score(a).total_cmp(&score(b))
        })?;
    image(state, "w780", best, "file_path")
}

fn trailer(v: &Value, wanted: &str) -> Option<String> {
    let videos = list(v.get("videos")?, "results");
    let trailers: Vec<&Value> = videos
        .iter()
        .filter(|t| {
            t.get("site").and_then(Value::as_str) == Some("YouTube")
                && t.get("type").and_then(Value::as_str) == Some("Trailer")
        })
        .collect();
    let pick = trailers
        .iter()
        .find(|t| t.get("iso_639_1").and_then(Value::as_str) == Some(wanted))
        .or(trailers.first())?;
    let key = text(pick, "key")?;
    // Nur die Zeichen einer YouTube-Kennung, damit nichts Fremdes in der Adresse landet
    key.bytes()
        .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
        .then(|| format!("https://www.youtube.com/watch?v={key}"))
}

pub async fn details(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    tmdb_id: &str,
) -> MetaResult<Details> {
    let extras = match kind {
        Kind::Movie => "credits,images,videos,external_ids,release_dates",
        Kind::Show => "credits,aggregate_credits,images,videos,external_ids,content_ratings",
    };
    let v = json(
        "tmdb",
        request(state, keys, &format!("/{}/{tmdb_id}", part(kind)))?.query(&[
            ("append_to_response", extras),
            ("include_image_language", &images_in(keys)),
            ("include_video_language", &format!("{},en", keys.code())),
        ]),
    )
    .await?;
    let names = |key: &str| {
        list(&v, key)
            .iter()
            .filter_map(|g| text(g, "name"))
            .collect::<Vec<_>>()
    };
    let premiered = date_of(&v);
    let mut ratings = std::collections::BTreeMap::new();
    if v.get("vote_count").and_then(Value::as_i64).unwrap_or(0) > 0
        && let Some(score) = v.get("vote_average").and_then(Value::as_f64)
    {
        ratings.insert("tmdb".to_owned(), (score * 10.0).round() / 10.0);
    }
    let external = v.get("external_ids").cloned().unwrap_or(Value::Null);
    // Nur Serien tragen `status`: beendet oder abgesetzt, sonst läuft sie noch
    let ended = (kind == Kind::Show)
        .then(|| text(&v, "status"))
        .flatten()
        .map(|status| matches!(status.as_str(), "Ended" | "Canceled"));
    Ok(Details {
        source: "tmdb",
        id: tmdb_id.to_owned(),
        ended,
        end_year: year(text(&v, "last_air_date").as_deref()),
        title: title_of(&v),
        original_title: text(&v, "original_title").or_else(|| text(&v, "original_name")),
        year: year(premiered.as_deref()),
        plot: text(&v, "overview"),
        tagline: text(&v, "tagline"),
        age: german_age(&v, kind),
        runtime_min: v
            .get("runtime")
            .and_then(Value::as_i64)
            .or_else(|| list(&v, "episode_run_time").first()?.as_i64())
            .filter(|m| *m > 0),
        premiered,
        genres: names("genres"),
        studios: names("production_companies").into_iter().take(3).collect(),
        ratings,
        people: people(state, &v),
        poster: image(state, "w780", &v, "poster_path"),
        textless: textless(state, &v),
        backdrop: image(state, "w1280", &v, "backdrop_path"),
        logo: logo(state, &v, keys.code()),
        trailer: trailer(&v, keys.code()),
        tmdb_id: Some(tmdb_id.to_owned()),
        imdb_id: text(&v, "imdb_id").or_else(|| text(&external, "imdb_id")),
        tvdb_id: id(&external, "tvdb_id"),
        season_posters: list(&v, "seasons")
            .iter()
            .filter_map(|s| {
                Some((
                    s.get("season_number")?.as_i64()?,
                    image(state, "w780", s, "poster_path")?,
                ))
            })
            .collect(),
        seasons: v.get("number_of_seasons").and_then(Value::as_i64),
    })
}

pub async fn episodes(
    state: &AppState,
    keys: &Keys,
    tmdb_id: &str,
    seasons: &[i64],
) -> MetaResult<Vec<EpisodeMeta>> {
    let mut out = Vec::new();
    for season in seasons {
        let found = match json(
            "tmdb",
            request(state, keys, &format!("/tv/{tmdb_id}/season/{season}"))?,
        )
        .await
        {
            Ok(found) => found,
            // Eine Staffel, die TMDB nicht kennt, hält die anderen nicht auf
            Err(MetaError::NotFound) => continue,
            Err(e) => return Err(e),
        };
        out.extend(list(&found, "episodes").iter().filter_map(|e| {
            Some(EpisodeMeta {
                season: *season,
                episode: e.get("episode_number")?.as_i64()?,
                name: text(e, "name"),
                plot: text(e, "overview"),
                aired: text(e, "air_date"),
                still: image(state, "w300", e, "still_path"),
            })
        }));
    }
    Ok(out)
}

/// Alle Plakate oder Hintergrundbilder eines Titels, deutsche zuerst, dann englische,
/// dann die ohne Schrift; innerhalb einer Sprache die beliebtesten vorn.
pub async fn pictures(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    tmdb_id: &str,
    art: Art,
) -> MetaResult<Vec<super::Picture>> {
    let path = format!("/{}/{tmdb_id}/images", part(kind));
    listed(state, keys, &path, art).await
}

/// Die Cover einer Staffel.
pub async fn season_pictures(
    state: &AppState,
    keys: &Keys,
    tmdb_id: &str,
    season: i64,
) -> MetaResult<Vec<super::Picture>> {
    let path = format!("/tv/{tmdb_id}/season/{season}/images");
    listed(state, keys, &path, Art::Poster).await
}

async fn listed(
    state: &AppState,
    keys: &Keys,
    path: &str,
    art: Art,
) -> MetaResult<Vec<super::Picture>> {
    let v = json(
        "tmdb",
        request(state, keys, path)?.query(&[("include_image_language", images_in(keys))]),
    )
    .await?;
    let (key, small) = match art {
        Art::Backdrop => ("backdrops", "w780"),
        Art::Poster => ("posters", "w342"),
        Art::Logo => ("logos", "w300"),
    };
    let mut found: Vec<(i64, super::Picture)> = list(&v, key)
        .iter()
        .filter_map(|p| {
            let language = text(p, "iso_639_1");
            let rank = match language.as_deref() {
                Some("de") => 0,
                Some("en") => 1,
                _ => 2,
            };
            Some((
                rank,
                super::Picture {
                    source: "tmdb",
                    url: match art {
                        Art::Logo => logo_image(state, "w500", p)?,
                        _ => image(state, "original", p, "file_path")?,
                    },
                    preview: match art {
                        Art::Logo => logo_image(state, small, p)?,
                        _ => image(state, small, p, "file_path")?,
                    },
                    language,
                    width: p.get("width").and_then(Value::as_i64).unwrap_or(0),
                    height: p.get("height").and_then(Value::as_i64).unwrap_or(0),
                },
            ))
        })
        .collect();
    // Die Quelle liefert schon nach Beliebtheit; das stabile Sortieren behält das bei
    found.sort_by_key(|(rank, _)| *rank);
    Ok(found.into_iter().map(|(_, p)| p).take(60).collect())
}
