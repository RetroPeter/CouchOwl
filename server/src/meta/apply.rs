//! Übernimmt Angaben einer Quelle in die Datenbank. Gesperrte Felder bleiben, wie sie sind.

use super::{Details, EpisodeMeta, images};
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use std::collections::{BTreeMap, HashSet};

/// Felder, die sich einzeln übernehmen und sperren lassen.
pub const FIELDS: [&str; 18] = [
    "title",
    "sort_title",
    "original_title",
    "year",
    "plot",
    "tagline",
    "age",
    "runtime_min",
    "premiered",
    "genres",
    "studios",
    "trailer",
    "ratings",
    "cast",
    "cover",
    "backdrop",
    "logo",
    "episodes",
];
/// So viele Darsteller bekommen ein Bild
const CAST_IMAGES: usize = 12;

pub struct Options {
    /// Nur diese Felder; `None`: alle
    pub fields: Option<HashSet<String>>,
    /// Nur füllen, was noch leer ist (Ergänzen ohne Nachfrage)
    pub only_empty: bool,
    /// Ein Titel nur aus dem Ordnernamen (ohne NFO und eigene Datei) gilt als leer
    pub folder_title_empty: bool,
    /// Auch gesperrte Felder überschreiben; nur die Helfer-Aufgabe „Alles neu laden“.
    /// Die Schlösser selbst bleiben.
    pub ignore_locks: bool,
}

#[derive(sqlx::FromRow)]
struct Current {
    title: String,
    original_title: Option<String>,
    year: Option<i64>,
    plot: Option<String>,
    tagline: Option<String>,
    age: Option<i64>,
    runtime_min: Option<i64>,
    premiered: Option<String>,
    genres: sqlx::types::Json<Vec<String>>,
    studios: sqlx::types::Json<Vec<String>>,
    trailer: Option<String>,
    ratings: sqlx::types::Json<BTreeMap<String, f64>>,
    locked: sqlx::types::Json<Vec<String>>,
    poster: Option<String>,
    poster_dl: Option<String>,
    backdrop: Option<String>,
    backdrop_dl: Option<String>,
    textless_dl: Option<String>,
    logo: Option<String>,
    logo_dl: Option<String>,
    /// Name und Jahr stammen nur aus dem Ordner
    from_folder: bool,
}

