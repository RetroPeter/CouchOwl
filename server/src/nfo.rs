//! Liest die NFO-Dateien, die Jellyfin neben Filme, Serien und Folgen schreibt.
//! Geschrieben wird hier nichts; andere Formate liest der Server nicht.

use std::sync::LazyLock;

use regex::Regex;

/// Was aus einer NFO übernommen wird. Fehlt ein Feld, bleibt der bisherige Wert.
#[derive(Debug, Default, PartialEq)]
pub struct Nfo {
    pub title: Option<String>,
    pub original_title: Option<String>,
    pub sort_title: Option<String>,
    pub year: Option<i64>,
    pub plot: Option<String>,
    pub tagline: Option<String>,
    /// Altersfreigabe in Jahren
    pub age: Option<i64>,
    pub runtime_min: Option<i64>,
    pub rating: Option<f64>,
    /// Erstausstrahlung, bei Folgen der Sendetag (`JJJJ-MM-TT`)
    pub premiered: Option<String>,
    pub genres: Vec<String>,
    pub tmdb_id: Option<String>,
    pub imdb_id: Option<String>,
    pub tvdb_id: Option<String>,
    /// Nur bei Folgen
    pub season: Option<i64>,
    pub episode: Option<i64>,
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Kind {
    Movie,
    Show,
    Episode,
}

/// Liest eine NFO der erwarteten Art. `None`: keine solche NFO (anderes Format, kaputt,
/// oder etwa eine Film-NFO, wo die einer Serie stehen müsste).
pub fn parse(text: &str, kind: Kind) -> Option<Nfo> {
    let doc = roxmltree::Document::parse(text.trim_start_matches('\u{feff}')).ok()?;
    let root = doc.root_element();
    let expected = match kind {
        Kind::Movie => "movie",
        Kind::Show => "tvshow",
        Kind::Episode => "episodedetails",
    };
    if root.tag_name().name() != expected {
        return None;
    }
    let texts = |tag: &'static str| {
        root.children()
            .filter(move |n| n.has_tag_name(tag))
            .filter_map(|n| n.text())
            .map(str::trim)
            .filter(|t| !t.is_empty())
    };
    let text = |tag| texts(tag).next().map(str::to_owned);
    let number = |tag| texts(tag).next().and_then(|t| t.parse::<i64>().ok());
    Some(Nfo {
        title: text("title"),
        original_title: text("originaltitle"),
        sort_title: text("sorttitle"),
        year: number("year").filter(|y| (1870..=2200).contains(y)),
        plot: text("plot"),
        tagline: text("tagline"),
        age: texts("mpaa").next().and_then(age),
        // Serien tragen bei Jellyfin oft 0
        runtime_min: number("runtime").filter(|m| *m > 0),
        rating: texts("rating").next().and_then(|t| t.parse().ok()),
        premiered: text("aired").or_else(|| text("premiered")),
        genres: texts("genre").map(str::to_owned).collect(),
        tmdb_id: text("tmdbid"),
        // Jellyfin schreibt bei Serien `imdb_id`
        imdb_id: text("imdbid").or_else(|| text("imdb_id")),
        tvdb_id: text("tvdbid"),
        season: number("season").filter(|n| *n >= 0),
        episode: number("episode").filter(|n| *n >= 0),
    })
}

/// „FSK-12“, „FSK 12“, „DE-16“ oder nur „6“. Fremde Systeme wie „PG-13“ oder „R“ sagen
/// nichts über die deutsche Freigabe und ergeben `None`.
fn age(mpaa: &str) -> Option<i64> {
    static RE: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?i)^(?:(?:fsk|de)[\s:/-]*)?(\d{1,2})$").unwrap());
    RE.captures(mpaa.trim())?[1]
        .parse()
        .ok()
        .filter(|a| [0, 6, 12, 16, 18].contains(a))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample(name: &str) -> String {
        std::fs::read_to_string(format!(
            "{}/../testdata/nfo/{name}.nfo",
            env!("CARGO_MANIFEST_DIR")
        ))
        .unwrap()
    }

    #[test]
    fn jellyfin_files() {
        let movie = parse(&sample("movie"), Kind::Movie).unwrap();
        assert_eq!(movie.title.as_deref(), Some("12 Years a Slave"));
        assert_eq!(
            (movie.year, movie.age, movie.runtime_min),
            (Some(2013), Some(12), Some(134))
        );
        assert_eq!(movie.genres, ["Drama", "Historie"]);
        assert_eq!(
            (movie.tmdb_id.as_deref(), movie.imdb_id.as_deref()),
            (Some("76203"), Some("tt2024544"))
        );
        assert_eq!(movie.premiered.as_deref(), Some("2013-10-17"));
        assert!(movie.plot.unwrap().starts_with("Solomon Northup"));

        let show = parse(&sample("tvshow"), Kind::Show).unwrap();
        assert_eq!(show.original_title.as_deref(), Some("The X-Files"));
        assert_eq!(
            (show.age, show.runtime_min, show.season),
            (Some(16), None, None)
        );
        assert_eq!(
            (show.imdb_id.as_deref(), show.tvdb_id.as_deref()),
            (Some("tt0106179"), Some("77398"))
        );

        let episode = parse(&sample("episode"), Kind::Episode).unwrap();
        assert_eq!(episode.title.as_deref(), Some("Dieses Leben, jenes Leben"));
        assert_eq!((episode.season, episode.episode), (Some(11), Some(2)));
        assert_eq!(episode.premiered.as_deref(), Some("2018-01-09"));
    }

    #[test]
    fn sort_title() {
        let movie = parse(
            "<movie><title>American Pie</title><sorttitle>American Pie 1</sorttitle></movie>",
            Kind::Movie,
        )
        .unwrap();
        assert_eq!(movie.sort_title.as_deref(), Some("American Pie 1"));
    }

    #[test]
    fn wrong_kind_and_foreign_formats() {
        // Eine Film-NFO im Ordner einer Serie zählt nicht
        assert_eq!(parse(&sample("movie"), Kind::Show), None);
        assert_eq!(
            parse("https://www.imdb.com/title/tt2024544/", Kind::Movie),
            None
        );
        assert_eq!(parse("<movie><title>offen", Kind::Movie), None);
        // Mit Markierung am Dateianfang, wie Windows-Programme sie schreiben
        let nfo = parse(
            "\u{feff}<movie><title> Rostrot </title><mpaa>R</mpaa></movie>",
            Kind::Movie,
        );
        assert_eq!(nfo.unwrap().title.as_deref(), Some("Rostrot"));
    }

    #[test]
    fn german_age_ratings_only() {
        for (text, expected) in [
            ("FSK-12", Some(12)),
            ("fsk 0", Some(0)),
            ("DE-16", Some(16)),
            ("18", Some(18)),
            ("PG-13", None),
            ("R", None),
            ("FSK-13", None),
            ("TV-14", None),
        ] {
            assert_eq!(age(text), expected, "{text}");
        }
    }
}
