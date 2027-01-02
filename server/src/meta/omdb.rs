//! OMDb: Bewertungen von IMDb, Rotten Tomatoes und Metacritic, dazu eine Suche nach
//! IMDb-Nummern. Die Texte dort sind englisch.

use super::{Candidate, Details, Keys, Kind, MetaError, MetaResult, Person, list, text, year};
use crate::state::AppState;
use serde_json::Value;

async fn get(state: &AppState, keys: &Keys, query: &[(&str, String)]) -> MetaResult<Value> {
    let key = keys.omdb().ok_or(MetaError::NoKey)?;
    let response = state
        .http
        .get(format!("{}/", state.cfg.omdb_url))
        .query(&[("apikey", key)])
        .query(query)
        .send()
        .await
        .map_err(|_| MetaError::Unreachable)?;
    let status = response.status().as_u16();
    let answer: Value = response.json().await.unwrap_or_default();
    // OMDb meldet Fehler als Text, mit Status 200 oder 401. Auch das verbrauchte Tageslimit
    // kommt mit 401; nur der Text unterscheidet es vom falschen Schlüssel.
    if answer.get("Response").and_then(Value::as_str) == Some("False") {
        let error = text(&answer, "Error").unwrap_or_default().to_lowercase();
        return Err(if error.contains("limit") {
            MetaError::RateLimited("omdb")
        } else if error.contains("api key") {
            MetaError::InvalidKey
        } else {
            MetaError::NotFound
        });
    }
    match status {
        200..=299 => Ok(answer),
        401 | 403 => Err(MetaError::InvalidKey),
        429 => Err(MetaError::RateLimited("omdb")),
        _ => Err(MetaError::Unreachable),
    }
}

fn poster(v: &Value) -> Option<String> {
    text(v, "Poster").filter(|url| url.starts_with("https://"))
}

pub async fn search(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    query: &str,
    wanted_year: Option<i64>,
) -> MetaResult<Vec<Candidate>> {
    let kind = match kind {
        Kind::Movie => "movie",
        Kind::Show => "series",
    };
    let mut params = vec![("s", query.to_owned()), ("type", kind.to_owned())];
    if let Some(y) = wanted_year {
        params.push(("y", y.to_string()));
    }
    let found = get(state, keys, &params).await?;
    Ok(list(&found, "Search")
        .iter()
        .filter_map(|v| {
            Some(Candidate {
                source: "omdb",
                id: text(v, "imdbID")?,
                title: text(v, "Title")?,
                original_title: None,
                year: year(text(v, "Year").as_deref()),
                plot: None,
                image: poster(v),
            })
        })
        .take(10)
        .collect())
}

/// „8.1/10“, „95%“, „96/100“ → die Zahl davor
fn number(value: &str) -> Option<f64> {
    value
        .split(['/', '%'])
        .next()?
        .trim()
        .parse()
        .ok()
        .filter(|n: &f64| n.is_finite())
}

fn names(v: &Value, key: &str, kind: &str, max: usize) -> Vec<Person> {
    text(v, key)
        .unwrap_or_default()
        .split(',')
        .map(str::trim)
        .filter(|n| !n.is_empty())
        .take(max)
        .map(|name| Person {
            kind: kind.into(),
            name: name.to_owned(),
            role: None,
            image: None,
            episodes: None,
            tmdb_id: None,
        })
        .collect()
}

pub async fn details(state: &AppState, keys: &Keys, imdb_id: &str) -> MetaResult<Details> {
    let v = get(
        state,
        keys,
        &[("i", imdb_id.to_owned()), ("plot", "full".to_owned())],
    )
    .await?;
    let mut ratings = std::collections::BTreeMap::new();
    for rating in list(&v, "Ratings") {
        let source = match rating.get("Source").and_then(Value::as_str) {
            Some("Internet Movie Database") => "imdb",
            Some("Rotten Tomatoes") => "rt",
            Some("Metacritic") => "metacritic",
            _ => continue,
        };
        if let Some(value) = text(&rating, "Value").as_deref().and_then(number) {
            ratings.insert(source.to_owned(), value);
        }
    }
    if let Some(value) = text(&v, "imdbRating").as_deref().and_then(number) {
        ratings.insert("imdb".to_owned(), value);
    }
    let mut people = names(&v, "Director", "director", 3);
    people.extend(names(&v, "Writer", "writer", 3));
    people.extend(names(&v, "Actors", "actor", 10));
    let split = |key: &str| -> Vec<String> {
        text(&v, key)
            .unwrap_or_default()
            .split(',')
            .map(|s| s.trim().to_owned())
            .filter(|s| !s.is_empty())
            .collect()
    };
    Ok(Details {
        source: "omdb",
        id: imdb_id.to_owned(),
        title: text(&v, "Title"),
        original_title: None,
        year: year(text(&v, "Year").as_deref()),
        plot: text(&v, "Plot"),
        tagline: None,
        // „Rated“ ist die amerikanische Freigabe und sagt nichts über die deutsche
        age: None,
        runtime_min: text(&v, "Runtime")
            .and_then(|r| r.split_whitespace().next()?.parse().ok())
            .filter(|m| *m > 0),
        premiered: None,
        genres: split("Genre"),
        studios: split("Production").into_iter().take(3).collect(),
        ratings,
        people,
        poster: poster(&v),
        textless: None,
        backdrop: None,
        logo: None,
        trailer: None,
        tmdb_id: None,
        imdb_id: Some(imdb_id.to_owned()),
        tvdb_id: None,
        season_posters: Vec::new(),
        seasons: None,
        ended: None,
        end_year: None,
    })
}

#[cfg(test)]
mod tests {
    #[test]
    fn rating_values() {
        assert_eq!(super::number("8.1/10"), Some(8.1));
        assert_eq!(super::number("95%"), Some(95.0));
        assert_eq!(super::number("96/100"), Some(96.0));
        assert_eq!(super::number("N/A"), None);
    }
}
