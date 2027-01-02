//! Metadaten aus dem Netz: TMDB, TheTVDB und OMDb für Filme und Serien, fanart.tv für
//! Bilder, MusicBrainz, TheAudioDB und LRCLIB für Musik. Filme und Serien kommen in
//! derselben Form ([`Candidate`], [`Details`]); was davon in die Datenbank kommt,
//! entscheidet `apply`. Die Musik hat ihre eigene Form in `album`.

pub mod album;
pub mod album_auto;
pub mod apply;
pub mod audiodb;
pub mod auto;
pub mod fanart;
pub mod images;
pub mod lrclib;
pub mod musicbrainz;
pub mod omdb;
pub mod ratings;
pub mod refresh;
pub mod tmdb;
pub mod tvdb;
pub mod years;

use crate::error::{ApiError, ApiResult};
use crate::state::AppState;
use axum::http::StatusCode;
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::BTreeMap;

const SETTING: &str = "metadata";
/// Sprachen der Texte aus dem Netz: Kürzel wie in der App, bei TMDB und bei TheTVDB. Die
/// erste gilt, wenn nichts eingestellt ist; eine neue Sprache ist eine Zeile mehr.
pub const LANGUAGES: [(&str, &str, &str); 2] = [("de", "de-DE", "deu"), ("en", "en-US", "eng")];
/// Der freie Testschlüssel von TheAudioDB; ein eigener in den Einstellungen hat Vorrang
const AUDIODB_FREE_KEY: &str = "123";
/// Kennung bei Quellen ohne Schlüssel: MusicBrainz und LRCLIB verlangen eine mit Kontakt
pub const USER_AGENT: &str = concat!(
    "CouchOwl/",
    env!("CARGO_PKG_VERSION"),
    " ( https://github.com/RetroPeter/CouchOwl )"
);
/// Der Schlüssel des Projekts für TheTVDB, beim Bauen des Abbilds mitgegeben. Ein eigener
/// Schlüssel in den Einstellungen hat Vorrang.
const BUILTIN_TVDB_KEY: Option<&str> = option_env!("COUCHOWL_TVDB_KEY");

/// Zugangsschlüssel des Verwalters. Sie verlassen den Server nie wieder.
#[derive(Serialize, Deserialize, Default, Clone, PartialEq, Debug)]
#[serde(default)]
pub struct Keys {
    pub tmdb_key: String,
    pub omdb_key: String,
    pub tvdb_key: String,
    /// Nummer eines TheTVDB-Abos; nur nötig, wenn der Schlüssel sie verlangt
    pub tvdb_pin: String,
    pub fanart_key: String,
    /// Freiwillig: ohne gilt der freie Testschlüssel
    pub audiodb_key: String,
    /// Ausgeschaltete Quellen ohne Pflichtschlüssel
    pub musicbrainz_off: bool,
    pub audiodb_off: bool,
    pub lrclib_off: bool,
    /// „de“ oder „en“: Sprache der Texte
    pub language: String,
    /// Quellen, die der automatische Abgleich einer Bibliothek nicht fragen soll
    #[serde(skip)]
    pub off: Off,
}

#[derive(Default, Clone, Copy, PartialEq, Debug)]
pub struct Off {
    pub tmdb: bool,
    pub tvdb: bool,
}

impl Keys {
    pub async fn load(db: &sqlx::SqlitePool) -> ApiResult<Self> {
        Ok(crate::routes::system::setting(db, SETTING)
            .await?
            .and_then(|v| serde_json::from_str(&v).ok())
            .unwrap_or_default())
    }

    pub async fn save(&self, db: &sqlx::SqlitePool) -> ApiResult<()> {
        let value = serde_json::to_string(self).map_err(|_| ApiError::INTERNAL)?;
        crate::routes::system::set_setting(db, SETTING, &value).await?;
        Ok(())
    }

