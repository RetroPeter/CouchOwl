//! Automatischer Abgleich nach dem Einlesen. Ein Titel mit Nummer aus der NFO wird ohne
//! Suche abgeglichen; sonst bekommt jeder Treffer der Suche Punkte (Titel, Jahr,
//! Originaltitel, Laufzeit bzw. Staffeln). Übernommen wird nur ein sicherer Treffer, und nur
//! in leere Felder. Alles andere landet in `auto_review`, dort entscheidet der Verwalter.
//! Findet die Quelle mit dem Titel nichts, folgen andere Schreibweisen ([`variants`]).

use super::apply::{self, Options};
use super::{Candidate, Details, Keys, Kind, MetaError, MetaResult};
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use regex::Regex;
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use std::sync::LazyLock;
use std::time::Duration;

/// Was sich je Bibliothek übernehmen lässt, in der Reihenfolge der Einstellungen
pub const FIELD_KEYS: [&str; 15] = [
    "plot",
    "cast",
    "genres",
    "age",
    "ratings",
    "cover",
    "backdrop",
    "logo",
    "trailer",
    "seasons",
    "episode_names",
    "episode_plots",
    "episode_images",
    "more",
    "title",
];
/// „Weitere Angaben“
const MORE: [&str; 6] = [
    "original_title",
    "year",
    "runtime_min",
    "premiered",
    "studios",
    "tagline",
];
/// Pause zwischen zwei Titeln, damit die Quellen den Server nicht ausbremsen
const PAUSE: Duration = Duration::from_millis(300);

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(default)]
pub struct Settings {
    /// Nach jedem Einlesen abgleichen
    pub enabled: bool,
    /// Titel mit Nummer aus der NFO ohne Suche
    pub by_id: bool,
    /// Titel ohne Nummer über Name und Jahr suchen
    pub search: bool,
    pub tmdb: bool,
    pub tvdb: bool,
    /// Nur Bewertungen
    pub omdb: bool,
    /// Darunter wird nichts übernommen
    pub min_score: i64,
    /// Prozentpunkte Vorsprung vor dem zweiten Treffer
    pub lead: i64,
    pub fields: Vec<String>,
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            enabled: true,
            by_id: true,
            search: true,
            tmdb: true,
            tvdb: true,
            omdb: true,
            min_score: 80,
            lead: 15,
            fields: FIELD_KEYS
                .iter()
                .filter(|f| **f != "title")
                .map(|f| (*f).to_owned())
                .collect(),
        }
    }
}

impl Settings {
    pub async fn load(db: &sqlx::SqlitePool, library: i64) -> ApiResult<Self> {
        let stored: Option<Option<String>> =
            sqlx::query_scalar("SELECT auto_match FROM libraries WHERE id = ?")
                .bind(library)
                .fetch_optional(db)
                .await?;
        let stored = stored.ok_or(ApiError::not_found("not_found"))?;
        Ok(stored
            .and_then(|s| serde_json::from_str(&s).ok())
            .unwrap_or_default())
    }

    pub fn valid(&self) -> bool {
        (50..=100).contains(&self.min_score)
            && (0..=50).contains(&self.lead)
            && self.fields.iter().all(|f| FIELD_KEYS.contains(&f.as_str()))
    }

    /// Die Felder, wie `apply` sie kennt
    fn apply_fields(&self) -> HashSet<String> {
        self.fields
            .iter()
            .flat_map(|f| match f.as_str() {
                "more" => MORE.to_vec(),
                other => vec![other],
            })
            .map(str::to_owned)
            .collect()
    }

    pub fn options(&self) -> Options {
        Options {
            fields: Some(self.apply_fields()),
            only_empty: true,
            folder_title_empty: true,
            ignore_locks: false,
        }
    }

    /// „Passt“ in der Prüfliste: Der Verwalter hat den Treffer bestätigt. Alles Angehakte
    /// wird überschrieben, Titel und Cover immer; gesperrte Felder bleiben.
    pub fn confirmed(&self) -> Options {
        let mut fields = self.apply_fields();
        fields.extend(["title".to_owned(), "cover".to_owned()]);
        Options {
            fields: Some(fields),
            only_empty: false,
            folder_title_empty: true,
            ignore_locks: false,
        }
    }

