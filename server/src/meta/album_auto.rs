//! Automatischer Abgleich für Musik, gebaut wie der für Filme und Serien (`auto.rs`): Ein
//! Album mit MusicBrainz-Nummer aus den Tags wird ohne Suche abgeglichen; sonst bekommt
//! jeder Treffer Punkte (`album::score`). Übernommen wird nur ein sicherer Treffer, und nur
//! in leere Felder. Alles andere landet in `album_review`, dort entscheidet der Verwalter.

use super::album::{self, AlbumHit, LOCAL, Local};
use super::{Keys, MetaError, MetaResult, audiodb, musicbrainz};
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use std::time::Duration;

/// Was der automatische Abgleich bei Alben übernehmen darf. Name, Künstler und Stücke
/// stehen in den Dateien; die übernimmt nur der Abgleich von Hand.
pub const FIELDS: [&str; 5] = ["cover", "year", "genre", "label", "artist_info"];
/// Pause zwischen zwei Alben, zusätzlich zur Sekunde von MusicBrainz
const PAUSE: Duration = Duration::from_millis(200);
/// So oft darf die Quelle am Stück abweisen, bevor der Lauf aufhört
const BUSY_LIMIT: u32 = 5;
/// Pause nach einer Absage, bevor das nächste Album drankommt
const BUSY_PAUSE: Duration = Duration::from_secs(10);

/// Einstellungen einer Musik-Bibliothek; sie stehen wie die der Filme in
/// `libraries.auto_match`
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(default)]
pub struct MusicSettings {
    /// Nach jedem Einlesen abgleichen
    pub enabled: bool,
    /// Alben mit MusicBrainz-Nummer aus den Tags ohne Suche
    pub by_id: bool,
    /// Alben ohne Nummer suchen
    pub search: bool,
    pub musicbrainz: bool,
    pub audiodb: bool,
    /// Hintergründe und Logos der Künstler
    pub fanart: bool,
    /// Darunter wird nichts übernommen
    pub min_score: i64,
    /// Punkte Vorsprung vor dem zweiten Treffer
    pub lead: i64,
    pub fields: Vec<String>,
}

impl Default for MusicSettings {
    fn default() -> Self {
        Self {
            enabled: true,
            by_id: true,
            search: true,
            musicbrainz: true,
            audiodb: true,
            fanart: true,
            min_score: 80,
            lead: 15,
            fields: FIELDS.iter().map(|f| (*f).to_owned()).collect(),
        }
    }
}

impl MusicSettings {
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
            && self.fields.iter().all(|f| FIELDS.contains(&f.as_str()))
    }

    pub fn fields(&self) -> HashSet<&str> {
        self.fields.iter().map(String::as_str).collect()
    }

    /// Die Schlüssel ohne die Quellen, die diese Bibliothek nicht fragt. Was unter
    /// „Metadaten-Quellen“ aus ist, bleibt aus.
    pub fn keys(&self, keys: &Keys) -> Keys {
        let mut keys = keys.clone();
        keys.musicbrainz_off |= !self.musicbrainz;
        keys.audiodb_off |= !self.audiodb;
        if !self.fanart {
            keys.fanart_key.clear();
        }
        keys
    }

    /// `Ok`: sicher genug; sonst der Grund für die Prüfliste
    fn verdict(&self, scores: &[i64]) -> Result<(), &'static str> {
        let Some(&best) = scores.first() else {
            return Err("none");
        };
        if best < self.min_score {
            return Err("below_min");
        }
        match scores.get(1) {
            Some(second) if best - second < self.lead => Err("close"),
            _ => Ok(()),
        }
    }
}

/// Ein Vorschlag mit Punkten, so wie er in der Prüfliste steht
#[derive(Serialize, Deserialize, Debug, Clone, PartialEq)]
pub struct AlbumSuggestion {
    pub source: String,
    pub id: String,
    pub title: String,
    pub artist: String,
    pub year: Option<i64>,
    pub tracks: Option<i64>,
    pub image: Option<String>,
    pub score: i64,
}

