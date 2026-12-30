//! Empfehlungen für die Startseite, nur aus der eigenen Sammlung und nur aus dem, was das
//! Konto sehen darf. Kein Dienst im Netz erfährt etwas davon.

use crate::auth::CurrentUser;
use crate::error::ApiResult;
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::extract::State;
use serde::Serialize;
use std::collections::{HashMap, HashSet};

/// Höchstzahl je Reihe
const ROW: usize = 20;
/// Angefangen und so lange nicht weitergeschaut: „Lange nicht geschaut“
const STALE_AFTER: i64 = 21 * 86_400;
/// So viele Hauptrollen zählen für Ähnlichkeit und „Mehr mit …“
const LEADS: i64 = 5;

#[derive(Serialize, Default)]
pub struct Recommendations {
    /// „Weil du … geschaut hast“: der zuletzt geschaute Titel und ähnliche
    because: Option<Because>,
    /// „Mehr mit …“: die Person, die in den geschauten Titeln am häufigsten spielt
    with_person: Option<WithPerson>,
    /// Angefangen und seit Wochen liegen geblieben
    stale: Vec<i64>,
    /// „Als Nächstes“: je Serie mit gesehenen Folgen die erste ungesehene danach, die noch
    /// nicht angefangen ist (Angefangenes steht in „Weiterschauen“)
    up_next: Vec<super::playback::Resume>,
}

#[derive(Serialize)]
pub struct Because {
    title_id: i64,
    titles: Vec<i64>,
}

#[derive(Serialize)]
pub struct WithPerson {
    name: String,
    titles: Vec<i64>,
}

pub async fn get(
    State(state): State<AppState>,
    user: CurrentUser,
) -> ApiResult<Json<Recommendations>> {
    let db = &state.db;
    let visible = user.sees_title("t");
    // Sichtbare Titel mit Genres
    let titles: Vec<(i64, sqlx::types::Json<Vec<String>>)> = sqlx::query_as(sqlx::AssertSqlSafe(
        format!("SELECT t.id, t.genres FROM titles t WHERE t.missing_since IS NULL AND {visible}"),
    ))
    .fetch_all(db)
    .await?;
    let genres: HashMap<i64, HashSet<String>> = titles
        .into_iter()
        .map(|(id, g)| (id, g.0.into_iter().collect()))
        .collect();
    // Hauptrollen und Regie je Titel
    let mut people: HashMap<i64, HashSet<String>> = HashMap::new();
    let rows: Vec<(i64, String)> = sqlx::query_as(
        "SELECT title_id, name FROM people WHERE kind = 'director' OR (kind = 'actor' AND ord < ?)",
    )
    .bind(LEADS)
    .fetch_all(db)
    .await?;
    for (title, name) in rows {
        if genres.contains_key(&title) {
            people.entry(title).or_default().insert(name);
        }
    }
    // Was das Konto angefangen oder gesehen hat, neuestes zuerst
    let watched: Vec<(i64, i64)> = sqlx::query_as(
        "SELECT f.title_id, MAX(p.updated_at) AS at
         FROM progress p JOIN files f ON f.id = p.file_id
         WHERE p.user_id = ? AND (p.seen OR p.position_s > 0)
         GROUP BY f.title_id ORDER BY at DESC",
    )
    .bind(user.id)
    .fetch_all(db)
    .await?;
    let watched: Vec<i64> = watched
        .into_iter()
        .map(|(id, _)| id)
        .filter(|id| genres.contains_key(id))
        .collect();
    let touched: HashSet<i64> = watched.iter().copied().collect();

    let because = watched.first().and_then(|&seed| {
        let titles = similar(seed, &genres, &people, &touched);
        (!titles.is_empty()).then_some(Because {
            title_id: seed,
            titles,
        })
    });
    let with_person = favorite_person(&watched, &people, &touched);
    let stale_before = now() - STALE_AFTER;
    let stale = sqlx::query_scalar::<_, i64>(sqlx::AssertSqlSafe(format!(
        "SELECT f.title_id FROM progress p JOIN files f ON f.id = p.file_id
              JOIN titles t ON t.id = f.title_id
         WHERE p.user_id = ? AND p.position_s > 0 AND NOT p.seen AND t.missing_since IS NULL
           AND {visible}
         GROUP BY f.title_id HAVING MAX(p.updated_at) < ?
         ORDER BY MAX(p.updated_at) DESC LIMIT {ROW}"
    )))
    .bind(user.id)
    .bind(stale_before)
    .fetch_all(db)
    .await?;
    // Jüngste gesehene Folge je Serie, dann die nächste ungesehene, nicht angefangene Folge
    let up_next = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "WITH last AS (
            SELECT e.title_id, MAX(e.season * 10000 + e.episode) AS pos, MAX(p.updated_at) AS at
            FROM progress p JOIN files f ON f.id = p.file_id JOIN episodes e ON e.id = f.episode_id
            WHERE p.user_id = ?1 AND p.seen AND e.season > 0
            GROUP BY e.title_id),
         next AS (
            SELECT l.title_id, l.at, MIN(e.season * 10000 + e.episode) AS pos
            FROM last l JOIN episodes e ON e.title_id = l.title_id
            WHERE e.season > 0 AND e.season * 10000 + e.episode > l.pos
              AND EXISTS (SELECT 1 FROM files f WHERE f.episode_id = e.id)
            GROUP BY l.title_id)
         SELECT MIN(f.id) AS file_id, t.id AS title_id, 0.0 AS position_s,
                NULL AS duration_s, e.id AS episode_id, e.season, e.episode,
                e.name AS episode_name, e.thumb IS NOT NULL AS has_thumb
         FROM next n JOIN titles t ON t.id = n.title_id
              JOIN episodes e ON e.title_id = n.title_id AND e.season * 10000 + e.episode = n.pos
              JOIN files f ON f.episode_id = e.id
         WHERE t.missing_since IS NULL AND {visible}
           AND NOT EXISTS (SELECT 1 FROM progress p JOIN files g ON g.id = p.file_id
                           WHERE p.user_id = ?1 AND g.episode_id = e.id
                             AND (p.seen OR p.position_s > 0))
         GROUP BY e.id ORDER BY n.at DESC LIMIT {ROW}"
    )))
    .bind(user.id)
    .fetch_all(db)
    .await?;
    Ok(Json(Recommendations {
        because,
        with_person,
        stale,
        up_next,
    }))
}