    /// Die Schlüssel ohne die Quellen, die diese Bibliothek nicht fragt
    pub fn keys(&self, keys: &Keys) -> Keys {
        let mut keys = keys.clone();
        keys.off = super::Off {
            tmdb: !self.tmdb,
            tvdb: !self.tvdb,
            omdb: !self.omdb,
        };
        keys
    }
}

/// Was über den Titel hier bekannt ist
#[derive(Debug, Default, Clone)]
pub struct Local {
    pub title: String,
    pub original_title: Option<String>,
    pub year: Option<i64>,
    pub runtime_min: Option<i64>,
    pub seasons: Option<i64>,
}

/// Ein Vorschlag mit Punkten; so steht er auch in der Prüfliste
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
pub struct Suggestion {
    pub source: String,
    pub id: String,
    pub title: String,
    pub year: Option<i64>,
    pub image: Option<String>,
    pub score: i64,
    pub runtime_min: Option<i64>,
    pub seasons: Option<i64>,
}

/// Klein, ohne Satzzeichen und ohne Artikel am Anfang
pub(crate) fn norm(text: &str) -> String {
    const ARTICLES: [&str; 11] = [
        "der", "die", "das", "the", "a", "an", "le", "la", "les", "el", "il",
    ];
    let plain: String = text
        .to_lowercase()
        .replace('&', " and ")
        .chars()
        .map(|c| if c.is_alphanumeric() { c } else { ' ' })
        .collect();
    let mut words: Vec<&str> = plain.split_whitespace().collect();
    if words.len() > 1 && ARTICLES.contains(&words[0]) {
        words.remove(0);
    }
    words.join(" ")
}

/// Schneidet Jahreszahlen in Klammern am Ende ab: „Film (2006)“ → „Film“ und 2006. So
/// stehen sie in alten NFO-Dateien und in getippten Suchtexten. Eine Zahl ohne Klammern
/// bleibt Titel („Blade Runner 2049“).
pub(crate) fn split_year(text: &str) -> (String, Option<i64>) {
    static END: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"^(.*\S)\s*\((\d{4})\)\s*$").unwrap());
    let mut rest = text.trim();
    let mut year = None;
    while let Some(c) = END.captures(rest) {
        year = year.or(c[2].parse().ok());
        rest = c.get(1).map_or("", |m| m.as_str());
    }
    (rest.to_owned(), year)
}

/// „Name - Titel“ → (Name, Titel), getrennt am ersten Strich zwischen Leerzeichen
pub(crate) fn parts(title: &str) -> Option<(String, String)> {
    let (at, sep) = [" - ", " – ", " — "]
        .iter()
        .filter_map(|sep| title.find(sep).map(|at| (at, *sep)))
        .min()?;
    let (name, rest) = (title[..at].trim(), title[at + sep.len()..].trim());
    (!name.is_empty() && !rest.is_empty()).then(|| (name.to_owned(), rest.to_owned()))
}

/// Weitere Schreibweisen für die Suche, wenn die Quelle mit dem Titel nichts findet:
/// Satzzeichen als Leerzeichen, mit `with_parts` die Teile um „ - “ einzeln, dann ohne das
/// letzte Wort, bis zwei Wörter bleiben. Höchstens sechs, jede kostet eine Anfrage.
pub(crate) fn variants(title: &str, with_parts: bool) -> Vec<String> {
    let plain: String = title
        .chars()
        .map(|c| if c.is_alphanumeric() { c } else { ' ' })
        .collect();
    let words: Vec<&str> = plain.split_whitespace().collect();
    let mut list = vec![words.join(" ")];
    if with_parts && let Some((name, rest)) = parts(title) {
        list.extend([rest, name]);
    }
    list.extend((2..words.len()).rev().map(|n| words[..n].join(" ")));
    let mut seen = HashSet::from([title.trim().to_lowercase()]);
    list.retain(|v| !v.is_empty() && seen.insert(v.to_lowercase()));
    list.truncate(6);
    list
}

