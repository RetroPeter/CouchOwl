//! Geht den Ordner einer Bibliothek durch und deutet die Namen nach dem verbreiteten Schema:
//! `Film (2013)/Film (2013).mkv`, `Serie (1993)/Staffel 11/Serie S11E02.mkv`.
//! Liest nur das Dateisystem; nichts wird geschrieben.

use regex::Regex;
use std::path::Path;
use std::sync::LazyLock;

pub(crate) const VIDEO: [&str; 12] = [
    "mkv", "mp4", "m4v", "avi", "mov", "ts", "m2ts", "wmv", "webm", "mpg", "mpeg", "flv",
];
pub(crate) const IMAGE: [&str; 4] = ["jpg", "jpeg", "png", "webp"];
const AUDIO: [&str; 11] = [
    "mp3", "flac", "m4a", "ogg", "opus", "wav", "aac", "wma", "aiff", "ape", "wv",
];
/// Ordner mit Zusatzmaterial, wie andere Anbieter sie kennen
const EXTRA_FOLDERS: [&str; 10] = [
    "extras",
    "trailers",
    "trailer",
    "featurettes",
    "behind the scenes",
    "deleted scenes",
    "interviews",
    "shorts",
    "clips",
    "other",
];
/// Tiefer sucht das Einlesen keine Musik: Künstler / Album / CD und etwas Luft
const MAX_MUSIC_DEPTH: usize = 6;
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
    /// Schriftzug mit durchsichtigem Hintergrund (`logo`, `clearlogo` wie bei anderen Anbietern)
    pub logo: Option<String>,
    /// Cover je Staffel: im Staffelordner (`folder`, `poster`, `cover`) oder im Ordner der
    /// Serie (`season01-poster`, `season-specials-poster`)
    pub seasons: Vec<(i64, String)>,
    /// Die eigene Metadaten-Datei, falls sie da ist
    pub sidecar: Option<String>,
    pub files: Vec<FoundFile>,
    pub extras: Vec<FoundExtra>,
}

/// Trailer oder Zusatzmaterial neben einem Titel
#[derive(Debug, Default, PartialEq)]
pub struct FoundExtra {
    pub path: String,
    /// `trailer` oder `extra`
    pub kind: &'static str,
    pub name: String,
    pub size: i64,
}

/// Ein Musikstück, wie es auf der Platte liegt
#[derive(Debug, Default, PartialEq)]
pub struct FoundTrack {
    pub path: String,
    pub size: i64,
    pub mtime: i64,
    /// Bild im selben Ordner
    pub cover: Option<String>,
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
    /// Was das Einlesen übergeht, mit Grund; nichts fällt still weg
    pub skipped: Vec<Skipped>,
}

/// Ein übergangener Ordner oder eine übergangene Datei. `reason` übersetzt die App:
/// `unreadable` (nicht lesbar, meist Rechte), `bad_name` (Name nicht lesbar), `no_video`,
/// `disc` (DVD- oder Blu-ray-Ordner), `too_deep`, `no_episode` (Staffel und Folge nicht
/// erkannt), `loose_file` (Video ohne Serienordner).
#[derive(Debug, Clone, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct Skipped {
    pub path: String,
    pub reason: String,
}

impl Found {
    fn skip(&mut self, path: impl Into<String>, reason: &str) {
        self.skipped.push(Skipped {
            path: path.into(),
            reason: reason.to_owned(),
        });
    }
}

fn join(rel: &str, name: &str) -> String {
    if rel.is_empty() {
        name.to_owned()
    } else {
        format!("{rel}/{name}")
    }
}

