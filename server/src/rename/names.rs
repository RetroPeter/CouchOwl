//! Namen beim Umbenennen: was Windows und Netzlaufwerke vertragen, wie Serien und Folgen
//! heißen und welche Dateien zu einem Video gehören.

use crate::scan::{IMAGE, VIDEO, extension_in, is_extra, season_of_poster, stem};
use regex::Regex;
use std::sync::LazyLock;

pub(super) const SUBTITLES: [&str; 6] = ["srt", "ass", "ssa", "vtt", "idx", "sub"];

/// Namen, unter denen das Einlesen Bilder eines Ordners findet; sie bleiben, wie sie sind
pub(super) const FIXED_IMAGES: [&str; 8] = [
    "folder",
    "poster",
    "cover",
    "movie",
    "backdrop",
    "fanart",
    "logo",
    "clearlogo",
];

/// Länger wird kein Name (in Bytes): Netzlaufwerke und Windows kommen mit mehr nicht zurecht
pub(super) const MAX_NAME: usize = 180;

/// Für Windows und Netzlaufwerke: „:“ wird „ - “, verbotene Zeichen fallen weg, ebenso
/// Punkte und Leerzeichen am Ende. Punkte am Anfang („… denn zum Küssen“) fallen auch weg:
/// Solche Namen übergeht das Einlesen.
pub fn clean(name: &str) -> String {
    let mut out = String::with_capacity(name.len());
    for c in name.chars() {
        match c {
            ':' => out.push_str(" - "),
            '?' | '<' | '>' | '"' | '/' | '\\' | '|' | '*' => {}
            c if c.is_control() => {}
            c => out.push(c),
        }
    }
    let joined = out.split_whitespace().collect::<Vec<_>>().join(" ");
    joined
        .trim_start_matches(['.', '…', ' '])
        .trim_end_matches(['.', ' '])
        .to_owned()
}

/// Kürzt `text` auf höchstens `max` Bytes, ohne ein Zeichen zu teilen
pub(super) fn cut(text: &str, max: usize) -> &str {
    let mut end = text.len().min(max);
    while !text.is_char_boundary(end) {
        end -= 1;
    }
    text[..end].trim_end_matches(['.', ' '])
}

/// `title` mit `suffix` dahinter; zu lange Titel werden gekürzt, der Anhang bleibt ganz
pub(super) fn named(title: &str, suffix: &str) -> String {
    format!(
        "{}{suffix}",
        cut(title, MAX_NAME.saturating_sub(suffix.len()))
    )
}

/// „Serie (2005 - 2019)“, „Serie (2005 - )“, solange sie läuft, „Serie (2019)“, wenn sie im
/// selben Jahr endete. `None`: Die Quelle hat nicht gesagt, ob und wann sie endete.
pub(super) fn show_name(
    title: &str,
    year: i64,
    ended: Option<bool>,
    end_year: Option<i64>,
) -> Option<String> {
    let years = match (ended?, end_year) {
        (false, _) => format!("{year} - "),
        (true, Some(end)) if end > year => format!("{year} - {end}"),
        (true, Some(_)) => year.to_string(),
        (true, None) => return None,
    };
    Some(named(title, &format!(" ({years})")))
}

pub(super) fn season_dir(season: i64) -> String {
    format!("Staffel {season:02}")
}

/// Weitere Folgen einer Datei mit mehreren Folgen: „S01E01E02“, „S01E01-E02“ → `[2]`.
/// Nur lückenlos aufsteigende Nummern zählen; alles andere ist Zufall im Namen.
pub(super) fn more_episodes(file: &str, episode: i64) -> Vec<i64> {
    static MULTI: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)(?:^|[^a-z0-9])s\d{1,4}[ ._-]*e\d{1,4}((?:[ ._-]*e\d{1,4})+)").unwrap()
    });
    static NUMBER: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"(?i)e(\d{1,4})").unwrap());
    let Some(found) = MULTI.captures(file) else {
        return Vec::new();
    };
    let numbers: Vec<i64> = NUMBER
        .captures_iter(&found[1])
        .filter_map(|c| c[1].parse().ok())
        .collect();
    let rising = numbers
        .iter()
        .enumerate()
        .all(|(i, n)| *n == episode + 1 + i as i64);
    if rising { numbers } else { Vec::new() }
}