/// Belegt, dass vor dem Strich nur ein Name steht: Er heißt wie der Sammelordner, in dem
/// der Titel liegt, oder er ist eine Person des gefundenen Films.
fn named(name: &str, folder: &str, found: &Details) -> bool {
    const ENDINGS: [&str; 5] = [" sammlung", " collection", " kollektion", " reihe", " box"];
    let name = norm(name);
    let collection = folder.rsplit('/').nth(1).map(norm).map(|parent| {
        ENDINGS
            .iter()
            .find_map(|ending| parent.strip_suffix(ending))
            .unwrap_or(&parent)
            .to_owned()
    });
    !name.is_empty()
        && (collection.as_deref() == Some(name.as_str())
            || found.people.iter().any(|p| norm(&p.name) == name))
}

/// Tippfehler: ein Zeichen Unterschied ab 5 Zeichen, zwei ab 10. Kürzere Titel und andere
/// Ziffern („Teil 2“ gegen „Teil 3“) sind ein anderer Film.
fn near(a: &str, b: &str) -> bool {
    let digits = |text: &str| -> String { text.chars().filter(char::is_ascii_digit).collect() };
    if digits(a) != digits(b) {
        return false;
    }
    let (a, b): (Vec<char>, Vec<char>) = (a.chars().collect(), b.chars().collect());
    let allowed = match a.len().min(b.len()) {
        0..=4 => return false,
        5..=9 => 1,
        _ => 2,
    };
    a.len().abs_diff(b.len()) <= allowed && distance(&a, &b) <= allowed
}

/// Editierabstand: so viele Zeichen sind einzufügen, zu löschen oder zu ersetzen
fn distance(a: &[char], b: &[char]) -> usize {
    let mut row: Vec<usize> = (0..=b.len()).collect();
    for (i, ca) in a.iter().enumerate() {
        let mut diagonal = row[0];
        row[0] = i + 1;
        for (j, cb) in b.iter().enumerate() {
            let next = (diagonal + usize::from(ca != cb))
                .min(row[j] + 1)
                .min(row[j + 1] + 1);
            diagonal = row[j + 1];
            row[j + 1] = next;
        }
    }
    row[b.len()]
}

/// Der Teil vor dem Untertitel: „Akte X – Der Film“ → „Akte X“
fn main_part(text: &str) -> String {
    let cut = [":", " – ", " — ", " - "]
        .iter()
        .filter_map(|s| text.find(s))
        .min()
        .unwrap_or(text.len());
    norm(&text[..cut])
}

/// 40 gleich, auch wenn nur Leerzeichen anders sitzen („zuhaus“ = „zu Haus“). 20 ähnlich:
/// ein Untertitel fehlt oder weicht ab, oder ein Tippfehler. Sonst 0.
pub(crate) fn title_points(local: &str, remote: &str) -> i64 {
    let (a, b) = (norm(local), norm(remote));
    if a.is_empty() || b.is_empty() {
        return 0;
    }
    let (tight_a, tight_b) = (a.replace(' ', ""), b.replace(' ', ""));
    if tight_a == tight_b {
        return 40;
    }
    let prefix = |long: &str, short: &str| long.starts_with(&format!("{short} "));
    let main = main_part(local);
    if prefix(&a, &b)
        || prefix(&b, &a)
        || (!main.is_empty() && main == main_part(remote))
        || near(&tight_a, &tight_b)
    {
        20
    } else {
        0
    }
}

/// Punkte eines Treffers, höchstens 100. Laufzeit bzw. Staffeln kennt erst `details`.
pub fn score(local: &Local, c: &Candidate, runtime_min: Option<i64>, seasons: Option<i64>) -> i64 {
    let title = title_points(&local.title, &c.title).max(
        c.original_title
            .as_deref()
            .map_or(0, |o| title_points(&local.title, o)),
    );
    let year = match (local.year, c.year) {
        (Some(a), Some(b)) if a == b => 25,
        (Some(a), Some(b)) if (a - b).abs() == 1 => 10,
        _ => 0,
    };
    let same = |a: &str, b: &str| !norm(a).is_empty() && norm(a) == norm(b);
    let original = match (&local.original_title, &c.original_title) {
        (Some(mine), Some(theirs)) => same(mine, theirs),
        // Hier unbekannt: kein Widerspruch, wenn der Titel gleich ist
        (None, Some(theirs)) => same(&local.title, theirs) || title == 40,
        (None, None) => title == 40,
        (Some(_), None) => false,
    };
    let length = match (local.runtime_min, runtime_min, local.seasons, seasons) {
        (Some(a), Some(b), _, _) if (a - b).abs() <= 5 => 10,
        (_, _, Some(a), Some(b)) if a == b => 10,
        _ => 0,
    };
    (title + year + if original { 15 } else { 0 } + length).min(100)
}