/// Einträge eines Ordners wie [`entries`]; was sich nicht lesen lässt, steht mit Grund in
/// `found`. `None`: Der Ordner selbst ist nicht lesbar.
fn list(root: &Path, rel: &str, found: &mut Found) -> Option<Vec<(String, bool)>> {
    let Ok(read) = std::fs::read_dir(root.join(rel)) else {
        found.skip(rel, "unreadable");
        return None;
    };
    let mut out = Vec::new();
    for entry in read.filter_map(Result::ok) {
        let Ok(name) = entry.file_name().into_string() else {
            found.skip(join(rel, &entry.file_name().to_string_lossy()), "bad_name");
            continue;
        };
        if skipped(&name) {
            continue;
        }
        // Verknüpfungen folgen, damit eingehängte Ordner zählen
        match std::fs::metadata(entry.path()) {
            Ok(meta) => out.push((name, meta.is_dir())),
            Err(_) => found.skip(join(rel, &name), "unreadable"),
        }
    }
    out.sort();
    Some(out)
}

/// DVD- und Blu-ray-Ordner kann der Server nicht abspielen
/// Abbild einer Scheibe: wird nicht abgespielt, soll aber als solches gemeldet werden
fn is_iso(name: &str) -> bool {
    extension_in(name, &["iso"])
}

fn is_disc(name: &str) -> bool {
    name.eq_ignore_ascii_case("VIDEO_TS") || name.eq_ignore_ascii_case("BDMV")
}

/// Teil eines Films auf mehreren Dateien: „Film cd1“, „Film - Part 2“ gehören zusammen
pub(crate) fn without_part(stem: &str) -> &str {
    static PART: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)[ ._-]*(?:cd|dvd|part|pt|disc|disk)[ ._-]*\d+$").unwrap()
    });
    PART.find(stem).map_or(stem, |m| &stem[..m.start()])
}

/// Synology legt überall `@eaDir` und `#recycle` an; Punkt-Ordner sind versteckt.
pub(crate) fn skipped(name: &str) -> bool {
    name.starts_with(['.', '@', '#'])
}

pub(crate) fn extension_in(name: &str, list: &[&str]) -> bool {
    Path::new(name)
        .extension()
        .and_then(|e| e.to_str())
        .is_some_and(|e| list.contains(&e.to_ascii_lowercase().as_str()))
}

pub(crate) fn stem(name: &str) -> &str {
    name.rsplit_once('.').map_or(name, |(stem, _)| stem)
}

/// Trailer und Beispiele gehören nicht zum Film.
pub(crate) fn is_extra(name: &str) -> bool {
    let lower = stem(name).to_lowercase();
    lower.ends_with("-trailer") || lower.ends_with("-sample") || lower == "sample"
}

pub(crate) fn is_trailer(name: &str) -> bool {
    stem(name).to_lowercase().ends_with("-trailer")
}

pub(crate) fn is_extra_folder(name: &str) -> bool {
    EXTRA_FOLDERS.contains(&name.to_lowercase().as_str())
}

fn extra(root: &Path, path: String, kind: &'static str, name: &str) -> Option<FoundExtra> {
    let size = i64::try_from(std::fs::metadata(root.join(&path)).ok()?.len()).ok()?;
    Some(FoundExtra {
        path,
        kind,
        name: name.to_owned(),
        size,
    })
}

/// Trailer neben den Dateien (`…-trailer.mkv`) und alles aus den Zusatzordnern.
fn extras(root: &Path, prefix: &str, inside: &[(String, bool)]) -> Vec<FoundExtra> {
    let mut out = Vec::new();
    for (name, is_dir) in inside {
        if !is_dir {
            if extension_in(name, &VIDEO) && is_trailer(name) {
                out.extend(extra(root, format!("{prefix}{name}"), "trailer", "Trailer"));
            }
            continue;
        }
        if !is_extra_folder(name) {
            continue;
        }
        let kind = if name.to_lowercase().starts_with("trailer") {
            "trailer"
        } else {
            "extra"
        };
        for (file, is_dir) in entries(&root.join(format!("{prefix}{name}"))).unwrap_or_default() {
            if !is_dir && extension_in(&file, &VIDEO) {
                out.extend(extra(
                    root,
                    format!("{prefix}{name}/{file}"),
                    kind,
                    stem(&file),
                ));
            }
        }
    }
    out
}

fn sidecar(present: &[(String, bool)], prefix: &str, wanted: &str) -> Option<String> {
    present
        .iter()
        .find(|(name, is_dir)| !is_dir && name.eq_ignore_ascii_case(wanted))
        .map(|(name, _)| format!("{prefix}{name}"))
}