/// „S01E02 - Folgentitel“; ohne Titel nur „S01E02“; ein Teil einer geteilten Folge
/// „S01E02a - Titel des Teils“
pub(super) fn episode_stem(
    season: i64,
    episode: i64,
    part: Option<char>,
    more: &[i64],
    name: Option<&str>,
) -> String {
    let mut stem = format!("S{season:02}E{episode:02}");
    if let Some(part) = part {
        stem.push(part);
    }
    for e in more {
        stem.push_str(&format!("E{e:02}"));
    }
    match name.map(clean).filter(|n| !n.is_empty()) {
        Some(name) => {
            let head = format!("{stem} - ");
            format!("{head}{}", cut(&name, MAX_NAME - head.len()))
        }
        None => stem,
    }
}

/// `text` ohne `prefix` am Anfang; Groß- und Kleinschreibung zählen nicht
pub(super) fn after<'a>(text: &'a str, prefix: &str) -> Option<&'a str> {
    let mut rest = text.char_indices();
    for want in prefix.chars() {
        let (_, have) = rest.next()?;
        if !have.to_lowercase().eq(want.to_lowercase()) {
            return None;
        }
    }
    Some(rest.next().map_or("", |(at, _)| &text[at..]))
}

pub(super) fn same(a: &str, b: &str) -> bool {
    a.to_lowercase() == b.to_lowercase()
}

pub(super) fn extension(name: &str) -> &str {
    name.rsplit_once('.').map_or("", |(_, ext)| ext)
}

pub(super) fn parent(path: &str) -> &str {
    path.rsplit_once('/').map_or("", |(dir, _)| dir)
}

pub(super) fn base(path: &str) -> &str {
    path.rsplit_once('/').map_or(path, |(_, name)| name)
}

pub(super) fn join(dir: &str, name: &str) -> String {
    if dir.is_empty() {
        name.to_owned()
    } else {
        format!("{dir}/{name}")
    }
}

/// Zusatz einer Fassung oder eines Teils hinter dem Ordnernamen: „ - 4K“, „ cd1“
pub(super) fn is_version(rest: &str) -> bool {
    static RE: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)^(?:\s+-\s+\S|[ ._-]*(?:cd|dvd|part|pt|disc|disk)[ ._-]*\d+$)").unwrap()
    });
    RE.is_match(rest)
}

/// Dateien, die CouchOwl neben einem Video nutzt: Untertitel, NFO und Bilder
pub(super) fn used(name: &str) -> bool {
    extension_in(name, &SUBTITLES) || extension_in(name, &IMAGE) || extension_in(name, &["nfo"])
}

/// Dateien mit festem Namen; das Einlesen findet sie nur unter diesem
pub(super) fn fixed(name: &str) -> bool {
    let lower = name.to_lowercase();
    lower == crate::sidecar::FILE
        || lower == "movie.nfo"
        || lower == "tvshow.nfo"
        || (extension_in(name, &IMAGE)
            && (FIXED_IMAGES.contains(&stem(&lower)) || season_of_poster(stem(name)).is_some()))
}

pub(super) fn videos_in(inside: &[(String, bool)]) -> Vec<String> {
    inside
        .iter()
        .filter(|(name, is_dir)| !is_dir && extension_in(name, &VIDEO) && !is_extra(name))
        .map(|(name, _)| name.clone())
        .collect()
}