pub async fn apply(
    state: &AppState,
    title_id: i64,
    d: &Details,
    episodes: &[EpisodeMeta],
    options: &Options,
) -> ApiResult<()> {
    let db = &state.db;
    let sync = crate::media_images::enabled(db).await;
    let cur: Current = sqlx::query_as(
        "SELECT title, original_title, year, plot, tagline, age, runtime_min, premiered,
                genres, studios, trailer, ratings, locked, poster, poster_dl, backdrop, backdrop_dl,
                textless_dl, logo, logo_dl,
                nfo_mtime IS NULL AND sidecar_mtime IS NULL AS from_folder
         FROM titles WHERE id = ?",
    )
    .bind(title_id)
    .fetch_optional(db)
    .await?
    .ok_or(ApiError::not_found("not_found"))?;
    let has = |field: &str| options.fields.as_ref().is_none_or(|f| f.contains(field));
    let locked = |field: &str| !options.ignore_locks && cur.locked.iter().any(|l| l == field);
    let wanted = |field: &str| has(field) && !locked(field);
    // Der automatische Abgleich wählt die Teile der Folgen einzeln (`episode_names`,
    // `episode_plots`, `episode_images`); `episodes` schließt alle ein, und seine Sperre gilt
    // für alle
    let episode_part = |part: &str| wanted("episodes") || (has(part) && !locked("episodes"));
    // Der neue Wert, wenn das Feld dran ist; beim Ergänzen nur in leere Felder
    let pick = |field: &str, current: Option<String>, new: &Option<String>| match new {
        Some(new) if wanted(field) && !(options.only_empty && current.is_some()) => {
            Some(new.clone())
        }
        _ => current,
    };
    let pick_number = |field: &str, current: Option<i64>, new: Option<i64>| match new {
        Some(new) if wanted(field) && !(options.only_empty && current.is_some()) => Some(new),
        _ => current,
    };
    let pick_list = |field: &str, current: Vec<String>, new: &[String]| {
        if !new.is_empty() && wanted(field) && !(options.only_empty && !current.is_empty()) {
            new.to_vec()
        } else {
            current
        }
    };

    // Bilder zuerst laden: In der Zeit soll keine Schreibsperre auf der Datenbank liegen
    let mut poster_dl = cur.poster_dl.clone();
    let mut textless_dl = cur.textless_dl.clone();
    let mut backdrop_dl = cur.backdrop_dl.clone();
    if wanted("cover") {
        if let Some(url) = &d.poster
            && !(options.only_empty && (cur.poster.is_some() || poster_dl.is_some()))
        {
            poster_dl = images::store(state, url, &format!("t{title_id}-poster"))
                .await
                .or(poster_dl);
        }
        if let Some(url) = &d.textless
            && !(options.only_empty && textless_dl.is_some())
        {
            textless_dl = images::store(state, url, &format!("t{title_id}-textless"))
                .await
                .or(textless_dl);
        }
    }
    if wanted("backdrop")
        && let Some(url) = &d.backdrop
        && !(options.only_empty && backdrop_dl.is_some())
    {
        backdrop_dl = images::store(state, url, &format!("t{title_id}-backdrop"))
            .await
            .or(backdrop_dl);
    }
    let mut logo_dl = cur.logo_dl.clone();
    if wanted("logo")
        && let Some(url) = &d.logo
        && !(options.only_empty && (cur.logo.is_some() || logo_dl.is_some()))
    {
        logo_dl = images::store(state, url, &format!("t{title_id}-logo"))
            .await
            .or(logo_dl);
    }

    // Cover der Staffeln, die es hier gibt; ein von Hand gewähltes bleibt
    let mut season_covers = Vec::new();
    if has("seasons") && !d.season_posters.is_empty() {
        let have: Vec<(i64, bool, bool)> = sqlx::query_as(
            "SELECT e.season, COALESCE(a.picked, 0),
                    a.local IS NOT NULL OR a.cover_dl IS NOT NULL
             FROM (SELECT DISTINCT season FROM episodes WHERE title_id = ?1) e
             LEFT JOIN season_art a ON a.title_id = ?1 AND a.season = e.season",
        )
        .bind(title_id)
        .fetch_all(db)
        .await?;
        for (season, picked, filled) in have {
            let url = d.season_posters.iter().find(|(n, _)| *n == season);
            if let Some((_, url)) = url
                && (!picked || options.ignore_locks)
                && !(options.only_empty && filled)
                && let Some(name) =
                    images::store(state, url, &format!("t{title_id}-season{season}")).await
            {
                season_covers.push((season, name));
            }
        }
    }

    let has_cast: bool =
        sqlx::query_scalar("SELECT EXISTS (SELECT 1 FROM people WHERE title_id = ?)")
            .bind(title_id)
            .fetch_one(db)
            .await?;
    let take_cast = wanted("cast") && !d.people.is_empty() && !(options.only_empty && has_cast);
    let mut people_images = Vec::new();
    if take_cast {
        let mut actors = 0;
        for person in &d.people {
            // Regie, Buch und Erfinder sind je höchstens drei; bei Darstellern zählt die Grenze
            let image = match &person.image {
                Some(url) if person.kind != "actor" || actors < CAST_IMAGES => {
                    actors += usize::from(person.kind == "actor");
                    // Derselbe Mensch in mehreren Titeln: ein Bild für alle
                    images::store(state, url, &images::person_stem(url)).await
                }
                _ => None,
            };
            people_images.push(image);
        }
    }
    let mut stills = Vec::new();
    let (names, plots, take_stills) = (
        episode_part("episode_names"),
        episode_part("episode_plots"),
        episode_part("episode_images"),
    );
    let take_episodes = (names || plots || take_stills) && !episodes.is_empty();
    if take_episodes {
        let known: Vec<(i64, i64, i64, bool)> = sqlx::query_as(
            "SELECT id, season, episode, thumb IS NULL AND thumb_dl IS NULL FROM episodes
             WHERE title_id = ?",
        )
        .bind(title_id)
        .fetch_all(db)
        .await?;
        for (id, season, episode, needs_image) in known {
            let Some(meta) = episodes
                .iter()
                .find(|e| e.season == season && e.episode == episode)
            else {
                continue;
            };
            let still = match &meta.still {
                Some(url) if needs_image && take_stills => {
                    images::store(state, url, &format!("e{id}-thumb")).await
                }
                _ => None,
            };
            stills.push((id, meta, still));
        }
    }

    let mut ratings = cur.ratings.0.clone();
    if wanted("ratings") {
        for (source, value) in &d.ratings {
            if !(options.only_empty && ratings.contains_key(source)) {
                ratings.insert(source.clone(), *value);
            }
        }
    }
    let rating = ratings
        .get("tmdb")
        .or_else(|| ratings.get("imdb"))
        .or_else(|| ratings.get("tvdb"))
        .copied();
    let genres = pick_list("genres", cur.genres.0.clone(), &d.genres);
    let studios = pick_list("studios", cur.studios.0.clone(), &d.studios);
    let title_empty = options.folder_title_empty && cur.from_folder;
    let title = match &d.title {
        Some(new) if wanted("title") && (!options.only_empty || title_empty) => new.clone(),
        _ => cur.title.clone(),
    };

    let mut tx = db.begin_with("BEGIN IMMEDIATE").await?;
    sqlx::query(
        "UPDATE titles SET title = ?, original_title = ?, year = ?, plot = ?, tagline = ?,
                age = ?, runtime_min = ?, premiered = ?, genres = ?, studios = ?, trailer = ?,
                ratings = ?, rating = COALESCE(?, rating), poster_dl = ?, textless_dl = ?,
                backdrop_dl = ?, logo_dl = ?, tmdb_id = COALESCE(?, tmdb_id), imdb_id = COALESCE(?, imdb_id),
                tvdb_id = COALESCE(?, tvdb_id), matched_at = ?, year_checked = ?
         WHERE id = ?",
    )
    .bind(title)
    .bind(pick(
        "original_title",
        cur.original_title.clone(),
        &d.original_title,
    ))
    // Das Jahr der Quelle gilt immer: Das aus dem Ordnernamen stimmt oft nicht. Nur ein
    // gesperrtes Jahr bleibt.
    .bind(match d.year {
        Some(year) if !locked("year") => Some(year),
        _ => cur.year,
    })
    .bind(pick("plot", cur.plot.clone(), &d.plot))
    .bind(pick("tagline", cur.tagline.clone(), &d.tagline))
    .bind(pick_number("age", cur.age, d.age))
    .bind(pick_number("runtime_min", cur.runtime_min, d.runtime_min))
    .bind(pick("premiered", cur.premiered.clone(), &d.premiered))
    .bind(sqlx::types::Json(genres))
    .bind(sqlx::types::Json(studios))
    .bind(pick("trailer", cur.trailer.clone(), &d.trailer))
    .bind(sqlx::types::Json(ratings))
    .bind(rating)
    .bind(&poster_dl)
    .bind(&textless_dl)
    .bind(&backdrop_dl)
    .bind(&logo_dl)
    .bind(&d.tmdb_id)
    .bind(&d.imdb_id)
    .bind(&d.tvdb_id)
    .bind(now())
    .bind(now())
    .bind(title_id)
    .execute(&mut *tx)
    .await?;
    if d.ended.is_some() {
        store_end(&mut *tx, title_id, d).await?;
    }
    if take_cast {
        sqlx::query("DELETE FROM people WHERE title_id = ?")
            .bind(title_id)
            .execute(&mut *tx)
            .await?;
        let mut order = std::collections::HashMap::<&str, i64>::new();
        for (person, image) in d.people.iter().zip(people_images) {
            let ord = order.entry(person.kind.as_str()).or_default();
            sqlx::query(
                "INSERT INTO people (title_id, kind, ord, name, role, image_dl, episodes, tmdb_id)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
            )
            .bind(title_id)
            .bind(&person.kind)
            .bind(*ord)
            .bind(&person.name)
            .bind(&person.role)
            .bind(image)
            .bind(person.episodes)
            .bind(&person.tmdb_id)
            .execute(&mut *tx)
            .await?;
            *ord += 1;
        }
    }
    for (season, name) in season_covers {
        // Von Hand übernommen gilt das Cover als gewählt, sonst gewänne ein Bild im Ordner
        sqlx::query(
            "INSERT INTO season_art (title_id, season, cover_dl, picked) VALUES (?1, ?2, ?3, ?4)
             ON CONFLICT (title_id, season) DO UPDATE SET cover_dl = excluded.cover_dl,
                picked = MAX(picked, excluded.picked)
             WHERE picked = 0 OR ?5",
        )
        .bind(title_id)
        .bind(season)
        .bind(name)
        .bind(!options.only_empty)
        .bind(options.ignore_locks)
        .execute(&mut *tx)
        .await?;
    }
    // Ein Bild im Ordner hat beim Anzeigen Vorrang, außer das Feld ist gesperrt (wie nach
    // „Bilder auswählen“). Von Hand übernommen soll das neue Bild zu sehen sein. Ist das
    // Ordnerbild nur die eigene Kopie der Bilder-Ablage, gilt es als vergessen: Das neue
    // Bild gewinnt ohne Schloss, die Ablage schreibt es danach an seine Stelle.
    let mut chosen = Vec::new();
    for (field, column, local, old, new) in [
        ("cover", "poster", &cur.poster, &cur.poster_dl, &poster_dl),
        (
            "backdrop",
            "backdrop",
            &cur.backdrop,
            &cur.backdrop_dl,
            &backdrop_dl,
        ),
        ("logo", "logo", &cur.logo, &cur.logo_dl, &logo_dl),
    ] {
        let changed = old != new;
        let Some(local) = local.as_deref().filter(|_| !options.only_empty && changed) else {
            continue;
        };
        // Ohne neues Bild bliebe sonst gar keins: Die eigene Kopie bleibt dann stehen
        if sync && new.is_some() && crate::media_images::own_copy(local, column) {
            // Spaltenname aus der Liste oben, nie aus einer Anfrage
            sqlx::query(sqlx::AssertSqlSafe(format!(
                "UPDATE titles SET {column} = NULL WHERE id = ?"
            )))
            .bind(title_id)
            .execute(&mut *tx)
            .await?;
        } else {
            chosen.push(field);
        }
    }
    if !chosen.is_empty() {
        sqlx::query(
            "UPDATE titles SET locked = (SELECT json_group_array(value) FROM (
                SELECT value FROM json_each(titles.locked)
                UNION SELECT value FROM json_each(?))) WHERE id = ?",
        )
        .bind(sqlx::types::Json(&chosen))
        .bind(title_id)
        .execute(&mut *tx)
        .await?;
    }
    for (id, meta, still) in stills {
        let sql = if options.only_empty {
            "UPDATE episodes SET name = COALESCE(name, ?), plot = COALESCE(plot, ?),
                    aired = COALESCE(aired, ?), thumb_dl = COALESCE(?, thumb_dl) WHERE id = ?"
        } else {
            "UPDATE episodes SET name = COALESCE(?, name), plot = COALESCE(?, plot),
                    aired = COALESCE(?, aired), thumb_dl = COALESCE(?, thumb_dl) WHERE id = ?"
        };
        sqlx::query(sql)
            .bind(meta.name.as_ref().filter(|_| names))
            .bind(meta.plot.as_ref().filter(|_| plots))
            .bind(meta.aired.as_ref().filter(|_| names || plots))
            .bind(still)
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }
    // Abgeglichen: Die Prüfliste des automatischen Abgleichs braucht den Titel nicht mehr
    sqlx::query("DELETE FROM auto_review WHERE title_id = ?")
        .bind(title_id)
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;

    // Ohne Plakat neben der Datei bestimmt das geladene die Farbe der Seite
    if cur.poster.is_none()
        && let Some(name) = poster_dl
        && cur.poster_dl.as_deref() != Some(name.as_str())
    {
        let file = images::dir(state).join(name);
        let color = tokio::task::spawn_blocking(move || crate::color::of_image(&file))
            .await
            .map_err(|_| ApiError::INTERNAL)?;
        sqlx::query("UPDATE titles SET color = ? WHERE id = ?")
            .bind(color)
            .bind(title_id)
            .execute(db)
            .await?;
    }
    // Eingeschaltet: die neuen Bilder gleich neben die Dateien
    crate::media_images::sync(state, crate::media_images::Only::Title(title_id)).await;
    Ok(())
}

/// Merkt sich, ob die Serie beendet ist und in welchem Jahr; das Umbenennen braucht es für
/// den Ordnernamen.
pub(crate) async fn store_end(
    db: impl sqlx::SqliteExecutor<'_>,
    title_id: i64,
    d: &Details,
) -> sqlx::Result<()> {
    sqlx::query(
        "UPDATE titles SET ended = ?, end_year = ?, end_checked = ?
         WHERE id = ? AND kind = 'show'",
    )
    .bind(d.ended)
    .bind(d.end_year)
    .bind(now())
    .bind(title_id)
    .execute(db)
    .await?;
    Ok(())
}