/// „Akte X (1993) [tvdbid-77398]“ → Name, Jahr und IDs. Bei Serien darf das Ende dabeistehen,
/// wie das Umbenennen es schreibt: „Akte X (1993 - 2018)“, „Die Nachbarn (2005 - )“.
fn parse_name(raw: &str) -> FoundTitle {
    static IDS: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?i)\s*\[(tmdb|imdb|tvdb)(?:id)?[-=]([^\]\s]+)\]").unwrap());
    static YEAR: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"^(.+?)\s*\((\d{4})(?:\s*[-–]\s*(?:\d{4})?\s*)?\)").unwrap());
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
/// Bei Doppelfolgen (`S01E01E02`) zählt die erste. Lange Serien zählen bis `S01E1234`.
fn parse_episode(file: &str) -> Option<(i64, i64)> {
    static SE: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?i)(?:^|[^a-z0-9])s(\d{1,4})[ ._-]*e(\d{1,4})").unwrap());
    // „1920x1080“ ist keine Folge: höchstens zwei Ziffern vor dem x, davor keine weitere
    static X: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)(?:^|[^a-z0-9])(\d{1,2})x(\d{2,3})(?:[^0-9]|$)").unwrap()
    });
    let c = SE.captures(file).or_else(|| X.captures(file))?;
    Some((c[1].parse().ok()?, c[2].parse().ok()?))
}

/// Staffel aus dem Ordnernamen: „Season 2“, „Staffel 11“, „Specials“. „Extras“ ist
/// Zusatzmaterial, keine Staffel.
pub(crate) fn parse_season(folder: &str) -> Option<i64> {
    static RE: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?i)^(?:season|staffel|s)\s*(\d{1,4})$").unwrap());
    let folder = folder.trim();
    if folder.eq_ignore_ascii_case("specials") {
        return Some(0);
    }
    RE.captures(folder)?[1].parse().ok()
}

/// Folge ohne Staffel im Dateinamen, wenn der Ordner die Staffel nennt: „Folge 3“, „E03“.
fn parse_bare_episode(file: &str) -> Option<i64> {
    static RE: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)(?:^|[^a-z0-9])(?:e|ep|episode|folge)[ ._-]*(\d{1,4})(?:[^0-9]|$)")
            .unwrap()
    });
    RE.captures(file)?[1].parse().ok()
}

/// Namen der Einträge eines Ordners, sortiert. Unlesbare Namen und Einträge fallen weg.
pub(crate) fn entries(dir: &Path) -> std::io::Result<Vec<(String, bool)>> {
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

/// `season01-poster` → 1, `season-specials-poster` → 0 (so legen andere Anbieter sie in den Ordner
/// der Serie)
pub(crate) fn season_of_poster(stem: &str) -> Option<i64> {
    let name = stem.to_ascii_lowercase();
    let number = name.strip_prefix("season")?.strip_suffix("-poster")?;
    if number == "-specials" {
        return Some(0);
    }
    number.parse().ok().filter(|n| (0..=999).contains(n))
}

/// Namen des Logos im Ordner eines Titels
const LOGO: [&str; 2] = ["logo", "clearlogo"];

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
    let top = list(root, "", &mut found)
        .ok_or_else(|| std::io::Error::other("Ordner der Bibliothek nicht lesbar"))?;
    match kind {
        LibraryKind::Movies => {
            let loose: Vec<&String> = top
                .iter()
                .filter(|(n, d)| !d && extension_in(n, &VIDEO) && !is_extra(n))
                .map(|(n, _)| n)
                .collect();
            loose_movies(root, &top, "", &loose, &mut found);
            for (name, _) in top.iter().filter(|(_, d)| *d) {
                movie_folder(root, name, 1, &mut found);
            }
        }
        LibraryKind::Shows => {
            for (name, is_dir) in &top {
                if *is_dir {
                    show_folder(root, name, &mut found);
                } else if extension_in(name, &VIDEO) {
                    found.skip(name.clone(), "loose_file");
                }
            }
        }
    }
    Ok(found)
}

