//! Geht den Ordner einer Bibliothek durch und deutet die Namen so, wie Jellyfin sie erwartet:
//! `Film (2013)/Film (2013).mkv`, `Serie (1993)/Staffel 11/Serie S11E02.mkv`.
//! Liest nur das Dateisystem; nichts wird geschrieben.

use regex::Regex;
use std::path::Path;
use std::sync::LazyLock;

const VIDEO: [&str; 12] = [
    "mkv", "mp4", "m4v", "avi", "mov", "ts", "m2ts", "wmv", "webm", "mpg", "mpeg", "flv",
];
const IMAGE: [&str; 4] = ["jpg", "jpeg", "png", "webp"];
/// Tiefer liegen keine Folgen: Serie / Staffel / Unterordner
const MAX_DEPTH: usize = 3;

#[derive(Debug, Clone, Copy, PartialEq)]
pub enum LibraryKind {
    Movies,
    Shows,
}

/// Ein Film oder eine Serie, wie sie auf der Platte liegt. Pfade gelten ab dem Ordner
/// der Bibliothek, mit `/` als Trenner.
#[derive(Debug, Default, PartialEq)]
pub struct FoundTitle {
    pub folder: String,
    pub name: String,
    pub year: Option<i64>,
    /// Aus `[tmdbid-…]` im Ordnernamen
    pub tmdb_id: Option<String>,
    pub imdb_id: Option<String>,
    pub tvdb_id: Option<String>,
    pub nfo: Option<String>,
    pub poster: Option<String>,
    pub backdrop: Option<String>,
    pub files: Vec<FoundFile>,
}

#[derive(Debug, Default, PartialEq)]
pub struct FoundFile {
    pub path: String,
    pub size: i64,
    pub mtime: i64,
    /// Staffel und Folge; bei Filmen leer
    pub episode: Option<(i64, i64)>,
    pub nfo: Option<String>,
    pub thumb: Option<String>,
}

#[derive(Debug, Default)]
pub struct Found {
    pub titles: Vec<FoundTitle>,
    /// Videodateien, die sich keinem Titel oder keiner Folge zuordnen ließen
    pub unrecognized: Vec<String>,
}

/// Synology legt überall `@eaDir` und `#recycle` an; Punkt-Ordner sind versteckt.
fn skipped(name: &str) -> bool {
    name.starts_with(['.', '@', '#'])
}

fn extension_in(name: &str, list: &[&str]) -> bool {
    Path::new(name)
        .extension()
        .and_then(|e| e.to_str())
        .is_some_and(|e| list.contains(&e.to_ascii_lowercase().as_str()))
}

fn stem(name: &str) -> &str {
    name.rsplit_once('.').map_or(name, |(stem, _)| stem)
}

/// Trailer und Beispiele gehören nicht zum Film.
fn is_extra(name: &str) -> bool {
    let lower = stem(name).to_lowercase();
    lower.ends_with("-trailer") || lower.ends_with("-sample") || lower == "sample"
}

/// „Akte X (1993) [tvdbid-77398]“ → Name, Jahr und IDs.
fn parse_name(raw: &str) -> FoundTitle {
    static IDS: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?i)\s*\[(tmdb|imdb|tvdb)(?:id)?[-=]([^\]\s]+)\]").unwrap());
    static YEAR: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"^(.+?)\s*\((\d{4})\)").unwrap());
    let mut title = FoundTitle::default();
    for id in IDS.captures_iter(raw) {
        let value = Some(id[2].to_owned());
        match id[1].to_ascii_lowercase().as_str() {
            "tmdb" => title.tmdb_id = value,
            "imdb" => title.imdb_id = value,
            _ => title.tvdb_id = value,
        }
    }
    let clean = IDS.replace_all(raw, "");
    let clean = clean.trim();
    match YEAR.captures(clean) {
        Some(c) => {
            title.name = c[1].trim().to_owned();
            title.year = c[2].parse().ok();
        }
        None => title.name = clean.to_owned(),
    }
    title
}

/// Staffel und Folge aus dem Dateinamen: `S11E02`, `s01.e05`, `1x02`.
/// Bei Doppelfolgen (`S01E01E02`) zählt die erste.
fn parse_episode(file: &str) -> Option<(i64, i64)> {
    static SE: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?i)(?:^|[^a-z0-9])s(\d{1,4})[ ._-]*e(\d{1,3})").unwrap());
    // „1920x1080“ ist keine Folge: höchstens zwei Ziffern vor dem x, davor keine weitere
    static X: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)(?:^|[^a-z0-9])(\d{1,2})x(\d{2,3})(?:[^0-9]|$)").unwrap()
    });
    let c = SE.captures(file).or_else(|| X.captures(file))?;
    Some((c[1].parse().ok()?, c[2].parse().ok()?))
}