/// Das Video, zu dem `name` gehört: das mit dem längsten Namen, mit dem `name` beginnt.
/// Dahinter muss ein Trennzeichen folgen, sonst gehörte „Aliens.nfo“ zu „Alien.mkv“.
pub(super) fn owner<'a, 'b>(name: &'a str, videos: &'b [String]) -> Option<(&'b String, &'a str)> {
    videos
        .iter()
        .filter_map(|video| Some((video, after(name, stem(video))?)))
        .filter(|(_, rest)| rest.chars().next().is_none_or(|c| !c.is_alphanumeric()))
        .max_by_key(|(video, _)| stem(video).len())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_fit_windows_and_network_drives() {
        assert_eq!(clean("Kevin: Allein zu Haus"), "Kevin - Allein zu Haus");
        assert_eq!(clean("Was ist los?"), "Was ist los");
        assert_eq!(clean("A<B>C\"D/E\\F|G*H"), "ABCDEFGH");
        assert_eq!(clean("Ende gut...  "), "Ende gut");
        assert_eq!(clean("Face/Off"), "FaceOff");
        assert_eq!(
            clean("... denn zum Küssen sind sie da"),
            "denn zum Küssen sind sie da"
        );
        assert_eq!(
            clean("…und sowas muß um 8 ins Bett"),
            "und sowas muß um 8 ins Bett"
        );
        assert_eq!(clean("Halleluja… Amigo"), "Halleluja… Amigo");
        assert_eq!(
            clean("(T)Raumschiff Surprise – Periode 1"),
            "(T)Raumschiff Surprise – Periode 1"
        );
        // Zu lange Titel werden gekürzt, das Jahr bleibt
        let long = named(&"ä".repeat(200), " (1999)");
        assert!(long.len() <= MAX_NAME && long.ends_with(" (1999)"));
    }

    #[test]
    fn shows_carry_their_years() {
        let name = |ended, end| show_name("Die Nachbarn", 2005, ended, end);
        assert_eq!(
            name(Some(true), Some(2019)).unwrap(),
            "Die Nachbarn (2005 - 2019)"
        );
        assert_eq!(name(Some(false), None).unwrap(), "Die Nachbarn (2005 - )");
        assert_eq!(
            name(Some(false), Some(2026)).unwrap(),
            "Die Nachbarn (2005 - )"
        );
        assert_eq!(name(Some(true), Some(2005)).unwrap(), "Die Nachbarn (2005)");
        // Ohne Auskunft der Quelle kein Name
        assert_eq!(name(None, Some(2019)), None);
        assert_eq!(name(Some(true), None), None);
    }

    #[test]
    fn episodes_are_named_by_number_and_title() {
        assert_eq!(
            episode_stem(1, 2, None, &[], Some("Der Umzug")),
            "S01E02 - Der Umzug"
        );
        assert_eq!(episode_stem(1, 2, None, &[], None), "S01E02");
        assert_eq!(episode_stem(1, 2, None, &[], Some(" ? ")), "S01E02");
        assert_eq!(
            episode_stem(12, 103, None, &[], Some("A: B")),
            "S12E103 - A - B"
        );
        assert_eq!(
            episode_stem(1, 1, None, &[2], Some("Pilot")),
            "S01E01E02 - Pilot"
        );
        assert_eq!(
            episode_stem(1, 1, Some('b'), &[], Some("Regenbogen und der Puck")),
            "S01E01b - Regenbogen und der Puck"
        );
        assert_eq!(episode_stem(1, 1000, None, &[], None), "S01E1000");
        assert_eq!(more_episodes("Serie.S01E01E02.mkv", 1), [2]);
        assert_eq!(more_episodes("Serie S01E01-E02-E03.mkv", 1), [2, 3]);
        // Keine Folge: Zahlen, die nicht anschließen
        assert!(more_episodes("Serie.S01E01.E05.mkv", 1).is_empty());
        assert!(more_episodes("Serie.S01E01.mkv", 1).is_empty());
    }

    #[test]
    fn companions_belong_to_the_longest_name() {
        let videos = vec!["Alien.mkv".to_owned(), "Alien 2.mkv".to_owned()];
        let of = |name| owner(name, &videos).map(|(v, rest)| (v.as_str(), rest));
        assert_eq!(of("Alien.de.srt"), Some(("Alien.mkv", ".de.srt")));
        assert_eq!(of("alien 2-thumb.jpg"), Some(("Alien 2.mkv", "-thumb.jpg")));
        assert_eq!(of("Aliens.nfo"), None);
        assert_eq!(of("poster.jpg"), None);
        assert!(fixed("Poster.JPG") && fixed("couchowl.json") && fixed("season01-poster.png"));
        assert!(!fixed("Alien-poster.jpg") && !fixed("Alien.nfo"));
        assert!(is_version(" - 4K") && is_version(" cd1") && !is_version(".German.1080p"));
    }
}