/// Ein Ordner mit Video ist ein Film. Ohne eigenes Video ist er eine Sammlung
/// („Akte X - Der Film Sammlung“), und jeder Unterordner wird für sich angesehen. Eine
/// Sammlung ist er auch, wenn neben losen Filmen Filmordner mit Jahr darin liegen.
fn movie_folder(root: &Path, rel: &str, depth: usize, found: &mut Found) {
    let Some(inside) = list(root, rel, found) else {
        return;
    };
    let prefix = format!("{rel}/");
    let videos: Vec<&String> = inside
        .iter()
        .filter(|(n, is_dir)| !is_dir && extension_in(n, &VIDEO) && !is_extra(n))
        .map(|(n, _)| n)
        .collect();
    if videos.is_empty() {
        let below: Vec<&String> = inside
            .iter()
            .filter(|(n, is_dir)| *is_dir && !is_extra_folder(n))
            .map(|(n, _)| n)
            .collect();
        if inside.iter().any(|(n, is_dir)| *is_dir && is_disc(n)) {
            found.skip(rel, "disc");
        } else if inside.iter().any(|(n, is_dir)| !is_dir && is_iso(n)) {
            found.skip(rel, "iso");
        } else if below.is_empty() {
            found.skip(rel, "no_video");
        } else if depth >= MAX_DEPTH {
            found.skip(rel, "too_deep");
        } else {
            for name in below {
                movie_folder(root, &format!("{prefix}{name}"), depth + 1, found);
            }
        }
        return;
    }
    let folder = rel.rsplit('/').next().unwrap_or(rel);
    let name = folder.to_lowercase();
    // Filmordner mit Jahr („Der Profi (1981)“) in einem Ordner ohne Jahr: Das ist eine
    // Sammlung, in der daneben auch lose Filme liegen
    let films_below: Vec<&String> = inside
        .iter()
        .filter(|(n, is_dir)| *is_dir && !is_extra_folder(n) && parse_name(n).year.is_some())
        .map(|(n, _)| n)
        .collect();
    let collection = !films_below.is_empty() && parse_name(folder).year.is_none();
    // Mehrere Videos sind Fassungen desselben Films, wenn alle mit dem Ordnernamen beginnen
    // („Avatar (2009) - 4K“); sonst liegen hier mehrere Filme
    let several = videos.len() > 1
        && !videos
            .iter()
            .all(|v| stem(v).to_lowercase().starts_with(&name));
    if collection || several {
        loose_movies(root, &inside, &prefix, &videos, found);
        if depth < MAX_DEPTH {
            for below in films_below {
                movie_folder(root, &format!("{prefix}{below}"), depth + 1, found);
            }
        }
        return;
    }
    let mut title = parse_name(folder);
    title.folder = rel.to_owned();
    title.nfo = nfo(&inside, &prefix, "movie").or_else(|| nfo(&inside, &prefix, stem(videos[0])));
    title.poster = image(&inside, &prefix, &["folder", "poster", "cover", "movie"]);
    title.backdrop = image(&inside, &prefix, &["backdrop", "fanart"]);
    title.logo = image(&inside, &prefix, &LOGO);
    title.sidecar = sidecar(&inside, &prefix, crate::sidecar::FILE);
    title.extras = extras(root, &prefix, &inside);
    title.files = videos
        .iter()
        .filter_map(|v| file(root, format!("{prefix}{v}")))
        .collect();
    found.titles.push(title);
}