/// Warum ein Titel in die Prüfliste kommt
#[derive(Debug, PartialEq, Clone, Copy)]
pub enum Unsure {
    /// Kein Treffer bei den Quellen
    None,
    /// Unter dem Mindestwert, und im Ordnernamen steht kein Jahr
    NoYear,
    BelowMin,
    /// Zwei Treffer dicht beieinander
    Close,
    /// Nur der Teil nach dem Strich passt, und für den Namen davor fehlt der Beleg
    Part,
}

impl Unsure {
    pub const fn code(self) -> &'static str {
        match self {
            Self::None => "none",
            Self::NoYear => "no_year",
            Self::BelowMin => "below_min",
            Self::Close => "close",
            Self::Part => "part",
        }
    }
}

/// Der sichere Treffer, sonst der Grund. `scores` absteigend sortiert.
pub fn decide(scores: &[i64], local_year: Option<i64>, s: &Settings) -> Result<(), Unsure> {
    let Some(&best) = scores.first() else {
        return Err(Unsure::None);
    };
    if best < s.min_score {
        return Err(if local_year.is_none() {
            Unsure::NoYear
        } else {
            Unsure::BelowMin
        });
    }
    match scores.get(1) {
        Some(&second) if best - second < s.lead => Err(Unsure::Close),
        _ => Ok(()),
    }
}

/// Ergebnis einer Quelle: Vorschläge absteigend, Details des besten, falls geholt
struct Ranked {
    list: Vec<Suggestion>,
    best: Option<Details>,
}

/// Sucht bei einer Quelle und zählt die Punkte. Die Details (Laufzeit, Staffeln) holt sie
/// nur für die vorderen Treffer; weiter hinten ändern 10 Punkte nichts mehr.
async fn ranked(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    source: &'static str,
    local: &Local,
) -> MetaResult<Ranked> {
    let search = |title: &str, year: Option<i64>| {
        let title = title.to_owned();
        async move {
            match source {
                "tvdb" => super::tvdb::search(state, keys, &title, year).await,
                _ => super::tmdb::search(state, keys, kind, &title, year).await,
            }
        }
    };
    let mut found = search(&local.title, local.year).await?;
    // Mit dem Jahr filtert die Quelle; liegt es um eins daneben, findet sie sonst nichts
    if found.is_empty() && local.year.is_some() {
        found = search(&local.title, None).await?;
    }
    for variant in variants(&local.title, false) {
        if !found.is_empty() {
            break;
        }
        found = search(&variant, None).await?;
    }
    let mut list: Vec<(Suggestion, Candidate)> = found
        .into_iter()
        .map(|c| {
            let s = Suggestion {
                source: source.to_owned(),
                id: c.id.clone(),
                title: c.title.clone(),
                year: c.year,
                image: c.image.clone(),
                score: score(local, &c, None, None),
                runtime_min: None,
                seasons: None,
            };
            (s, c)
        })
        .collect();
    list.sort_by_key(|(s, _)| -s.score);
    let top = list.first().map_or(0, |(s, _)| s.score);
    let mut details = Vec::new();
    for (s, c) in list.iter_mut().take(3) {
        if s.score + 10 < top || s.score == 0 {
            continue;
        }
        // Bewertungen und Logo holt erst der Treffer, der übernommen wird
        if let Ok(d) = super::plain(state, keys, kind, source, &c.id).await {
            s.runtime_min = d.runtime_min;
            s.seasons = d.seasons;
            s.score = score(local, c, d.runtime_min, d.seasons);
            details.push(d);
        }
    }
    list.sort_by_key(|(s, _)| -s.score);
    let list: Vec<Suggestion> = list.into_iter().map(|(s, _)| s).collect();
    let best = list
        .first()
        .and_then(|b| details.into_iter().find(|d| d.id == b.id));
    Ok(Ranked { list, best })
}