impl From<&AlbumHit> for AlbumSuggestion {
    fn from(h: &AlbumHit) -> Self {
        Self {
            source: h.source.to_owned(),
            id: h.id.clone(),
            title: h.title.clone(),
            artist: h.artist.clone(),
            year: h.year,
            tracks: h.tracks,
            image: h.image.clone(),
            score: h.score,
        }
    }
}

enum Outcome {
    Matched,
    Review,
    /// Nichts versucht (Suche aus, keine Quelle)
    Left,
}

async fn one(
    state: &AppState,
    keys: &Keys,
    s: &MusicSettings,
    local: &Local,
) -> MetaResult<Outcome> {
    let fields = s.fields();
    let take = async |source: &str, id: &str| {
        let d = album::details(state, keys, source, id).await?;
        album::apply(state, keys, local, &d, &fields, true).await
    };
    if s.by_id
        && let Some(mbid) = &local.mbid
    {
        match take(musicbrainz::SOURCE, mbid).await {
            Ok(()) => return Ok(Outcome::Matched),
            Err(MetaError::NotFound | MetaError::NoKey) => {}
            Err(e) => return Err(e),
        }
    }
    if !s.search {
        return Ok(Outcome::Left);
    }
    let artist = Some(local.artist.as_str()).filter(|a| *a != "?");
    let mut asked = false;
    let mut unsure: Option<(&str, Vec<AlbumHit>)> = None;
    for source in [musicbrainz::SOURCE, audiodb::SOURCE] {
        let found = if source == musicbrainz::SOURCE {
            musicbrainz::search(state, keys, &local.name, artist).await
        } else {
            audiodb::search(state, keys, &local.name, artist).await
        };
        let mut hits = match found {
            Ok(h) => h,
            Err(MetaError::NoKey) => continue,
            Err(MetaError::NotFound) => Vec::new(),
            // TheAudioDB ist nur die zweite Quelle: fällt sie aus, fehlt sie bei diesem Album
            Err(_) if source == audiodb::SOURCE => continue,
            Err(e) => return Err(e),
        };
        asked = true;
        for hit in &mut hits {
            hit.score = album::score(local, hit);
        }
        hits.sort_by_key(|h| -h.score);
        let scores: Vec<i64> = hits.iter().map(|h| h.score).collect();
        match s.verdict(&scores) {
            Ok(()) => {
                take(source, &hits[0].id).await?;
                return Ok(Outcome::Matched);
            }
            Err(reason) => {
                // Für die Prüfliste zählt der bessere Vorschlag
                let best = |list: &[AlbumHit]| list.first().map_or(-1, |h| h.score);
                if unsure
                    .as_ref()
                    .is_none_or(|(_, list)| best(list) < best(&hits))
                {
                    unsure = Some((reason, hits));
                }
            }
        }
    }
    if !asked {
        return Ok(Outcome::Left);
    }
    let (reason, list) = unsure.unwrap_or(("none", Vec::new()));
    let json = |h: Option<&AlbumHit>| {
        h.and_then(|h| serde_json::to_string(&AlbumSuggestion::from(h)).ok())
    };
    sqlx::query(
        "INSERT INTO album_review (album_id, reason, best, second, created_at)
         VALUES (?, ?, ?, ?, ?)
         ON CONFLICT (album_id) DO UPDATE SET reason = excluded.reason, best = excluded.best,
            second = excluded.second, created_at = excluded.created_at",
    )
    .bind(local.id)
    .bind(reason)
    .bind(json(list.first()))
    .bind(json(list.get(1)))
    .bind(now())
    .execute(&state.db)
    .await
    .map_err(|_| MetaError::Unreachable)?;
    Ok(Outcome::Review)
}

