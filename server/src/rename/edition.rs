//! Was eine Datei von einer anderen desselben Werks unterscheidet: die Fassung eines Films
//! („Extended“, „Director's Cut“) und der Teil einer geteilten Folge („S01E01a“).

use regex::Regex;
use std::sync::LazyLock;

/// Wörter für Fassungen: wie sie in Namen vorkommen → wie sie im neuen Namen heißen.
/// Längere Angaben zuerst, damit „Extended Cut“ nicht als „Extended“ endet.
const EDITIONS: [(&str, &str); 24] = [
    ("directors cut", "Director's Cut"),
    ("director cut", "Director's Cut"),
    ("extended edition", "Extended Edition"),
    ("extended cut", "Extended Cut"),
    ("theatrical cut", "Theatrical Cut"),
    ("special edition", "Special Edition"),
    ("ultimate edition", "Ultimate Edition"),
    ("final cut", "Final Cut"),
    ("kino fassung", "Kinofassung"),
    ("comedy fassung", "Comedy Fassung"),
    ("extended", "Extended"),
    ("uncut", "Uncut"),
    ("unrated", "Unrated"),
    ("kinofassung", "Kinofassung"),
    ("langfassung", "Langfassung"),
    ("theatrical", "Theatrical"),
    ("remastered", "Remastered"),
    ("regrade", "Regrade"),
    ("regraded", "Regrade"),
    ("widescreen", "Widescreen"),
    ("redux", "Redux"),
    ("imax", "IMAX"),
    ("3d", "3D"),
    ("dc", "Director's Cut"),
];

/// Kleine Wörter ohne Satzzeichen: „Der.Film-(Director's Cut)“ → `der film directors cut`
fn words(text: &str) -> Vec<String> {
    text.to_lowercase()
        .replace(['\'', '’'], "")
        .split(|c: char| !c.is_alphanumeric())
        .filter(|w| !w.is_empty())
        .map(str::to_owned)
        .collect()
}

/// Die Fassungen, die in `names` stehen, in der Reihenfolge ihres Auftretens und jede nur
/// einmal. Was schon im Titel der Quelle steht („Uncut Gems“, „Step Up 3D“), zählt nicht.
pub(super) fn editions(names: &[&str], title: &str) -> Vec<&'static str> {
    let own = format!(" {} ", words(title).join(" "));
    let mut found: Vec<&'static str> = Vec::new();
    for name in names {
        let list = words(name);
        let mut at = 0;
        while at < list.len() {
            let hit = EDITIONS.iter().find_map(|(phrase, canonical)| {
                let parts: Vec<&str> = phrase.split(' ').collect();
                let fits = list.len() - at >= parts.len()
                    && parts.iter().zip(&list[at..]).all(|(p, w)| *p == w);
                (fits && !own.contains(&format!(" {phrase} "))).then_some((parts.len(), *canonical))
            });
            match hit {
                Some((len, canonical)) => {
                    if !found.contains(&canonical) {
                        found.push(canonical);
                    }
                    at += len;
                }
                None => at += 1,
            }
        }
    }
    found
}

/// Der Titel ohne Jahr und ohne Fassung am Ende, dazu die Fassungen, die dort standen.
/// Gespeicherte Titel stammen oft aus alten NFO-Dateien: „Amadeus (Directors Cut)“,
/// „Der Hobbit - Smaugs Einöde Extended (2013)“. Der Ordner nennt nur das Werk. „3D“ und
/// „DC“ am Ende bleiben: Sie gehören oft zum Titel selbst.
/// Der Titel ohne „(1999)“: Das Jahr steht im Namen ohnehin dahinter
pub(super) fn without_year(title: &str) -> String {
    static YEAR: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"\s*\(\d{4}\)").unwrap());
    YEAR.replace_all(title, "").trim().to_owned()
}

pub(super) fn split_title(title: &str) -> (String, Vec<&'static str>) {
    static GROUP: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"\s*\(([^()]*)\)\s*$").unwrap());
    let mut work = without_year(title);
    let mut found = Vec::new();
    loop {
        let trimmed = work.trim_end_matches([' ', '-', '–']).to_owned();
        // „(Directors Cut)“: eine Klammer, die nur Fassungen nennt
        if let Some(c) = GROUP.captures(&trimmed) {
            let inside = &c[1];
            let all = editions(&[inside], "");
            if !all.is_empty() && words(inside).join(" ") == covered(inside) {
                found.splice(0..0, all);
                work = trimmed[..c.get(0).map_or(0, |m| m.start())].to_owned();
                continue;
            }
        }
        // „… Extended“: eine Fassung als letzte Wörter
        let list = words(&trimmed);
        let hit = EDITIONS.iter().find(|(phrase, _)| {
            let parts: Vec<&str> = phrase.split(' ').collect();
            !matches!(*phrase, "3d" | "dc")
                && list.len() > parts.len()
                && list[list.len() - parts.len()..]
                    .iter()
                    .zip(&parts)
                    .all(|(w, p)| w == p)
        });
        let Some((phrase, canonical)) = hit else {
            work = trimmed;
            break;
        };
        // So viele Wörter vom Ende des Titels abschneiden, wie die Angabe hat
        let mut cut = trimmed.as_str();
        for _ in 0..phrase.split(' ').count() {
            cut = cut
                .trim_end_matches(|c: char| !c.is_alphanumeric())
                .trim_end_matches(|c: char| c.is_alphanumeric() || c == '\'' || c == '’');
        }
        found.insert(0, *canonical);
        work = cut.to_owned();
    }
    found.dedup();
    (
        work.trim_end_matches([' ', '-', '–', ',']).to_owned(),
        found,
    )
}