    pub fn builtin_tvdb() -> Option<&'static str> {
        BUILTIN_TVDB_KEY.map(str::trim).filter(|k| !k.is_empty())
    }

    /// Der eigene Schlüssel, sonst der mitgelieferte
    pub fn tvdb(&self) -> Option<&str> {
        if self.off.tvdb {
            return None;
        }
        let own = self.tvdb_key.trim();
        if own.is_empty() {
            Self::builtin_tvdb()
        } else {
            Some(own)
        }
    }

    pub fn tmdb(&self) -> Option<&str> {
        Some(self.tmdb_key.trim()).filter(|k| !k.is_empty() && !self.off.tmdb)
    }

    pub fn omdb(&self) -> Option<&str> {
        Some(self.omdb_key.trim()).filter(|k| !k.is_empty())
    }

    pub fn fanart(&self) -> Option<&str> {
        Some(self.fanart_key.trim()).filter(|k| !k.is_empty())
    }

    pub fn audiodb(&self) -> Option<&str> {
        if self.audiodb_off {
            return None;
        }
        let own = self.audiodb_key.trim();
        Some(if own.is_empty() {
            AUDIODB_FREE_KEY
        } else {
            own
        })
    }

    pub fn musicbrainz(&self) -> bool {
        !self.musicbrainz_off
    }

    pub fn lrclib(&self) -> bool {
        !self.lrclib_off
    }

    fn language(&self) -> (&'static str, &'static str, &'static str) {
        LANGUAGES
            .iter()
            .find(|l| l.0 == self.language)
            .copied()
            .unwrap_or(LANGUAGES[0])
    }

    /// Kürzel der eingestellten Sprache, z. B. „de“
    pub fn code(&self) -> &'static str {
        self.language().0
    }

    pub fn tmdb_language(&self) -> &'static str {
        self.language().1
    }

    pub fn tvdb_language(&self) -> &'static str {
        self.language().2
    }
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Kind {
    Movie,
    Show,
}

impl Kind {
    pub fn of(kind: &str) -> Self {
        if kind == "show" {
            Self::Show
        } else {
            Self::Movie
        }
    }
}

/// Welche Art Bild eines Titels
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Art {
    Poster,
    Backdrop,
    /// Schriftzug mit durchsichtigem Hintergrund
    Logo,
}

/// Ein Bild zur Auswahl (Cover, Hintergrundbild oder Logo)
#[derive(Debug, Clone, Serialize)]
pub struct Picture {
    pub source: &'static str,
    /// Volle Größe; diese Adresse wird beim Übernehmen geladen
    pub url: String,
    /// Kleine Fassung für die Übersicht
    pub preview: String,
    /// „de“, „en“ …; `None`: ohne Schrift
    pub language: Option<String>,
    pub width: i64,
    pub height: i64,
}

/// Warum eine Quelle nichts geliefert hat; die App übersetzt den Code.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum MetaError {
    NoKey,
    InvalidKey,
    NotFound,
    /// Mit der Quelle, die abweist: Die App nennt sie
    RateLimited(&'static str),
    Unreachable,
}

impl MetaError {
    pub const fn code(self) -> &'static str {
        match self {
            Self::NoKey => "no_key",
            Self::InvalidKey => "invalid_key",
            Self::NotFound => "not_found",
            Self::RateLimited(_) => "rate_limited",
            Self::Unreachable => "source_unreachable",
        }
    }

    /// Code für eine Aufgabe, die daran abbricht: beim Limit mit der Quelle
    pub fn task_code(self) -> &'static str {
        match self {
            Self::RateLimited("tmdb") => "rate_limited:tmdb",
            Self::RateLimited("tvdb") => "rate_limited:tvdb",
            Self::RateLimited("omdb") => "rate_limited:omdb",
            Self::RateLimited("fanart") => "rate_limited:fanart",
            Self::RateLimited("musicbrainz") => "rate_limited:musicbrainz",
            Self::RateLimited("audiodb") => "rate_limited:audiodb",
            e => e.code(),
        }
    }
}

impl From<MetaError> for ApiError {
    fn from(e: MetaError) -> Self {
        let status = match e {
            MetaError::NotFound => StatusCode::NOT_FOUND,
            MetaError::NoKey | MetaError::InvalidKey => StatusCode::BAD_REQUEST,
            MetaError::RateLimited(_) | MetaError::Unreachable => StatusCode::BAD_GATEWAY,
        };
        Self::new(status, e.code())
    }
}