/// Gleicht die Alben ab, die noch nie abgeglichen, nicht ausgenommen und nicht schon
/// versucht wurden, in Musik-Bibliotheken mit eingeschaltetem Abgleich. Unsichere kommen
/// in die Prüfliste. `progress(done, total, skipped)`.
pub async fn run(state: &AppState, progress: impl Fn(i64, i64, i64)) -> Result<(), &'static str> {
    const DB: &str = "internal";
    let keys = Keys::load(&state.db).await.map_err(|_| DB)?;
    let libraries: Vec<i64> = sqlx::query_scalar("SELECT id FROM libraries WHERE kind = 'music'")
        .fetch_all(&state.db)
        .await
        .map_err(|_| DB)?;
    let mut settings = Vec::new();
    for id in libraries {
        let s = MusicSettings::load(&state.db, id).await.map_err(|_| DB)?;
        if s.enabled {
            let keys = s.keys(&keys);
            settings.push((id, s, keys));
        }
    }
    if settings.is_empty() {
        return Ok(());
    }
    let ids = settings
        .iter()
        .map(|(id, ..)| id.to_string())
        .collect::<Vec<_>>()
        .join(",");
    // Die Nummern der Bibliotheken stammen aus der Datenbank, nie aus der Anfrage
    let pending: Vec<Local> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "{LOCAL} WHERE a.library_id IN ({ids}) AND a.matched_at IS NULL AND a.auto_tried IS NULL
           AND a.auto_never = 0
           AND NOT EXISTS (SELECT 1 FROM album_review r WHERE r.album_id = a.id)
         ORDER BY a.mbid IS NULL, a.id"
    )))
    .fetch_all(&state.db)
    .await
    .map_err(|_| DB)?;
    let total = pending.len() as i64;
    let (mut done, mut skipped) = (0, 0);
    // Absagen von MusicBrainz am Stück; erst nach mehreren hört der Lauf auf
    let mut busy = 0;
    progress(0, total, 0);
    for local in &pending {
        let Some((_, s, keys)) = settings.iter().find(|(id, ..)| *id == local.library_id) else {
            continue;
        };
        let result = one(state, keys, s, local).await;
        busy = if matches!(result, Err(MetaError::RateLimited(_))) {
            busy + 1
        } else {
            0
        };
        match result {
            Ok(Outcome::Matched) => {}
            // Ausgelastet: Album diesmal auslassen (nicht als versucht merken), länger warten
            Err(MetaError::RateLimited(_)) if busy < BUSY_LIMIT => {
                skipped += 1;
                tokio::time::sleep(BUSY_PAUSE).await;
            }
            Ok(Outcome::Review | Outcome::Left) | Err(MetaError::NotFound) => {
                skipped += 1;
                sqlx::query("UPDATE albums SET auto_tried = ? WHERE id = ?")
                    .bind(now())
                    .bind(local.id)
                    .execute(&state.db)
                    .await
                    .map_err(|_| DB)?;
            }
            Err(
                e @ (MetaError::InvalidKey | MetaError::Unreachable | MetaError::RateLimited(_)),
            ) => {
                return Err(e.task_code());
            }
            Err(_) => skipped += 1,
        }
        done += 1;
        progress(done, total, skipped);
        tokio::time::sleep(PAUSE).await;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn verdict_needs_points_and_lead() {
        let s = MusicSettings::default();
        assert_eq!(s.verdict(&[]), Err("none"));
        assert_eq!(s.verdict(&[79]), Err("below_min"));
        assert_eq!(s.verdict(&[90, 80]), Err("close"));
        assert_eq!(s.verdict(&[90, 75]), Ok(()));
        assert_eq!(s.verdict(&[100]), Ok(()));
    }

    #[test]
    fn settings_check_fields_and_ranges() {
        assert!(MusicSettings::default().valid());
        let bad = |f: fn(&mut MusicSettings)| {
            let mut s = MusicSettings::default();
            f(&mut s);
            !s.valid()
        };
        assert!(bad(|s| s.fields.push("plot".into())));
        assert!(bad(|s| s.min_score = 49));
        assert!(bad(|s| s.lead = 51));
    }

    #[test]
    fn switched_off_sources_stay_off() {
        let keys = Keys {
            fanart_key: "k".into(),
            ..Keys::default()
        };
        let s = MusicSettings {
            audiodb: false,
            fanart: false,
            ..MusicSettings::default()
        };
        let k = s.keys(&keys);
        assert!(k.musicbrainz() && k.audiodb().is_none() && k.fanart_key.is_empty());
        let mut off = keys.clone();
        off.musicbrainz_off = true;
        assert!(!MusicSettings::default().keys(&off).musicbrainz());
    }
}