/// Ungeschaute Titel, nach Ähnlichkeit zu `seed`: gemeinsame Menschen zählen doppelt,
/// gemeinsame Genres einfach. Ohne Gemeinsamkeit kein Treffer.
fn similar(
    seed: i64,
    genres: &HashMap<i64, HashSet<String>>,
    people: &HashMap<i64, HashSet<String>>,
    touched: &HashSet<i64>,
) -> Vec<i64> {
    let empty = HashSet::new();
    let (seed_genres, seed_people) = (
        genres.get(&seed).unwrap_or(&empty),
        people.get(&seed).unwrap_or(&empty),
    );
    let mut scored: Vec<(usize, i64)> = genres
        .iter()
        .filter(|(id, _)| !touched.contains(id))
        .map(|(id, g)| {
            let shared_people = people
                .get(id)
                .map_or(0, |p| p.intersection(seed_people).count());
            (2 * shared_people + g.intersection(seed_genres).count(), *id)
        })
        .filter(|(score, _)| *score > 0)
        .collect();
    // Gleich gut: die neuere Nummer (zuletzt hinzugefügt) vorn, damit die Reihe fest bleibt
    scored.sort_by(|a, b| b.cmp(a));
    scored.into_iter().take(ROW).map(|(_, id)| id).collect()
}

/// Wer in den geschauten Titeln am häufigsten vorkommt und noch in mindestens zwei
/// ungeschauten spielt.
fn favorite_person(
    watched: &[i64],
    people: &HashMap<i64, HashSet<String>>,
    touched: &HashSet<i64>,
) -> Option<WithPerson> {
    let mut count: HashMap<&str, usize> = HashMap::new();
    for title in watched {
        for name in people.get(title).into_iter().flatten() {
            *count.entry(name).or_default() += 1;
        }
    }
    let mut names: Vec<(usize, &str)> = count.into_iter().map(|(n, c)| (c, n)).collect();
    names.sort_by(|a, b| b.0.cmp(&a.0).then(a.1.cmp(b.1)));
    names.into_iter().find_map(|(_, name)| {
        let mut titles: Vec<i64> = people
            .iter()
            .filter(|(id, p)| !touched.contains(id) && p.contains(name))
            .map(|(id, _)| *id)
            .collect();
        titles.sort_unstable_by(|a, b| b.cmp(a));
        titles.truncate(ROW);
        (titles.len() >= 2).then(|| WithPerson {
            name: name.to_owned(),
            titles,
        })
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn set(items: &[&str]) -> HashSet<String> {
        items.iter().map(|s| (*s).to_owned()).collect()
    }

    #[test]
    fn similar_titles_and_favorite_person() {
        let genres = HashMap::from([
            (1, set(&["Drama", "Krimi"])),
            (2, set(&["Krimi"])),
            (3, set(&["Komödie"])),
            (4, set(&["Drama"])),
            (5, set(&["Doku"])),
        ]);
        let people = HashMap::from([
            (1, set(&["Jonas Kessler"])),
            (3, set(&["Jonas Kessler"])),
            (5, set(&["Jonas Kessler"])),
        ]);
        let touched = HashSet::from([1]);
        // 3 teilt die Person (2 Punkte), 2 und 4 je ein Genre; 5 teilt die Person
        assert_eq!(similar(1, &genres, &people, &touched), [5, 3, 4, 2]);
        let person = favorite_person(&[1], &people, &touched).unwrap();
        assert_eq!(
            (person.name.as_str(), person.titles),
            ("Jonas Kessler", vec![5, 3])
        );
        // Spielt die Person nur noch in einem ungeschauten Titel, gibt es keine Reihe
        assert!(favorite_person(&[1], &people, &HashSet::from([1, 3])).is_none());
    }
}