pub type MetaResult<T> = Result<T, MetaError>;

/// Ein Treffer der Suche.
#[derive(Serialize, Debug, Clone, PartialEq)]
pub struct Candidate {
    pub source: &'static str,
    pub id: String,
    pub title: String,
    pub original_title: Option<String>,
    pub year: Option<i64>,
    pub plot: Option<String>,
    /// Adresse eines kleinen Plakats bei der Quelle
    pub image: Option<String>,
}

#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
pub struct Person {
    /// `actor`, `director`, `writer` oder `creator`
    pub kind: String,
    pub name: String,
    pub role: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none", default)]
    pub image: Option<String>,
    /// Bei Serien: in so vielen Folgen dabei (nur TMDB nennt das)
    #[serde(skip_serializing_if = "Option::is_none", default)]
    pub episodes: Option<i64>,
    /// Nummer der Person bei TMDB; damit holt der Server Lebensdaten und Biografie
    #[serde(skip_serializing_if = "Option::is_none", default)]
    pub tmdb_id: Option<String>,
}

/// Was TMDB über eine Person weiß
#[derive(Debug, Clone, Serialize, sqlx::FromRow)]
pub struct PersonInfo {
    pub birthday: Option<String>,
    pub deathday: Option<String>,
    pub place: Option<String>,
    pub bio: Option<String>,
}

/// Alles, was eine Quelle über einen Titel weiß. Bilder sind Adressen bei der Quelle.
#[derive(Serialize, Debug, Clone, Default, PartialEq)]
pub struct Details {
    pub source: &'static str,
    pub id: String,
    pub title: Option<String>,
    pub original_title: Option<String>,
    pub year: Option<i64>,
    pub plot: Option<String>,
    pub tagline: Option<String>,
    pub age: Option<i64>,
    pub runtime_min: Option<i64>,
    pub premiered: Option<String>,
    pub genres: Vec<String>,
    pub studios: Vec<String>,
    /// je Quelle: `tmdb`, `imdb`, `rt`, `metacritic`, `tvdb`
    pub ratings: BTreeMap<String, f64>,
    pub people: Vec<Person>,
    pub poster: Option<String>,
    /// Plakat ohne Schriftzug
    pub textless: Option<String>,
    pub backdrop: Option<String>,
    pub logo: Option<String>,
    pub trailer: Option<String>,
    pub tmdb_id: Option<String>,
    pub imdb_id: Option<String>,
    pub tvdb_id: Option<String>,
    /// Bei Serien: Staffel und Adresse ihres Covers
    #[serde(skip)]
    pub season_posters: Vec<(i64, String)>,
    /// Bei Serien: Zahl der Staffeln ohne Specials (für den automatischen Abgleich)
    #[serde(skip)]
    pub seasons: Option<i64>,
    /// Bei Serien: beendet (`true`) oder läuft noch (`false`); `None`, wenn die Quelle es
    /// nicht sagt. Für den Ordnernamen beim Umbenennen.
    #[serde(skip)]
    pub ended: Option<bool>,
    /// Bei Serien: Jahr der letzten Ausstrahlung
    #[serde(skip)]
    pub end_year: Option<i64>,
}

#[derive(Serialize, Debug, Clone, PartialEq)]
pub struct EpisodeMeta {
    pub season: i64,
    pub episode: i64,
    pub name: Option<String>,
    pub plot: Option<String>,
    pub aired: Option<String>,
    pub still: Option<String>,
}

#[derive(Serialize, Debug, PartialEq)]
pub struct SourceError {
    pub source: &'static str,
    pub code: &'static str,
}

/// Schickt die Anfrage an die Quelle `source` ab und liest JSON. Der Status sagt, woran es lag.
pub(crate) async fn json(
    source: &'static str,
    request: reqwest::RequestBuilder,
) -> MetaResult<Value> {
    let response = request.send().await.map_err(|_| MetaError::Unreachable)?;
    response_json(source, response).await
}