/// Die Wörter von `text`, soweit sie zu Fassungen gehören, wieder zusammengesetzt
fn covered(text: &str) -> String {
    let list = words(text);
    let mut out = Vec::new();
    let mut at = 0;
    while at < list.len() {
        let hit = EDITIONS.iter().find_map(|(phrase, _)| {
            let parts: Vec<&str> = phrase.split(' ').collect();
            let fits = list.len() - at >= parts.len()
                && parts.iter().zip(&list[at..]).all(|(p, w)| *p == w);
            fits.then_some(parts.len())
        });
        match hit {
            Some(len) => {
                out.extend(list[at..at + len].iter().cloned());
                at += len;
            }
            None => at += 1,
        }
    }
    out.join(" ")
}

/// Der Buchstabe des Teils, wenn eine Folge auf mehrere Dateien verteilt ist:
/// „S01E01b“ → `b`, „(Teil 2)“ → `b`. `numbered`: auch eine einzelne Ziffer in Klammern am
/// Ende („… (2)“) zählt; das gilt nur, wenn sich mehrere Dateien eine Folge teilen.
pub(super) fn part_letter(file: &str, numbered: bool) -> Option<char> {
    static LETTER: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?i)s\d{1,4}[ ._-]*e\d{1,4}([a-f])(?:[^a-z0-9]|$)").unwrap());
    static TEIL: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?i)\((?:teil|part)\s*([1-6])\)").unwrap());
    static NUMBER: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"\(([1-6])\)").unwrap());
    if let Some(c) = LETTER.captures(file) {
        return c[1].to_lowercase().chars().next();
    }
    let digit = TEIL.captures(file).or_else(|| {
        numbered
            .then(|| NUMBER.captures_iter(file).last())
            .flatten()
    })?;
    let n: u8 = digit[1].parse().ok()?;
    Some(char::from(b'a' + n - 1))
}