/// Staffel aus dem Ordnernamen: „Season 2“, „Staffel 11“, „Specials“.
fn parse_season(folder: &str) -> Option<i64> {
    static RE: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?i)^(?:season|staffel|s)\s*(\d{1,4})$").unwrap());
    let folder = folder.trim();
    if folder.eq_ignore_ascii_case("specials") || folder.eq_ignore_ascii_case("extras") {
        return Some(0);
    }
    RE.captures(folder)?[1].parse().ok()
}

/// Folge ohne Staffel im Dateinamen, wenn der Ordner die Staffel nennt: „Folge 3“, „E03“.
fn parse_bare_episode(file: &str) -> Option<i64> {
    static RE: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)(?:^|[^a-z0-9])(?:e|ep|episode|folge)[ ._-]*(\d{1,3})(?:[^0-9]|$)")
            .unwrap()
    });
    RE.captures(file)?[1].parse().ok()
}

/// Namen der Einträge eines Ordners, sortiert. Unlesbare Namen und Einträge fallen weg.
fn entries(dir: &Path) -> std::io::Result<Vec<(String, bool)>> {
    let mut out: Vec<(String, bool)> = std::fs::read_dir(dir)?
        .filter_map(Result::ok)
        .filter_map(|e| {
            let name = e.file_name().into_string().ok()?;
            // Verknüpfungen folgen, damit eingehängte Ordner zählen
            let is_dir = std::fs::metadata(e.path()).ok()?.is_dir();
            (!skipped(&name)).then_some((name, is_dir))
        })
        .collect();
    out.sort();
    Ok(out)
}

fn file(root: &Path, path: String) -> Option<FoundFile> {
    let meta = std::fs::metadata(root.join(&path)).ok()?;
    let mtime = meta
        .modified()
        .ok()?
        .duration_since(std::time::UNIX_EPOCH)
        .ok()?
        .as_secs();
    Some(FoundFile {
        path,
        size: i64::try_from(meta.len()).ok()?,
        mtime: i64::try_from(mtime).ok()?,
        ..Default::default()
    })
}

/// Erste vorhandene Datei aus `names` (ohne Endung) mit einer Bildendung.
fn image(present: &[(String, bool)], prefix: &str, names: &[&str]) -> Option<String> {
    names.iter().find_map(|wanted| {
        present
            .iter()
            .find(|(name, is_dir)| {
                !is_dir && extension_in(name, &IMAGE) && stem(name).eq_ignore_ascii_case(wanted)
            })
            .map(|(name, _)| format!("{prefix}{name}"))
    })
}

fn nfo(present: &[(String, bool)], prefix: &str, wanted: &str) -> Option<String> {
    present
        .iter()
        .find(|(name, is_dir)| !is_dir && name.eq_ignore_ascii_case(&format!("{wanted}.nfo")))
        .map(|(name, _)| format!("{prefix}{name}"))
}

pub fn walk(root: &Path, kind: LibraryKind) -> std::io::Result<Found> {
    let mut found = Found::default();
    let top = entries(root)?;
    for (name, is_dir) in &top {
        match (kind, is_dir) {
            (LibraryKind::Movies, true) => movie_folder(root, name, &mut found),
            (LibraryKind::Movies, false) if extension_in(name, &VIDEO) && !is_extra(name) => {
                // Film ohne eigenen Ordner: Bilder und NFO tragen seinen Namen
                let base = stem(name);
                let mut title = parse_name(base);
                title.folder = name.clone();
                title.nfo = nfo(&top, "", base);
                title.poster = image(&top, "", &[&format!("{base}-poster"), base]);
                title.backdrop = image(
                    &top,
                    "",
                    &[&format!("{base}-fanart"), &format!("{base}-backdrop")],
                );
                title.files.extend(file(root, name.clone()));
                found.titles.push(title);
            }
            (LibraryKind::Shows, true) => show_folder(root, name, &mut found),
            (LibraryKind::Shows, false) if extension_in(name, &VIDEO) => {
                found.unrecognized.push(name.clone());
            }
            _ => {}
        }
    }
    Ok(found)
}