/// Filme ohne eigenen Ordner: Bilder und NFO tragen ihren Namen. Teile eines Films
/// („cd1“, „cd2“) werden ein Titel.
fn loose_movies(
    root: &Path,
    inside: &[(String, bool)],
    prefix: &str,
    videos: &[&String],
    found: &mut Found,
) {
    let mut groups: Vec<(String, Vec<&String>)> = Vec::new();
    for video in videos {
        let key = without_part(stem(video)).to_lowercase();
        match groups.iter_mut().find(|(k, _)| *k == key) {
            Some((_, files)) => files.push(video),
            None => groups.push((key, vec![video])),
        }
    }
    for (_, files) in groups {
        let first = files[0];
        let base = stem(first);
        let mut title = parse_name(without_part(base));
        title.folder = format!("{prefix}{first}");
        title.nfo = nfo(inside, prefix, base);
        title.poster = image(inside, prefix, &[&format!("{base}-poster"), base]);
        title.backdrop = image(
            inside,
            prefix,
            &[&format!("{base}-fanart"), &format!("{base}-backdrop")],
        );
        title.logo = image(
            inside,
            prefix,
            &[&format!("{base}-logo"), &format!("{base}-clearlogo")],
        );
        title.sidecar = sidecar(inside, prefix, &format!("{base}.{}", crate::sidecar::FILE));
        title.extras = inside
            .iter()
            .filter(|(n, d)| {
                !d && extension_in(n, &VIDEO)
                    && stem(n).eq_ignore_ascii_case(&format!("{base}-trailer"))
            })
            .filter_map(|(n, _)| extra(root, format!("{prefix}{n}"), "trailer", "Trailer"))
            .collect();
        title.files = files
            .iter()
            .filter_map(|f| file(root, format!("{prefix}{f}")))
            .collect();
        found.titles.push(title);
    }
}