#[derive(sqlx::FromRow)]
struct Row {
    id: i64,
    folder: String,
    library_id: i64,
    kind: String,
    title: String,
    original_title: Option<String>,
    year: Option<i64>,
    runtime_min: Option<i64>,
    tmdb_id: Option<String>,
    imdb_id: Option<String>,
    tvdb_id: Option<String>,
    file_minutes: Option<f64>,
    seasons: i64,
}

/// Was ein Titel beim Lauf ergab
enum Outcome {
    /// `no_ratings`: OMDb hat die Bewertungen nicht geliefert (etwa Tageslimit)
    Matched {
        no_ratings: bool,
    },
    Review,
    /// Nicht zu fragen (keine Quelle an, keine Nummer und Suche aus)
    Left,
}

/// Gleicht einen Titel ab: Nummer, sonst Suche. Fehler einer Quelle, die alle weiteren
/// auch treffen (Schlüssel, Erreichbarkeit), brechen den Lauf ab.
async fn one(state: &AppState, keys: &Keys, s: &Settings, row: &Row) -> MetaResult<Outcome> {
    let kind = Kind::of(&row.kind);
    let keys = &s.keys(keys);
    let take = |d: Details, no_ratings: bool| async move {
        let episodes = if kind == Kind::Show {
            let seasons: Vec<i64> =
                sqlx::query_scalar("SELECT DISTINCT season FROM episodes WHERE title_id = ?")
                    .bind(row.id)
                    .fetch_all(&state.db)
                    .await
                    .unwrap_or_default();
            super::episodes(state, keys, d.source, &d.id, &seasons)
                .await
                .unwrap_or_default()
        } else {
            Vec::new()
        };
        apply::apply(state, row.id, &d, &episodes, &s.options())
            .await
            .map(|()| Outcome::Matched { no_ratings })
            .map_err(|_| MetaError::NotFound)
    };
    let has_id = row.tmdb_id.is_some() || row.imdb_id.is_some() || row.tvdb_id.is_some();
    if s.by_id && has_id {
        match super::by_ids_plain(
            state,
            keys,
            kind,
            row.tmdb_id.as_deref(),
            row.imdb_id.as_deref(),
            row.tvdb_id.as_deref(),
        )
        .await
        {
            Ok(mut d) => {
                let no_ratings = super::complete(state, keys, kind, &mut d).await.is_some();
                return take(d, no_ratings).await;
            }
            Err(MetaError::NotFound | MetaError::NoKey) => {}
            Err(e) => return Err(e),
        }
    }
    if !s.search {
        return Ok(Outcome::Left);
    }
    // Gespeicherte Titel tragen oft noch „(Jahr)“ aus einer alten NFO
    let (title, title_year) = split_year(&row.title);
    let local = Local {
        title,
        original_title: row.original_title.clone(),
        year: row.year.or(title_year),
        runtime_min: row
            .runtime_min
            .or(row.file_minutes.map(|m| m.round() as i64)),
        seasons: (row.seasons > 0).then_some(row.seasons),
    };
    let mut sources = Vec::new();
    if keys.tmdb().is_some() {
        sources.push("tmdb");
    }
    // TheTVDB nur für Serien, wie bei der Suche von Hand
    if keys.tvdb().is_some() && kind == Kind::Show {
        sources.push("tvdb");
    }
    if sources.is_empty() {
        return Ok(Outcome::Left);
    }
    // „Name - Titel“: Bringt der ganze Name nichts Sicheres, folgt der Teil nach dem Strich.
    // Er zählt nur mit Beleg, dass davor bloß ein Name steht ([`named`]).
    let mut wanted = vec![(local.clone(), None)];
    if let Some((name, rest)) = parts(&local.title) {
        let rest = Local {
            title: rest,
            ..local
        };
        wanted.push((rest, Some(name)));
    }
    let mut unsure: Option<(Unsure, Vec<Suggestion>)> = None;
    for (local, name) in &wanted {
        for &source in &sources {
            let result = match ranked(state, keys, kind, source, local).await {
                Ok(r) => r,
                Err(MetaError::NotFound) => Ranked {
                    list: Vec::new(),
                    best: None,
                },
                Err(e) => return Err(e),
            };
            let scores: Vec<i64> = result.list.iter().map(|s| s.score).collect();
            let proven = name.as_deref().is_none_or(|name| {
                let best = result.best.as_ref();
                best.is_some_and(|found| named(name, &row.folder, found))
            });
            let verdict = match decide(&scores, local.year, s) {
                Ok(()) if !proven => Err(Unsure::Part),
                other => other,
            };
            match verdict {
                Ok(()) => {
                    let mut d = match result.best {
                        Some(d) => d,
                        None => {
                            let b = &result.list[0];
                            super::plain(state, keys, kind, source, &b.id).await?
                        }
                    };
                    let no_ratings = super::complete(state, keys, kind, &mut d).await.is_some();
                    return take(d, no_ratings).await;
                }
                Err(reason) => {
                    // Für die Prüfliste zählt der bessere Vorschlag
                    let better = unsure.as_ref().is_none_or(|(_, list)| {
                        list.first().map_or(0, |b| b.score) < scores.first().copied().unwrap_or(0)
                    });
                    if better {
                        unsure = Some((reason, result.list));
                    }
                }
            }
        }
    }
    let (reason, list) = unsure.unwrap_or((Unsure::None, Vec::new()));
    let json = |s: Option<&Suggestion>| s.and_then(|s| serde_json::to_string(s).ok());
    sqlx::query(
        "INSERT INTO auto_review (title_id, reason, best, second, created_at)
         VALUES (?, ?, ?, ?, ?)
         ON CONFLICT (title_id) DO UPDATE SET reason = excluded.reason, best = excluded.best,
            second = excluded.second, created_at = excluded.created_at",
    )
    .bind(row.id)
    .bind(reason.code())
    .bind(json(list.first()))
    .bind(json(list.get(1)))
    .bind(now())
    .execute(&state.db)
    .await
    .map_err(|_| MetaError::Unreachable)?;
    Ok(Outcome::Review)
}

