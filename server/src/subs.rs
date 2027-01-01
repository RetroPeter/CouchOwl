//! Untertitel als eigene Dateien neben dem Video: Text (`.srt`, `.ass`, `.ssa`, `.vtt`) und
//! VobSub (`.idx` mit `.sub`). Sie liegen neben der Datei (Name beginnt wie das Video) oder in
//! einem Ordner `Subs`/`Subtitles`/`Untertitel`, bei Serien auch in `Subs/<Folge>/`.
//! Gelesen wird bei jeder Anfrage neu; die Reihenfolge ist fest (nach Pfad), damit eine
//! Nummer bei der Auswahl und beim Abholen dieselbe Datei meint.

use crate::probe::Subtitle;
use crate::scan::{VIDEO, extension_in, is_extra, stem};
use std::path::{Path, PathBuf};

pub(crate) const FOLDERS: [&str; 3] = ["subs", "subtitles", "untertitel"];
/// Größer ist keine `.idx`; mehr wird nicht gelesen
const MAX_IDX: u64 = 1024 * 1024;

#[derive(Debug, Clone, PartialEq)]
pub struct External {
    pub path: PathBuf,
    /// Wie ffprobe es nennt: `subrip`, `ass`, `webvtt` oder `dvd_subtitle`
    pub codec: &'static str,
    /// Sprache wie in den Spuren der Datei (`ger`, `eng` …), aus dem Namen oder der `.idx`
    pub language: Option<String>,
    pub forced: bool,
    /// Für Hörgeschädigte (SDH, CC)
    pub sdh: bool,
    /// Spur innerhalb einer `.idx` mit mehreren Sprachen
    pub stream: usize,
}

impl External {
    pub fn image(&self) -> bool {
        self.codec == "dvd_subtitle"
    }

    /// Wie eine Spur der Datei, damit die App beide gleich zeigt
    pub fn as_subtitle(&self) -> Subtitle {
        Subtitle {
            codec: self.codec.to_owned(),
            language: self.language.clone(),
            title: None,
            forced: self.forced,
            sdh: self.sdh,
            external: true,
        }
    }
}

/// Alle Untertitel-Dateien, die zu [video] gehören.
pub fn find(video: &Path) -> Vec<External> {
    let (Some(dir), Some(name)) = (video.parent(), video.file_name().and_then(|n| n.to_str()))
    else {
        return Vec::new();
    };
    let own = stem(name).to_lowercase();
    let Ok(entries) = std::fs::read_dir(dir) else {
        return Vec::new();
    };
    let mut files = Vec::new();
    let mut folders = Vec::new();
    let mut videos = 0;
    for entry in entries.flatten() {
        let Ok(n) = entry.file_name().into_string() else {
            continue;
        };
        let is_dir = entry.file_type().is_ok_and(|t| t.is_dir());
        if is_dir && FOLDERS.contains(&n.to_lowercase().as_str()) {
            folders.push(entry.path());
        } else if !is_dir && extension_in(&n, &VIDEO) && !is_extra(&n) {
            videos += 1;
        } else if !is_dir && stem(&n).to_lowercase().starts_with(&own) {
            files.push(entry.path());
        }
    }
    for folder in folders {
        let Ok(entries) = std::fs::read_dir(&folder) else {
            continue;
        };
        for entry in entries.flatten() {
            let Ok(n) = entry.file_name().into_string() else {
                continue;
            };
            if entry.file_type().is_ok_and(|t| t.is_dir()) {
                // Serien: ein Ordner je Folge, benannt wie die Folge
                if n.to_lowercase() == own
                    && let Ok(inner) = std::fs::read_dir(entry.path())
                {
                    files.extend(inner.flatten().map(|e| e.path()).filter(|p| p.is_file()));
                }
            // Liegt nur ein Video im Ordner, gehört ihm alles in `Subs`, wie auch immer es heißt
            } else if videos == 1 || stem(&n).to_lowercase().starts_with(&own) {
                files.push(entry.path());
            }
        }
    }
    files.sort();
    files.dedup();
    files.iter().flat_map(|p| read(p, &own)).collect()
}