/// Die Antwort einer Quelle als JSON, ihr Status als Fehler
pub(crate) async fn response_json(
    source: &'static str,
    response: reqwest::Response,
) -> MetaResult<Value> {
    match response.status().as_u16() {
        200..=299 => response.json().await.map_err(|_| MetaError::Unreachable),
        401 | 403 => Err(MetaError::InvalidKey),
        404 => Err(MetaError::NotFound),
        429 => Err(MetaError::RateLimited(source)),
        _ => Err(MetaError::Unreachable),
    }
}

/// Nicht leerer Text eines JSON-Felds
pub(crate) fn text(value: &Value, key: &str) -> Option<String> {
    value
        .get(key)?
        .as_str()
        .map(str::trim)
        .filter(|t| !t.is_empty() && *t != "N/A")
        .map(str::to_owned)
}

/// Zahl oder Zahl als Text
pub(crate) fn id(value: &Value, key: &str) -> Option<String> {
    match value.get(key)? {
        Value::Number(n) => Some(n.to_string()),
        Value::String(s) if !s.trim().is_empty() => Some(s.trim().to_owned()),
        _ => None,
    }
}

/// Die Jahreszahl am Anfang von „2013-10-17“ oder „2013–2018“
pub(crate) fn year(text: Option<&str>) -> Option<i64> {
    text?
        .get(..4)?
        .parse()
        .ok()
        .filter(|y| (1870..=2200).contains(y))
}

/// Deutsche Altersfreigabe aus „12“, „FSK 16“ …; alles andere ist keine.
pub(crate) fn age(text: &str) -> Option<i64> {
    let digits: String = text.chars().filter(char::is_ascii_digit).collect();
    digits
        .parse()
        .ok()
        .filter(|a| [0, 6, 12, 16, 18].contains(a))
}

pub(crate) fn list(value: &Value, key: &str) -> Vec<Value> {
    value
        .get(key)
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default()
}

/// Nummern der Quellen sind Ziffern, bei IMDb mit „tt“ davor. Alles andere käme sonst als
/// Teil des Pfads bei der Quelle an.
pub(crate) fn valid_id(source: &str, id: &str) -> bool {
    let digits = match source {
        "omdb" | "imdb" => id.strip_prefix("tt").unwrap_or(""),
        _ => id,
    };
    !digits.is_empty() && digits.len() <= 12 && digits.bytes().all(|b| b.is_ascii_digit())
}

/// Eine Suche, die genau einen Titel meint: `tmdb:603`, `tvdb:77398` oder `tt0133093`.
fn direct(query: &str) -> Option<(&'static str, String)> {
    let query = query.trim();
    let lower = query.to_ascii_lowercase();
    let number = |rest: &str| {
        let rest = rest.trim();
        (!rest.is_empty() && rest.bytes().all(|b| b.is_ascii_digit())).then(|| rest.to_owned())
    };
    if let Some(rest) = lower.strip_prefix("tmdb:") {
        return Some(("tmdb", number(rest)?));
    }
    if let Some(rest) = lower.strip_prefix("tvdb:") {
        return Some(("tvdb", number(rest)?));
    }
    if let Some(rest) = lower.strip_prefix("tt")
        && number(rest).is_some()
    {
        return Some(("imdb", lower));
    }
    None
}

fn candidate(details: Details) -> Candidate {
    Candidate {
        source: details.source,
        id: details.id,
        title: details.title.unwrap_or_default(),
        original_title: details.original_title,
        year: details.year,
        plot: details.plot,
        image: details.poster,
    }
}