/// Der Titel eines Teils aus dem alten Dateinamen (ohne Endung): was hinter der letzten
/// Folgennummer steht, ohne Angaben in eckigen Klammern und ohne die Nummer des Teils.
/// Die Quelle kennt je Folge nur einen Titel; die Teile haben oft eigene.
pub(super) fn part_title(stem: &str) -> Option<String> {
    static NUMBER: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?i)s\d{1,4}[ ._-]*e\d{1,4}[a-f]?(?:-e\d{1,4})*").unwrap());
    static NOISE: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)\[[^\]]*\]|\((?:teil|part)\s*[1-6]\)|\([1-6]\)\s*$").unwrap()
    });
    let rest = NUMBER
        .find_iter(stem)
        .last()
        .map_or(stem, |m| &stem[m.end()..]);
    let rest = NOISE.replace_all(rest, " ");
    let title = rest
        .trim_matches(|c: char| c.is_whitespace() || matches!(c, '-' | '_' | '.'))
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ");
    let title = NOISE.replace_all(&title, "").trim().to_owned();
    (!title.is_empty()).then_some(title)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn editions_come_from_any_name_once() {
        let of = |names: &[&str], title| editions(names, title).join(" ");
        assert_eq!(
            of(
                &["Der Herr der Ringe (1) - Die Gefährten (2001) (Extended) (Regrade)"],
                "Der Herr der Ringe - Die Gefährten"
            ),
            "Extended Regrade"
        );
        assert_eq!(of(&["Amadeus DC (1984)"], "Amadeus"), "Director's Cut");
        assert_eq!(
            of(
                &[
                    "Halloween (2007) (Directors Cut)",
                    "Halloween.2007.Director's.Cut"
                ],
                "Halloween"
            ),
            "Director's Cut"
        );
        assert_eq!(
            of(
                &["Die unendliche Geschichte (1984) (Remastered, Uncut)"],
                "Die unendliche Geschichte"
            ),
            "Remastered Uncut"
        );
        assert_eq!(
            of(
                &["Independence Day (1996) Extended Edition"],
                "Independence Day"
            ),
            "Extended Edition"
        );
        assert_eq!(
            of(
                &[
                    "Charleston (1977) (Langfassung)",
                    "Bud Spencer & Terence Hill Sammlung 4K-HDR-Regrade"
                ],
                "Charleston - Zwei Fäuste räumen auf"
            ),
            "Langfassung Regrade"
        );
        assert_eq!(
            of(
                &["Vier Fäuste für ein Halleluja - Kino Fassung (1971)"],
                "Vier Fäuste für ein Halleluja"
            ),
            "Kinofassung"
        );
        // Was zum Titel gehört, ist keine Fassung
        assert_eq!(of(&["Uncut Gems (2019)"], "Uncut Gems"), "");
        assert_eq!(of(&["Step Up 3D (2010)"], "Step Up 3D"), "");
        // Teile eines Worts zählen nicht
        assert_eq!(of(&["Dcinema (2001)", "Extendedness"], "X"), "");
        assert_eq!(of(&["Alien (1979)"], "Alien"), "");
    }

    #[test]
    fn titles_lose_year_and_edition() {
        let split = |t| {
            let (work, found) = split_title(t);
            (work, found.join(" "))
        };
        assert_eq!(
            split("Amadeus (Directors Cut)"),
            ("Amadeus".into(), "Director's Cut".into())
        );
        assert_eq!(
            split("Der Hobbit - Smaugs Einöde Extended (2013)"),
            ("Der Hobbit - Smaugs Einöde".into(), "Extended".into())
        );
        assert_eq!(
            split("Halloween Directors Cut (2007)"),
            ("Halloween".into(), "Director's Cut".into())
        );
        assert_eq!(
            split("Avatar - Aufbruch nach Pandora (Regraded)"),
            ("Avatar - Aufbruch nach Pandora".into(), "Regrade".into())
        );
        assert_eq!(
            split("Sabrina - Verhext in Italien (1999)"),
            ("Sabrina - Verhext in Italien".into(), String::new())
        );
        assert_eq!(
            split("Alf - Der Film (Remastered)"),
            ("Alf - Der Film".into(), "Remastered".into())
        );
        // Was zum Titel gehört, bleibt
        assert_eq!(split("Uncut Gems"), ("Uncut Gems".into(), String::new()));
        assert_eq!(split("Step Up 3D"), ("Step Up 3D".into(), String::new()));
        assert_eq!(split("Extended"), ("Extended".into(), String::new()));
        assert_eq!(
            split("Kevin: Allein zu Haus?"),
            ("Kevin: Allein zu Haus?".into(), String::new())
        );
        assert_eq!(
            split("Der Film (Teil 2)"),
            ("Der Film (Teil 2)".into(), String::new())
        );
    }

    #[test]
    fn parts_of_an_episode() {
        assert_eq!(
            part_letter("S01E01a - Maedchen sind doof [576p].mkv", false),
            Some('a')
        );
        assert_eq!(
            part_letter("S01E01 - S01E01b - Gemeinsam einsam [480p].mkv", false),
            Some('b')
        );
        assert_eq!(
            part_letter("S04E01 - Trapper ist weg (Teil 2) [1080p].mkv", false),
            Some('b')
        );
        assert_eq!(
            part_letter("S01E309 - Der Beweis (3) [720p].mkv", false),
            None
        );
        assert_eq!(
            part_letter("S01E309 - Der Beweis (3) [720p].mkv", true),
            Some('c')
        );
        assert_eq!(part_letter("S01E02 - Der Umzug.mkv", true), None);
        // „S01E02e“ wäre ein Wort, kein Teil: nach dem Buchstaben muss der Name enden
        assert_eq!(part_letter("S01E02ende.mkv", false), None);
    }

    #[test]
    fn titles_of_parts_come_from_the_file() {
        assert_eq!(
            part_title("S01E01b - Regenbogen und der Puck [576p]").as_deref(),
            Some("Regenbogen und der Puck")
        );
        assert_eq!(
            part_title("S01E01 - S01E01b - Gemeinsam einsam [480p]").as_deref(),
            Some("Gemeinsam einsam")
        );
        assert_eq!(
            part_title("S11E05a - Die kopflose Leiche aus dem 18. Jahrhundert (1) [480p]")
                .as_deref(),
            Some("Die kopflose Leiche aus dem 18. Jahrhundert")
        );
        assert_eq!(
            part_title("S04E01 - Trapper ist weg Hunnicutt ante portas (Teil 2) [1080p]")
                .as_deref(),
            Some("Trapper ist weg Hunnicutt ante portas")
        );
        assert_eq!(part_title("S02E01-E02 [480p]"), None);
    }
}
