//! Plakatwand der Anmeldeseite: welche Bilder der Bibliothek ohne Anmeldung zu sehen sind.

use std::hash::{DefaultHasher, Hash, Hasher};

/// Mehr Bilder braucht keine Bildschirmgröße; die Wand wiederholt sie.
const MAX_IMAGES: usize = 60;
/// Altersfreigabe, ab der die Grenze nichts mehr ausschließt
pub const NO_AGE_LIMIT: u8 = 18;

/// Ein Film oder eine Serie mit dem, was die Wand darüber wissen muss.
#[derive(Clone, Debug, Default)]
pub struct Candidate {
    /// Altersfreigabe in Jahren; `None` = unbekannt
    pub age: Option<u8>,
    /// Plakat ohne Schriftzug (bei TMDB „keine Sprache“)
    pub textless_poster: Option<String>,
    /// Hochkant-Ausschnitt des Hintergrundbilds, als Ersatz
    pub backdrop_crop: Option<String>,
}

/// Wählt die Bilder der Wand aus.
///
/// - Nur Titel bis zur Altersgrenze. Titel ohne bekannte Freigabe bleiben draußen, solange
///   eine Grenze gilt: Die Wand ist vor der Anmeldung sichtbar, im Zweifel also nicht.
/// - Je Titel das Plakat ohne Schriftzug, sonst der Ausschnitt des Hintergrundbilds;
///   Titel ohne beides fehlen.
/// - Unter `min_titles` gibt es keine Wand.
/// - `seed` mischt die Reihenfolge (z. B. der Tag), damit sie nicht immer gleich aussieht.
pub fn build(candidates: Vec<Candidate>, max_age: u8, min_titles: u32, seed: u64) -> Vec<String> {
    let mut images: Vec<String> = candidates
        .into_iter()
        .filter(|c| max_age >= NO_AGE_LIMIT || c.age.is_some_and(|a| a <= max_age))
        .filter_map(|c| c.textless_poster.or(c.backdrop_crop))
        .collect();
    if images.len() < min_titles as usize {
        return Vec::new();
    }
    images.sort_by_cached_key(|image| {
        let mut h = DefaultHasher::new();
        (seed, image).hash(&mut h);
        h.finish()
    });
    images.truncate(MAX_IMAGES);
    images
}

/// Die Titel der Bibliothek, aus denen die Wand entsteht. Die Bilder sind vollständige
/// Pfade: das Plakat ohne Schriftzug aus dem Abgleich (im Datenordner), sonst das
/// Hintergrundbild neben der Datei oder das geladene, das die App hochkant beschneidet.
pub async fn candidates(state: &crate::state::AppState) -> sqlx::Result<Vec<Candidate>> {
    type Row = (
        Option<i64>,
        String,
        Option<String>,
        Option<String>,
        Option<String>,
    );
    let rows: Vec<Row> = sqlx::query_as(
        "SELECT t.age, l.path, t.backdrop, t.backdrop_dl, t.textless_dl
         FROM titles t JOIN libraries l ON l.id = t.library_id
         WHERE t.missing_since IS NULL
           AND COALESCE(t.backdrop, t.backdrop_dl, t.textless_dl) IS NOT NULL",
    )
    .fetch_all(&state.db)
    .await?;
    let images = crate::meta::images::dir(state);
    let stored = |name: String| images.join(name).to_string_lossy().into_owned();
    Ok(rows
        .into_iter()
        .map(
            |(age, library, backdrop, backdrop_dl, textless)| Candidate {
                age: age.and_then(|a| u8::try_from(a).ok()),
                textless_poster: textless.map(stored),
                backdrop_crop: backdrop
                    .map(|b| {
                        state
                            .cfg
                            .media_dir
                            .join(&library)
                            .join(b)
                            .to_string_lossy()
                            .into_owned()
                    })
                    .or(backdrop_dl.map(stored)),
            },
        )
        .collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn title(age: Option<u8>, poster: Option<&str>, backdrop: Option<&str>) -> Candidate {
        Candidate {
            age,
            textless_poster: poster.map(str::to_owned),
            backdrop_crop: backdrop.map(str::to_owned),
        }
    }

    #[test]
    fn age_limit_images_and_minimum() {
        let library = || {
            vec![
                title(Some(6), Some("a-plakat"), Some("a-hintergrund")),
                title(Some(12), None, Some("b-hintergrund")),
                title(Some(16), Some("c-plakat"), None),
                title(None, Some("d-plakat"), None),
                title(Some(0), None, None),
            ]
        };
        let sorted = |mut v: Vec<String>| {
            v.sort();
            v
        };
        // Bis 12: Plakat ohne Schrift hat Vorrang, sonst der Ausschnitt; ohne Bild kein Platz
        assert_eq!(
            sorted(build(library(), 12, 2, 1)),
            ["a-plakat", "b-hintergrund"]
        );
        // Unbekannte Freigabe zählt erst ohne Grenze
        assert_eq!(build(library(), 16, 1, 1).len(), 3);
        assert_eq!(build(library(), NO_AGE_LIMIT, 1, 1).len(), 4);
        // Zu wenige Titel: keine Wand
        assert!(build(library(), 12, 3, 1).is_empty());
        // Gleicher Tag, gleiche Reihenfolge; ein anderer Tag mischt neu
        assert_eq!(build(library(), 18, 1, 7), build(library(), 18, 1, 7));
        let many = || (0..200).map(|i| title(Some(0), Some(&format!("p{i}")), None));
        let (one, other) = (
            build(many().collect(), 0, 20, 1),
            build(many().collect(), 0, 20, 2),
        );
        assert_eq!(one.len(), MAX_IMAGES);
        assert_ne!(one, other);
    }
}