/// Sucht bei allen Quellen mit Schlüssel. Fällt eine aus, liefern die anderen trotzdem.
/// `with_omdb` aus spart deren Tageskontingent bei weiteren Versuchen.
async fn search(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    query: &str,
    year: Option<i64>,
    with_omdb: bool,
) -> (Vec<Candidate>, Vec<SourceError>) {
    let mut found = Vec::new();
    let mut errors = Vec::new();
    let mut take = |source: &'static str, result: MetaResult<Vec<Candidate>>| match result {
        Ok(list) => found.extend(list),
        Err(MetaError::NoKey | MetaError::NotFound) => {}
        Err(e) => errors.push(SourceError {
            source,
            code: e.code(),
        }),
    };
    if let Some((source, wanted)) = direct(query) {
        let one = match source {
            "tmdb" => tmdb::details(state, keys, kind, &wanted).await,
            "tvdb" => tvdb::details(state, keys, kind, &wanted).await,
            // Eine IMDb-Nummer kennt TMDB (deutsche Texte), sonst OMDb
            _ => match tmdb::find(state, keys, kind, "imdb_id", &wanted).await {
                Ok(found) => Ok(found),
                Err(_) => omdb::details(state, keys, &wanted).await,
            },
        };
        take(source, one.map(|d| vec![candidate(d)]));
        return (found, errors);
    }
    let (from_tmdb, from_tvdb, from_omdb) = tokio::join!(
        tmdb::search(state, keys, kind, query, year),
        async {
            // TheTVDB nur für Serien: Für Filme ist es dünn und kostet eine Anfrage mehr
            match kind {
                Kind::Show => tvdb::search(state, keys, query, year).await,
                Kind::Movie => Err(MetaError::NoKey),
            }
        },
        async {
            if with_omdb {
                omdb::search(state, keys, kind, query, year).await
            } else {
                Err(MetaError::NoKey)
            }
        },
    );
    take("tmdb", from_tmdb);
    take("tvdb", from_tvdb);
    take("omdb", from_omdb);
    (found, errors)
}

/// Wie [`search`] mit OMDb. Kommt nichts, folgen weitere Versuche bei TMDB und TheTVDB: ohne
/// Jahr (der Ordner trägt oft das falsche), dann mit anderen Schreibweisen.
pub async fn search_wide(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    query: &str,
    year: Option<i64>,
) -> (Vec<Candidate>, Vec<SourceError>) {
    let (mut found, errors) = search(state, keys, kind, query, year, true).await;
    // Antwortet TMDB oder TheTVDB nicht, helfen weitere Versuche dort nicht. Ein Fehler von
    // OMDb (etwa das Tageslimit) hält sie nicht auf.
    if errors.iter().any(|e| e.source != "omdb") || direct(query).is_some() {
        return (found, errors);
    }
    let again = year.map(|_| query.to_owned());
    for retry in again.into_iter().chain(auto::variants(query, true)) {
        if !found.is_empty() {
            break;
        }
        found = search(state, keys, kind, &retry, None, false).await.0;
    }
    (found, errors)
}

/// Holt einen Titel bei seiner Quelle, ohne die Bewertungen von OMDb und ohne Logo von
/// fanart.tv ([`complete`] ergänzt beides).
pub(crate) async fn plain(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    source: &str,
    id: &str,
) -> MetaResult<Details> {
    if !valid_id(source, id) {
        return Err(MetaError::NotFound);
    }
    match source {
        "tmdb" => tmdb::details(state, keys, kind, id).await,
        "tvdb" => tvdb::details(state, keys, kind, id).await,
        "omdb" => omdb::details(state, keys, id).await,
        _ => Err(MetaError::NotFound),
    }
}

/// Ergänzt die Bewertungen von OMDb, wenn eine IMDb-Nummer und ein Schlüssel da sind, und
/// ein fehlendes Logo. Liefert den Fehler, an dem die Bewertungen gescheitert sind (etwa
/// das verbrauchte Tageslimit); ohne Schlüssel oder Eintrag dort fehlt nichts.
pub(crate) async fn complete(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    found: &mut Details,
) -> Option<MetaError> {
    // Von OMDb selbst geholt, ist alles schon da
    if found.source == "omdb" {
        return None;
    }
    let failed = match found.imdb_id.clone() {
        Some(imdb) => match omdb::details(state, keys, &imdb).await {
            Ok(extra) => {
                found.ratings.extend(extra.ratings);
                None
            }
            Err(MetaError::NoKey | MetaError::NotFound) => None,
            Err(e) => Some(e),
        },
        None => None,
    };
    fill_logo(state, keys, kind, found).await;
    failed
}

/// Holt einen Titel bei seiner Quelle, mit Bewertungen und Logo.
pub async fn details(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    source: &str,
    id: &str,
) -> MetaResult<Details> {
    let mut found = plain(state, keys, kind, source, id).await?;
    complete(state, keys, kind, &mut found).await;
    Ok(found)
}