fn read(path: &Path, own: &str) -> Vec<External> {
    let Some(name) = path.file_name().and_then(|n| n.to_str()) else {
        return Vec::new();
    };
    let lower = stem(name).to_lowercase();
    // Was nach dem Namen des Videos kommt, beschreibt den Untertitel: „Film.de.forced.srt“
    let rest = lower.strip_prefix(own).unwrap_or(&lower);
    let tokens: Vec<&str> = rest
        .split(['.', '-', '_', ' ', '[', ']', '(', ')'])
        .filter(|t| !t.is_empty())
        .collect();
    let from_name = tokens.iter().rev().find_map(|t| language(t));
    let forced = tokens.contains(&"forced");
    let sdh = tokens.iter().any(|t| matches!(*t, "sdh" | "cc" | "hi"));
    let one = |codec, language| External {
        path: path.to_owned(),
        codec,
        language,
        forced,
        sdh,
        stream: 0,
    };
    let ext = path
        .extension()
        .and_then(|e| e.to_str())
        .map(str::to_ascii_lowercase);
    match ext.as_deref() {
        Some("srt") => vec![one("subrip", from_name)],
        Some("ass" | "ssa") => vec![one("ass", from_name)],
        Some("vtt") => vec![one("webvtt", from_name)],
        // VobSub nur mit dem Bild-Teil daneben
        Some("idx")
            if path.with_extension("sub").is_file() || path.with_extension("SUB").is_file() =>
        {
            let languages = idx_languages(path);
            if languages.is_empty() {
                return vec![one("dvd_subtitle", from_name)];
            }
            languages
                .into_iter()
                .enumerate()
                .map(|(stream, l)| External {
                    stream,
                    ..one("dvd_subtitle", l.or_else(|| from_name.clone()))
                })
                .collect()
        }
        _ => Vec::new(),
    }
}

/// Eine `.idx` mit nur Spur [stream]: der Kopf und der Teil ab ihrer `id:`-Zeile. Die
/// Verweise in die `.sub` bleiben gültig. So zeigt der Player genau die gewählte Sprache.
pub fn idx_for(path: &Path, stream: usize) -> std::io::Result<String> {
    use std::io::Read;
    let mut text = String::new();
    std::fs::File::open(path)?
        .take(MAX_IDX)
        .read_to_string(&mut text)?;
    let mut out = String::new();
    let mut current: Option<usize> = None;
    for line in text.lines() {
        if line.trim_start().starts_with("id:") {
            current = Some(current.map_or(0, |c| c + 1));
        }
        if current.is_none_or(|c| c == stream) {
            out.push_str(line);
            out.push('\n');
        }
    }
    Ok(out)
}

/// Die Sprachen einer `.idx`, eine je Spur: Zeilen wie `id: de, index: 0`.
fn idx_languages(path: &Path) -> Vec<Option<String>> {
    use std::io::Read;
    let mut text = String::new();
    let read = std::fs::File::open(path).and_then(|f| f.take(MAX_IDX).read_to_string(&mut text));
    if read.is_err() {
        return Vec::new();
    }
    text.lines()
        .filter_map(|l| l.trim().strip_prefix("id:"))
        .map(|rest| language(rest.split(',').next().unwrap_or("").trim()))
        .collect()
}