/// Gleicht alle Titel ab, die noch nie abgeglichen wurden, nicht ausgenommen sind und
/// noch nicht in der Prüfliste stehen, in Bibliotheken mit eingeschaltetem Abgleich.
/// `progress(done, total, skipped, no_ratings)`; das Letzte zählt abgeglichene Titel, denen
/// OMDb keine Bewertungen geliefert hat.
pub async fn run(
    state: &AppState,
    progress: impl Fn(i64, i64, i64, i64),
) -> Result<(), &'static str> {
    const DB: &str = "internal";
    let keys = Keys::load(&state.db).await.map_err(|_| DB)?;
    let libraries: Vec<i64> = sqlx::query_scalar("SELECT id FROM libraries WHERE kind != 'music'")
        .fetch_all(&state.db)
        .await
        .map_err(|_| DB)?;
    let mut settings = Vec::new();
    for id in libraries {
        let s = Settings::load(&state.db, id).await.map_err(|_| DB)?;
        if s.enabled {
            settings.push((id, s));
        }
    }
    if settings.is_empty() {
        return Ok(());
    }
    let ids = settings
        .iter()
        .map(|(id, _)| id.to_string())
        .collect::<Vec<_>>()
        .join(",");
    // Die Nummern der Bibliotheken stammen aus der Datenbank, nie aus der Anfrage
    let pending = format!(
        "SELECT t.id, t.folder, t.library_id, t.kind, t.title, t.original_title, t.year,
                t.runtime_min,
                t.tmdb_id, t.imdb_id, t.tvdb_id,
                (SELECT MAX(json_extract(f.probe, '$.duration_s')) / 60.0 FROM files f
                 WHERE f.title_id = t.id) AS file_minutes,
                (SELECT COUNT(DISTINCT season) FROM episodes e
                 WHERE e.title_id = t.id AND e.season > 0) AS seasons
         FROM titles t
         WHERE t.library_id IN ({ids}) AND t.missing_since IS NULL AND t.matched_at IS NULL
           AND t.auto_never = 0
           AND NOT EXISTS (SELECT 1 FROM auto_review r WHERE r.title_id = t.id)
         ORDER BY t.id"
    );
    let (mut done, mut total, mut skipped, mut no_ratings) = (0, 0, 0, 0);
    let mut seen = HashSet::new();
    progress(0, 0, 0, 0);
    // Was ein Einlesen während des Laufs neu bringt, kommt in einer weiteren Runde dran
    loop {
        let rows: Vec<Row> = sqlx::query_as(sqlx::AssertSqlSafe(pending.clone()))
            .fetch_all(&state.db)
            .await
            .map_err(|_| DB)?;
        let rows: Vec<Row> = rows.into_iter().filter(|r| seen.insert(r.id)).collect();
        if rows.is_empty() {
            return Ok(());
        }
        total += rows.len() as i64;
        for row in &rows {
            let Some((_, s)) = settings.iter().find(|(id, _)| *id == row.library_id) else {
                continue;
            };
            match one(state, &keys, s, row).await {
                Ok(Outcome::Matched { no_ratings: missed }) => no_ratings += i64::from(missed),
                Ok(Outcome::Review | Outcome::Left) => skipped += 1,
                Err(
                    e @ (MetaError::InvalidKey | MetaError::Unreachable | MetaError::RateLimited),
                ) => {
                    return Err(e.code());
                }
                Err(_) => skipped += 1,
            }
            done += 1;
            progress(done, total, skipped, no_ratings);
            tokio::time::sleep(PAUSE).await;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn candidate(title: &str, original: Option<&str>, year: Option<i64>) -> Candidate {
        Candidate {
            source: "tmdb",
            id: "1".into(),
            title: title.into(),
            original_title: original.map(Into::into),
            year,
            plot: None,
            image: None,
        }
    }

    fn local(title: &str, year: Option<i64>) -> Local {
        Local {
            title: title.into(),
            year,
            ..Default::default()
        }
    }

    #[test]
    fn points_follow_the_table() {
        // Beispiel aus den Einstellungen: Titel 40 + Jahr 25 + Originaltitel 15 + Laufzeit 10
        let mine = Local {
            runtime_min: Some(121),
            ..local("Akte X - Der Film", Some(1998))
        };
        let film = candidate("Akte X – Der Film", Some("The X Files"), Some(1998));
        assert_eq!(score(&mine, &film, Some(122), None), 90);
        // Ähnlicher Titel (gleicher Teil vor dem Untertitel), anderes Jahr
        let other = candidate(
            "Akte X – Jenseits der Wahrheit",
            Some("The X Files: I Want to Believe"),
            Some(2008),
        );
        assert_eq!(score(&mine, &other, Some(104), None), 20);
        // Artikel, Satzzeichen und Groß/Klein zählen nicht; Jahr um eins daneben
        let mine = local("Matrix", Some(1998));
        let film = candidate("The Matrix", Some("The Matrix"), Some(1999));
        assert_eq!(score(&mine, &film, None, None), 40 + 10 + 15);
        // Serie: gleiche Zahl der Staffeln
        let show = Local {
            seasons: Some(13),
            ..local("Doctor Who", Some(2005))
        };
        assert_eq!(
            score(
                &show,
                &candidate("Doctor Who", None, Some(2005)),
                None,
                Some(13)
            ),
            40 + 25 + 15 + 10
        );
        assert_eq!(
            score(
                &show,
                &candidate("Doctor Who", None, Some(2023)),
                None,
                Some(1)
            ),
            40 + 15
        );
        // Bekannter Originaltitel, der nicht passt, gibt keine Punkte
        let mine = Local {
            original_title: Some("Dune".into()),
            ..local("Dune", Some(2021))
        };
        let wrong = candidate("Dune", Some("Dune: Part One"), Some(2021));
        assert_eq!(score(&mine, &wrong, None, None), 40 + 25);
    }

    #[test]
    fn decisions() {
        let s = Settings::default();
        assert_eq!(decide(&[], Some(2000), &s), Err(Unsure::None));
        assert_eq!(decide(&[90, 20], Some(1998), &s), Ok(()));
        assert_eq!(decide(&[90], Some(1998), &s), Ok(()));
        assert_eq!(decide(&[72, 64], Some(2022), &s), Err(Unsure::BelowMin));
        assert_eq!(decide(&[61, 58], None, &s), Err(Unsure::NoYear));
        assert_eq!(decide(&[90, 80], Some(2005), &s), Err(Unsure::Close));
        // Vorsprung genau erreicht reicht
        assert_eq!(decide(&[95, 80], Some(2005), &s), Ok(()));
    }

    #[test]
    fn settings_map_to_fields() {
        let s = Settings::default();
        assert!(s.valid());
        let f = s.apply_fields();
        assert!(f.contains("studios") && f.contains("episode_images") && !f.contains("title"));
        assert!(!f.contains("more"));
        let bad = Settings {
            fields: vec!["password".into()],
            ..Settings::default()
        };
        assert!(!bad.valid());
        assert!(
            !Settings {
                min_score: 40,
                ..Settings::default()
            }
            .valid()
        );
    }

    #[test]
    fn years_in_brackets_leave_the_title() {
        assert_eq!(
            split_year("Happy Fish - Hai Alarm und große Fische (2006)"),
            ("Happy Fish - Hai Alarm und große Fische".into(), Some(2006))
        );
        assert_eq!(
            split_year("Kevin allein zuhaus (1990) (1990) "),
            ("Kevin allein zuhaus".into(), Some(1990))
        );
        // Ohne Klammern gehört die Zahl zum Titel
        assert_eq!(
            split_year("Blade Runner 2049"),
            ("Blade Runner 2049".into(), None)
        );
        assert_eq!(split_year("(2006)"), ("(2006)".into(), None));
        assert_eq!(
            split_year("2001 - Odyssee im Weltraum (1968)").1,
            Some(1968)
        );
    }

    #[test]
    fn other_spellings_for_the_search() {
        assert_eq!(variants("Kevin allein zuhaus", false), ["Kevin allein"]);
        assert_eq!(
            variants("Spider-Man: Homecoming", false),
            ["Spider Man Homecoming", "Spider Man"]
        );
        assert_eq!(
            variants("Jean Paul Belmondo - Der Profi", true),
            [
                "Jean Paul Belmondo Der Profi",
                "Der Profi",
                "Jean Paul Belmondo",
                "Jean Paul Belmondo Der",
                "Jean Paul"
            ]
        );
        assert!(variants("Matrix", true).is_empty());
        assert!(variants("Eins zwei drei vier fünf sechs sieben acht neun", false).len() <= 6);
    }

    #[test]
    fn titles_match_despite_spaces_and_typos() {
        assert_eq!(
            title_points("Kevin allein zuhaus", "Kevin – Allein zu Haus"),
            40
        );
        assert_eq!(title_points("Spiderman", "Spider-Man"), 40);
        // Ein Tippfehler ist ähnlich, ein anderer Teil oder ein kurzer Titel nicht
        assert_eq!(title_points("Die Kartografn", "Die Kartografin"), 20);
        assert_eq!(title_points("Rocky 2", "Rocky 3"), 0);
        assert_eq!(title_points("Saw", "Sag"), 0);
        assert_eq!(
            title_points("Kevin allein zuhaus", "Kevin – Allein in New York"),
            0
        );
    }

    #[test]
    fn a_name_before_the_title_needs_proof() {
        assert_eq!(
            parts("Jean Paul Belmondo - Der Profi"),
            Some(("Jean Paul Belmondo".into(), "Der Profi".into()))
        );
        assert_eq!(parts("Spider-Man"), None);
        let found = Details {
            people: vec![crate::meta::Person {
                kind: "actor".into(),
                name: "Jean-Paul Belmondo".into(),
                role: None,
                image: None,
                episodes: None,
                tmdb_id: None,
            }],
            ..Details::default()
        };
        // Die Person spielt mit
        assert!(named(
            "Jean Paul Belmondo",
            "Jean Paul Belmondo - Der Profi (1981)",
            &found
        ));
        // Der Sammelordner heißt so
        let nobody = Details {
            people: Vec::new(),
            ..found.clone()
        };
        assert!(named(
            "Louis de Funes",
            "Louis de Funes Sammlung/Louis de Funes - Balduin",
            &nobody
        ));
        // Ohne Beleg gehört der Teil vor dem Strich zum Titel
        assert!(!named("Kevin", "Kevin - Allein zu Haus (1990)", &found));
        assert!(!named(
            "Kevin",
            "Filme/Kevin - Allein zu Haus (1990)",
            &nobody
        ));
    }
}