/// Hat die Quelle kein Logo, füllt fanart.tv die Lücke (Filme über die TMDB-Nummer,
/// Serien über die von TheTVDB).
pub(crate) async fn fill_logo(state: &AppState, keys: &Keys, kind: Kind, found: &mut Details) {
    if found.logo.is_some() || keys.fanart().is_none() {
        return;
    }
    let id = match kind {
        Kind::Movie => found.tmdb_id.clone(),
        Kind::Show => found.tvdb_id.clone(),
    };
    if let Some(id) = id {
        found.logo = fanart::best_logo(state, keys, kind, &id).await;
    }
}

/// Namen und Beschreibungen der Folgen. OMDb kennt keine.
pub async fn episodes(
    state: &AppState,
    keys: &Keys,
    source: &str,
    id: &str,
    seasons: &[i64],
) -> MetaResult<Vec<EpisodeMeta>> {
    if !valid_id(source, id) {
        return Err(MetaError::NotFound);
    }
    match source {
        "tmdb" => tmdb::episodes(state, keys, id, seasons).await,
        "tvdb" => tvdb::episodes(state, keys, id).await,
        _ => Ok(Vec::new()),
    }
}

/// Der Titel mit bekannter Nummer bei der ersten Quelle, die ihn kennt.
pub(crate) async fn by_ids_plain(
    state: &AppState,
    keys: &Keys,
    kind: Kind,
    tmdb_id: Option<&str>,
    imdb_id: Option<&str>,
    tvdb_id: Option<&str>,
) -> MetaResult<Details> {
    // Nummern aus NFO und Ordnernamen: nur was wie eine Nummer aussieht
    let tmdb_id = tmdb_id.filter(|id| valid_id("tmdb", id));
    let imdb_id = imdb_id.filter(|id| valid_id("imdb", id));
    let tvdb_id = tvdb_id.filter(|id| valid_id("tvdb", id));
    if let (Some(id), Some(_)) = (tmdb_id, keys.tmdb()) {
        tmdb::details(state, keys, kind, id).await
    } else if let (Some(id), Some(_)) = (imdb_id, keys.tmdb()) {
        tmdb::find(state, keys, kind, "imdb_id", id).await
    } else if let (Some(id), Some(_), Kind::Show) = (tvdb_id, keys.tmdb(), kind) {
        tmdb::find(state, keys, kind, "tvdb_id", id).await
    } else if let (Some(id), Some(_)) = (tvdb_id, keys.tvdb()) {
        tvdb::details(state, keys, kind, id).await
    } else if let (Some(id), Some(_)) = (imdb_id, keys.omdb()) {
        omdb::details(state, keys, id).await
    } else {
        Err(MetaError::NoKey)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn direct_queries_and_small_helpers() {
        assert_eq!(direct("tmdb:603"), Some(("tmdb", "603".into())));
        assert_eq!(direct(" TVDB: 77398 "), Some(("tvdb", "77398".into())));
        assert_eq!(direct("tt0133093"), Some(("imdb", "tt0133093".into())));
        // Ein Titel, der mit „tt“ beginnt, ist keine Nummer
        assert_eq!(direct("Tte"), None);
        assert_eq!(direct("tmdb:abc"), None);
        assert_eq!(direct("Matrix"), None);
        assert_eq!(year(Some("2013-10-17")), Some(2013));
        assert_eq!(year(Some("2013–2018")), Some(2013));
        assert_eq!(year(Some("N/A")), None);
        assert_eq!(age("FSK 12"), Some(12));
        assert_eq!(age("PG-13"), None);
        assert_eq!(age("R"), None);
        assert!(valid_id("tmdb", "603") && valid_id("omdb", "tt0133093"));
        for (source, id) in [
            ("tmdb", "603/../../account"),
            ("tmdb", "tt603"),
            ("omdb", "0133093"),
            ("tvdb", ""),
            ("tmdb", "6 03"),
        ] {
            assert!(!valid_id(source, id), "{source} {id}");
        }
    }
}