fn movie_folder(root: &Path, name: &str, found: &mut Found) {
    let Ok(inside) = entries(&root.join(name)) else {
        return;
    };
    let prefix = format!("{name}/");
    let videos: Vec<&String> = inside
        .iter()
        .filter(|(n, is_dir)| !is_dir && extension_in(n, &VIDEO) && !is_extra(n))
        .map(|(n, _)| n)
        .collect();
    let Some(first) = videos.first() else {
        return;
    };
    let mut title = parse_name(name);
    title.folder = name.to_owned();
    title.nfo = nfo(&inside, &prefix, "movie").or_else(|| nfo(&inside, &prefix, stem(first)));
    title.poster = image(&inside, &prefix, &["folder", "poster", "cover", "movie"]);
    title.backdrop = image(&inside, &prefix, &["backdrop", "fanart"]);
    // Mehrere Videodateien im Ordner sind Fassungen desselben Films
    title.files = videos
        .iter()
        .filter_map(|v| file(root, format!("{prefix}{v}")))
        .collect();
    found.titles.push(title);
}

fn show_folder(root: &Path, name: &str, found: &mut Found) {
    let Ok(inside) = entries(&root.join(name)) else {
        return;
    };
    let prefix = format!("{name}/");
    let mut title = parse_name(name);
    title.folder = name.to_owned();
    title.nfo = nfo(&inside, &prefix, "tvshow");
    title.poster = image(&inside, &prefix, &["folder", "poster", "cover"]);
    title.backdrop = image(&inside, &prefix, &["backdrop", "fanart"]);
    episodes(root, &prefix, None, 1, &inside, &mut title, found);
    if !title.files.is_empty() {
        title.files.sort_by_key(|f| f.episode);
        found.titles.push(title);
    }
}

fn episodes(
    root: &Path,
    prefix: &str,
    season: Option<i64>,
    depth: usize,
    inside: &[(String, bool)],
    title: &mut FoundTitle,
    found: &mut Found,
) {
    for (name, is_dir) in inside {
        let path = format!("{prefix}{name}");
        if *is_dir {
            if depth < MAX_DEPTH
                && let Ok(below) = entries(&root.join(&path))
            {
                let season = parse_season(name).or(season);
                episodes(
                    root,
                    &format!("{path}/"),
                    season,
                    depth + 1,
                    &below,
                    title,
                    found,
                );
            }
            continue;
        }
        if !extension_in(name, &VIDEO) || is_extra(name) {
            continue;
        }
        let numbers = parse_episode(name).or_else(|| Some((season?, parse_bare_episode(name)?)));
        let (Some(numbers), Some(mut entry)) = (numbers, file(root, path.clone())) else {
            found.unrecognized.push(path);
            continue;
        };
        let base = stem(name);
        entry.episode = Some(numbers);
        entry.nfo = nfo(inside, prefix, base);
        entry.thumb = image(inside, prefix, &[&format!("{base}-thumb")]);
        title.files.push(entry);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names() {
        let t = parse_name("Akte X (1993) [tvdbid-77398] [imdbid-tt0106179]");
        assert_eq!((t.name.as_str(), t.year), ("Akte X", Some(1993)));
        assert_eq!(
            (t.tvdb_id.as_deref(), t.imdb_id.as_deref(), t.tmdb_id),
            (Some("77398"), Some("tt0106179"), None)
        );
        let t = parse_name("12 Years a Slave (2013) - 1080p");
        assert_eq!((t.name.as_str(), t.year), ("12 Years a Slave", Some(2013)));
        // Eine Jahreszahl im Titel ohne Klammern ist kein Erscheinungsjahr
        let t = parse_name("Blade Runner 2049");
        assert_eq!((t.name.as_str(), t.year), ("Blade Runner 2049", None));
        let t = parse_name("2001 - Odyssee im Weltraum (1968)");
        assert_eq!(t.year, Some(1968));
    }

    #[test]
    fn episode_numbers() {
        for (file, expected) in [
            ("Akte X S11E02.mkv", Some((11, 2))),
            ("akte.x.s01.e05.720p.mkv", Some((1, 5))),
            ("Serie - 1x02 - Titel.mkv", Some((1, 2))),
            ("Serie S01E01E02.mkv", Some((1, 1))),
            ("Serie S00E03 Special.mkv", Some((0, 3))),
            ("Film 1920x1080.mkv", None),
            ("Serie 720x480.mkv", None),
            ("Mass Effect.mkv", None),
            ("Ohne Nummer.mkv", None),
        ] {
            assert_eq!(parse_episode(file), expected, "{file}");
        }
        for (folder, expected) in [
            ("Season 01", Some(1)),
            ("Staffel 11", Some(11)),
            ("S3", Some(3)),
            ("Specials", Some(0)),
            ("Bonus", None),
            ("Staffel", None),
        ] {
            assert_eq!(parse_season(folder), expected, "{folder}");
        }
        assert_eq!(parse_bare_episode("Folge 3.mkv"), Some(3));
        assert_eq!(parse_bare_episode("Serie - E07 - Titel.mkv"), Some(7));
        assert_eq!(parse_bare_episode("Titel.mkv"), None);
    }
}