fn show_folder(root: &Path, name: &str, found: &mut Found) {
    let Some(inside) = list(root, name, found) else {
        return;
    };
    let before = found.skipped.len();
    let prefix = format!("{name}/");
    let mut title = parse_name(name);
    title.folder = name.to_owned();
    title.nfo = nfo(&inside, &prefix, "tvshow");
    title.poster = image(&inside, &prefix, &["folder", "poster", "cover"]);
    title.backdrop = image(&inside, &prefix, &["backdrop", "fanart"]);
    title.logo = image(&inside, &prefix, &LOGO);
    title.sidecar = sidecar(&inside, &prefix, crate::sidecar::FILE);
    title.extras = extras(root, &prefix, &inside);
    for (file, is_dir) in &inside {
        if !is_dir
            && extension_in(file, &IMAGE)
            && let Some(season) = season_of_poster(stem(file))
        {
            title.seasons.push((season, format!("{prefix}{file}")));
        }
    }
    episodes(root, &prefix, None, 1, &inside, &mut title, found);
    // Je Staffel ein Bild; das im Ordner der Serie steht vorn und gewinnt
    title.seasons.sort_by_key(|(season, _)| *season);
    title.seasons.dedup_by_key(|(season, _)| *season);
    if !title.files.is_empty() {
        title.files.sort_by_key(|f| f.episode);
        found.titles.push(title);
    } else if found.skipped.len() == before {
        // Keine Folge und nichts Übergangenes darunter: hier liegt kein Video
        found.skip(name, "no_video");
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
            // Zusatzmaterial ist keine Folge
            if is_extra_folder(name) {
                continue;
            }
            if depth >= MAX_DEPTH {
                found.skip(path, "too_deep");
            } else if let Some(below) = list(root, &path, found) {
                let own = parse_season(name);
                if let Some(number) = own
                    && let Some(cover) =
                        image(&below, &format!("{path}/"), &["folder", "poster", "cover"])
                {
                    title.seasons.push((number, cover));
                }
                let season = own.or(season);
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
        if is_iso(name) {
            found.skip(path, "iso");
            continue;
        }
        if !extension_in(name, &VIDEO) || is_extra(name) {
            continue;
        }
        let numbers = parse_episode(name).or_else(|| Some((season?, parse_bare_episode(name)?)));
        let Some(numbers) = numbers else {
            found.skip(path, "no_episode");
            continue;
        };
        let Some(mut entry) = file(root, path.clone()) else {
            found.skip(path, "unreadable");
            continue;
        };
        let base = stem(name);
        entry.episode = Some(numbers);
        entry.nfo = nfo(inside, prefix, base);
        entry.thumb = image(inside, prefix, &[&format!("{base}-thumb")]);
        title.files.push(entry);
    }
}

/// Alle Musikstücke unter `root`, mit dem Bild ihres Ordners.
pub fn walk_music(root: &Path) -> std::io::Result<Vec<FoundTrack>> {
    let mut found = Vec::new();
    music_folder(root, "", 0, &entries(root)?, &mut found);
    Ok(found)
}

fn music_folder(
    root: &Path,
    prefix: &str,
    depth: usize,
    inside: &[(String, bool)],
    found: &mut Vec<FoundTrack>,
) {
    let cover = image(inside, prefix, &["cover", "folder", "front", "album"]);
    for (name, is_dir) in inside {
        let path = format!("{prefix}{name}");
        if *is_dir {
            if depth < MAX_MUSIC_DEPTH
                && let Ok(below) = entries(&root.join(&path))
            {
                music_folder(root, &format!("{path}/"), depth + 1, &below, found);
            }
        } else if extension_in(name, &AUDIO)
            && let Some(file) = file(root, path)
        {
            found.push(FoundTrack {
                path: file.path,
                size: file.size,
                mtime: file.mtime,
                cover: cover.clone(),
            });
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn touch(root: &Path, files: &[&str]) {
        for f in files {
            let path = root.join(f);
            std::fs::create_dir_all(path.parent().unwrap()).unwrap();
            std::fs::write(path, b"x").unwrap();
        }
    }

    #[test]
    fn movies_in_collections_mixed_folders_and_parts() {
        let dir = tempfile::tempdir().unwrap();
        touch(
            dir.path(),
            &[
                "Aladdin (1992)/Aladdin (1992).mkv",
                "Avatar (2009)/Avatar (2009) - 4K.mkv",
                "Avatar (2009)/Avatar (2009) - 1080p.mkv",
                "Akte X - Der Film Sammlung/Akte X - Der Film/Akte X - Der Film.mkv",
                "Akte X - Der Film Sammlung/Akte X - Jenseits der Wahrheit/film.mkv",
                "Gemischt/Erster Film (2001).mkv",
                "Gemischt/Zweiter Film (2003).mkv",
                "Gemischt/Zweiter Film (2003)-poster.jpg",
                "Lang/Lang cd1.avi",
                "Lang/Lang cd2.avi",
                "Leer/folder.jpg",
                "Scheibe/VIDEO_TS/VTS_01_1.VOB",
                "Abbild/Film.iso",
            ],
        );
        let found = walk(dir.path(), LibraryKind::Movies).unwrap();
        let mut titles: Vec<(&str, usize)> = found
            .titles
            .iter()
            .map(|t| (t.name.as_str(), t.files.len()))
            .collect();
        titles.sort();
        assert_eq!(
            titles,
            [
                ("Akte X - Der Film", 1),
                ("Akte X - Jenseits der Wahrheit", 1),
                ("Aladdin", 1),
                ("Avatar", 2),
                ("Erster Film", 1),
                ("Lang", 2),
                ("Zweiter Film", 1),
            ]
        );
        let second = found
            .titles
            .iter()
            .find(|t| t.name == "Zweiter Film")
            .unwrap();
        assert_eq!(second.folder, "Gemischt/Zweiter Film (2003).mkv");
        assert_eq!(
            second.poster.as_deref(),
            Some("Gemischt/Zweiter Film (2003)-poster.jpg")
        );
        let skipped: Vec<(&str, &str)> = found
            .skipped
            .iter()
            .map(|s| (s.path.as_str(), s.reason.as_str()))
            .collect();
        assert_eq!(
            skipped,
            [("Abbild", "iso"), ("Leer", "no_video"), ("Scheibe", "disc")]
        );
    }

    #[test]
    fn shows_report_what_they_skip() {
        let dir = tempfile::tempdir().unwrap();
        touch(
            dir.path(),
            &[
                "Billions (2016)/Staffel 1/S01E01 - Pilot.mkv",
                "Billions (2016)/Staffel 1/ohne nummer.mkv",
                "Nur Bilder/folder.jpg",
                "lose.mkv",
            ],
        );
        let found = walk(dir.path(), LibraryKind::Shows).unwrap();
        assert_eq!(found.titles.len(), 1);
        let skipped: Vec<(&str, &str)> = found
            .skipped
            .iter()
            .map(|s| (s.path.as_str(), s.reason.as_str()))
            .collect();
        assert_eq!(
            skipped,
            [
                ("Billions (2016)/Staffel 1/ohne nummer.mkv", "no_episode"),
                ("Nur Bilder", "no_video"),
                ("lose.mkv", "loose_file"),
            ]
        );
    }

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
        // Serien mit Ende, wie das Umbenennen sie schreibt
        for folder in [
            "Die Nachbarn (2005 - 2019)",
            "Die Nachbarn (2005 - )",
            "Die Nachbarn (2005-2019) [tvdbid-1]",
        ] {
            let t = parse_name(folder);
            assert_eq!(
                (t.name.as_str(), t.year),
                ("Die Nachbarn", Some(2005)),
                "{folder}"
            );
        }
    }

    #[test]
    fn a_collection_may_hold_loose_movies_next_to_movie_folders() {
        let dir = tempfile::tempdir().unwrap();
        touch(
            dir.path(),
            &[
                "Sammlung/Der Profi 2.mkv",
                "Sammlung/Der Profi (1981)/Der Profi (1981).mkv",
                "Sammlung/Subs/Der Profi 2.de.srt",
                // Ein Filmordner mit Jahr bleibt ein Film, auch mit Ordnern darin
                "Matrix (1999)/Matrix.mkv",
                "Matrix (1999)/Bonus (2001)/making-of.mkv",
            ],
        );
        let found = walk(dir.path(), LibraryKind::Movies).unwrap();
        let mut titles: Vec<&str> = found.titles.iter().map(|t| t.folder.as_str()).collect();
        titles.sort_unstable();
        assert_eq!(
            titles,
            [
                "Matrix (1999)",
                "Sammlung/Der Profi (1981)",
                "Sammlung/Der Profi 2.mkv"
            ]
        );
        assert!(found.skipped.is_empty(), "{:?}", found.skipped);
    }

    #[test]
    fn episode_numbers() {
        for (file, expected) in [
            ("Akte X S11E02.mkv", Some((11, 2))),
            ("akte.x.s01.e05.720p.mkv", Some((1, 5))),
            ("Serie - 1x02 - Titel.mkv", Some((1, 2))),
            ("Serie S01E01E02.mkv", Some((1, 1))),
            ("Serie S00E03 Special.mkv", Some((0, 3))),
            // Vierstellig: Folge 1000 ist nicht Folge 100
            (
                "S01E1000 - Mord bei Mondschein (1) [720p].mp4",
                Some((1, 1000)),
            ),
            ("One Piece S01E1089.mkv", Some((1, 1089))),
            ("Film 1920x1080.mkv", None),
            ("Serie 720x480.mkv", None),
            ("Mass Effect.mkv", None),
            ("Ohne Nummer.mkv", None),
        ] {
            assert_eq!(parse_episode(file), expected, "{file}");
        }
        for (name, season) in [
            ("season01-poster", Some(1)),
            ("Season12-Poster", Some(12)),
            ("season-specials-poster", Some(0)),
            ("season-poster", None),
            ("poster", None),
        ] {
            assert_eq!(season_of_poster(name), season, "{name}");
        }
        for (folder, expected) in [
            ("Season 01", Some(1)),
            ("Staffel 11", Some(11)),
            ("S3", Some(3)),
            ("Specials", Some(0)),
            ("Extras", None),
            ("Bonus", None),
            ("Staffel", None),
        ] {
            assert_eq!(parse_season(folder), expected, "{folder}");
        }
        assert_eq!(parse_bare_episode("Folge 3.mkv"), Some(3));
        assert_eq!(parse_bare_episode("Serie - E07 - Titel.mkv"), Some(7));
        assert_eq!(parse_bare_episode("Titel.mkv"), None);
        assert_eq!(parse_bare_episode("Folge 1024.mkv"), Some(1024));
    }
}