/// Sprache aus einem Namensteil, als Kürzel wie in den Spuren der Datei.
fn language(token: &str) -> Option<String> {
    let code = match token.to_lowercase().as_str() {
        "de" | "ger" | "deu" | "german" | "deutsch" => "ger",
        "en" | "eng" | "english" | "englisch" => "eng",
        "fr" | "fre" | "fra" | "french" | "französisch" => "fre",
        "es" | "spa" | "spanish" | "spanisch" => "spa",
        "it" | "ita" | "italian" | "italienisch" => "ita",
        "ja" | "jpn" | "japanese" | "japanisch" => "jpn",
        "nl" | "dut" | "nld" | "dutch" => "dut",
        "pt" | "por" | "portuguese" => "por",
        "ru" | "rus" | "russian" => "rus",
        "pl" | "pol" | "polish" => "pol",
        "tr" | "tur" | "turkish" => "tur",
        "sv" | "swe" | "swedish" => "swe",
        "da" | "dan" | "danish" => "dan",
        "no" | "nor" | "norwegian" => "nor",
        "fi" | "fin" | "finnish" => "fin",
        "cs" | "cze" | "ces" | "czech" => "cze",
        "hu" | "hun" | "hungarian" => "hun",
        "zh" | "chi" | "zho" | "chinese" => "chi",
        "ko" | "kor" | "korean" => "kor",
        _ => return None,
    };
    Some(code.to_owned())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn touch(path: &Path, text: &str) {
        std::fs::create_dir_all(path.parent().unwrap()).unwrap();
        std::fs::write(path, text).unwrap();
    }

    #[test]
    fn beside_the_file_and_in_subs() {
        let dir = tempfile::tempdir().unwrap();
        let film = dir.path().join("Zoomania 2 (2025)");
        let video = film.join("Zoomania 2 (2025).mkv");
        touch(&video, "");
        touch(&film.join("Zoomania 2 (2025).de.forced.srt"), "");
        touch(&film.join("Zoomania 2 (2025).en.sdh.ass"), "");
        touch(&film.join("Anderes.srt"), "");
        touch(
            &film.join("Subs/tm-zoomania2-1080p-eng.idx"),
            "id: en, index: 0\n",
        );
        touch(&film.join("Subs/tm-zoomania2-1080p-eng.sub"), "");
        touch(
            &film.join("Subs/tm-zoomania2-1080p.idx"),
            "# VobSub index file\nid: de, index: 0\nid: fr, index: 1\n",
        );
        touch(&film.join("Subs/tm-zoomania2-1080p.sub"), "");
        touch(&film.join("Subs/tm-zoomania2-1080p.sfv"), "");
        // Ohne .sub kein VobSub
        touch(&film.join("Subs/einsam.idx"), "id: de, index: 0\n");

        let got: Vec<_> = find(&video)
            .into_iter()
            .map(|e| (e.codec, e.language, e.forced, e.sdh, e.stream))
            .collect();
        let s = |l: &str| Some(l.to_owned());
        assert_eq!(
            got,
            // Nach Pfad: „Subs/…“ vor „Zoomania …“
            [
                ("dvd_subtitle", s("eng"), false, false, 0),
                ("dvd_subtitle", s("ger"), false, false, 0),
                ("dvd_subtitle", s("fre"), false, false, 1),
                ("subrip", s("ger"), true, false, 0),
                ("ass", s("eng"), false, true, 0),
            ]
        );
    }

    #[test]
    fn idx_keeps_header_and_one_stream() {
        let dir = tempfile::tempdir().unwrap();
        let idx = dir.path().join("a.idx");
        touch(
            &idx,
            "# VobSub\nsize: 720x576\nid: de, index: 0\ntimestamp: 00:00:01:000, filepos: 000000000\nid: fr, index: 1\ntimestamp: 00:00:02:000, filepos: 000000800\n",
        );
        assert_eq!(
            idx_for(&idx, 1).unwrap(),
            "# VobSub\nsize: 720x576\nid: fr, index: 1\ntimestamp: 00:00:02:000, filepos: 000000800\n"
        );
    }

    #[test]
    fn episodes_only_take_their_own() {
        let dir = tempfile::tempdir().unwrap();
        let season = dir.path().join("Serie/Staffel 1");
        let one = season.join("Serie S01E01.mkv");
        touch(&one, "");
        touch(&season.join("Serie S01E02.mkv"), "");
        touch(&season.join("Subs/Serie S01E01/2_German.srt"), "");
        touch(&season.join("Subs/Serie S01E02/2_German.srt"), "");
        touch(&season.join("Subs/Serie S01E02.en.srt"), "");
        touch(&season.join("Subs/fremd.srt"), "");
        let got = find(&one);
        assert_eq!(got.len(), 1);
        assert!(got[0].path.ends_with("Subs/Serie S01E01/2_German.srt"));
        assert_eq!(got[0].language.as_deref(), Some("ger"));
    }
}
