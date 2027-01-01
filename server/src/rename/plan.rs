//! Planen: sieht die abgeglichenen Titel auf der Platte an und sammelt die Schritte, die
//! ihnen ihre Namen gäben. Geändert wird hier nichts.

use super::names::{
    SUBTITLES, after, base, clean, episode_stem, extension, fixed, is_version, join, more_episodes,
    named, owner, parent, same, season_dir, show_name, used, videos_in,
};
use super::{Item, Plan, Skip, Step, StepKind, playing, recover};
use crate::scan::{
    IMAGE, VIDEO, entries, extension_in, is_extra_folder, is_trailer, parse_season,
    skipped as hidden, stem, without_part,
};
use crate::state::AppState;
use crate::{library, now};
use std::collections::{HashMap, HashSet};
use std::path::Path;

/// So lange gilt die Auskunft der Quelle, dass eine Serie noch läuft
const END_FRESH_SECS: i64 = 30 * 86_400;

/// Warum ein Titel nicht geplant werden kann
enum Stop {
    /// Platte und Datenbank passen nicht zusammen
    Stale,
    /// Das Ziel ist belegt
    Taken(String),
}

impl From<String> for Stop {
    fn from(target: String) -> Self {
        Self::Taken(target)
    }
}

/// Sammelt die Schritte eines Titels und merkt sich, was dabei frei wird und was entsteht
struct Draft<'a> {
    root: &'a Path,
    steps: Vec<Step>,
    gone: HashSet<String>,
    made: HashSet<String>,
    /// Namen je Ordner, klein geschrieben: Auf Netzlaufwerken sind „Alien“ und „alien“ eins
    names: HashMap<String, HashSet<String>>,
}

impl<'a> Draft<'a> {
    fn new(root: &'a Path) -> Self {
        Self {
            root,
            steps: Vec::new(),
            gone: HashSet::new(),
            made: HashSet::new(),
            names: HashMap::new(),
        }
    }

    fn on_disk(&mut self, path: &str) -> bool {
        let root = self.root;
        let dir = parent(path).to_owned();
        self.names
            .entry(dir)
            .or_insert_with_key(|dir| {
                std::fs::read_dir(root.join(dir))
                    .map(|all| {
                        all.flatten()
                            .filter_map(|e| Some(e.file_name().to_str()?.to_lowercase()))
                            .collect()
                    })
                    .unwrap_or_default()
            })
            .contains(&base(path).to_lowercase())
    }

    fn taken(&mut self, path: &str) -> bool {
        let key = path.to_lowercase();
        self.made.contains(&key) || (!self.gone.contains(&key) && self.on_disk(path))
    }

    /// Benennt um oder verschiebt; `Err` nennt das Ziel, wenn es belegt ist
    fn rename(&mut self, kind: StepKind, old: String, new: String) -> Result<(), String> {
        if old == new {
            return Ok(());
        }
        if !same(&old, &new) && self.taken(&new) {
            return Err(new);
        }
        self.gone.insert(old.to_lowercase());
        self.made.insert(new.to_lowercase());
        self.steps.push(Step { kind, old, new });
        Ok(())
    }

    /// Legt den Ordner an, falls es ihn weder gibt noch der Plan ihn schon anlegt
    fn mkdir(&mut self, dir: &str) -> Result<(), String> {
        if self.made.contains(&dir.to_lowercase()) {
            return Ok(());
        }
        if self.on_disk(dir) {
            return if self.root.join(dir).is_dir() {
                Ok(())
            } else {
                Err(dir.to_owned())
            };
        }
        self.made.insert(dir.to_lowercase());
        self.steps.push(Step {
            kind: StepKind::Mkdir,
            old: String::new(),
            new: dir.to_owned(),
        });
        Ok(())
    }

    /// Begleitdateien von `video` in `here`: alles Genutzte, dessen Name mit dem des Videos
    /// beginnt, und seine Untertitel im Ordner `Subs`. `there`: wohin das Video kommt.
    fn companions(
        &mut self,
        inside: &[(String, bool)],
        here: &str,
        there: &str,
        video: &str,
        new_stem: &str,
        videos: &[String],
    ) -> Result<(), String> {
        for (name, is_dir) in inside {
            if *is_dir {
                if crate::subs::FOLDERS.contains(&name.to_lowercase().as_str()) {
                    self.subtitles(
                        &join(here, name),
                        here == there,
                        there,
                        video,
                        new_stem,
                        videos,
                    )?;
                }
                continue;
            }
            if fixed(name) || !used(name) {
                continue;
            }
            if let Some((mine, rest)) = owner(name, videos)
                && mine == video
            {
                self.rename(
                    StepKind::File,
                    join(here, name),
                    join(there, &format!("{new_stem}{rest}")),
                )?;
            }
        }
        Ok(())
    }

    /// Untertitel im Ordner `Subs`. Bleibt das Video in seinem Ordner, bleiben sie dort und
    /// bekommen nur den neuen Namen; zieht es um, ziehen sie neben das Video.
    fn subtitles(
        &mut self,
        folder: &str,
        stays: bool,
        there: &str,
        video: &str,
        new_stem: &str,
        videos: &[String],
    ) -> Result<(), String> {
        let Ok(inside) = entries(&self.root.join(folder)) else {
            return Ok(());
        };
        // Wohin die Ordner je Folge kommen: derselbe `Subs` oder einer neben dem Video
        let home = if stays {
            folder.to_owned()
        } else {
            join(there, base(folder))
        };
        for (name, is_dir) in inside {
            let old = join(folder, &name);
            // Serien: ein Ordner je Folge, benannt wie die Folge
            if is_dir && same(&name, stem(video)) {
                if !stays {
                    self.mkdir(&home)?;
                }
                self.rename(StepKind::Dir, old, join(&home, new_stem))?;
                continue;
            }
            if is_dir || !extension_in(&name, &SUBTITLES) {
                continue;
            }
            let rest = owner(&name, videos)
                .filter(|(mine, _)| *mine == video)
                .map(|(_, rest)| rest.to_owned());
            let new = match (rest, stays) {
                (Some(rest), true) => join(folder, &format!("{new_stem}{rest}")),
                (Some(rest), false) => join(there, &format!("{new_stem}{rest}")),
                // Einem einzelnen Video gehört alles in `Subs`, wie es auch heißt
                (None, false) if videos.len() == 1 => join(there, &format!("{new_stem}.{name}")),
                _ => continue,
            };
            self.rename(StepKind::File, old, new)?;
        }
        Ok(())
    }

    /// Trailer in den Ordnern `Trailer`/`Trailers`, die wie der alte Ordner heißen
    /// („Transporter (2008) - Trailer.mp4“), bekommen den neuen Namen.
    fn trailers(
        &mut self,
        inside: &[(String, bool)],
        dir: &str,
        new_name: &str,
    ) -> Result<(), String> {
        for (folder, _) in inside
            .iter()
            .filter(|(name, is_dir)| *is_dir && name.to_lowercase().starts_with("trailer"))
            .filter(|(name, _)| is_extra_folder(name))
        {
            let here = join(dir, folder);
            for (name, is_dir) in entries(&self.root.join(&here)).unwrap_or_default() {
                if !is_dir
                    && extension_in(&name, &VIDEO)
                    && let Some(rest) = after(&name, base(dir))
                    && rest.chars().next().is_none_or(|c| !c.is_alphanumeric())
                {
                    self.rename(
                        StepKind::File,
                        join(&here, &name),
                        join(&here, &format!("{new_name}{rest}")),
                    )?;
                }
            }
        }
        Ok(())
    }
}

#[derive(sqlx::FromRow, Debug, Clone)]
struct Title {
    id: i64,
    library_id: i64,
    library: String,
    kind: String,
    folder: String,
    title: String,
    year: Option<i64>,
    ended: Option<bool>,
    end_year: Option<i64>,
}

#[derive(sqlx::FromRow, Debug, Clone)]
struct FileRow {
    title_id: i64,
    path: String,
    season: Option<i64>,
    episode: Option<i64>,
    name: Option<String>,
}

/// Film im eigenen Ordner: Ordner und Video heißen wie der Titel, Fassungen behalten ihren
/// Zusatz („ - 4K“), Begleitdateien ziehen mit.
fn plan_movie(d: &mut Draft, t: &Title, files: &[FileRow], new_name: &str) -> Result<(), Stop> {
    let dir = &t.folder;
    let inside = entries(&d.root.join(dir)).map_err(|_| Stop::Stale)?;
    let videos = videos_in(&inside);
    let known: HashSet<String> = files.iter().map(|f| f.path.clone()).collect();
    let found: HashSet<String> = videos.iter().map(|v| join(dir, v)).collect();
    if videos.is_empty() || known != found {
        return Err(Stop::Stale);
    }
    for video in &videos {
        let rest = match after(stem(video), base(dir)) {
            Some(rest) if videos.len() > 1 || is_version(rest) => rest,
            // Mehrere Videos ohne den Ordnernamen vorn wären mehrere Filme
            None if videos.len() > 1 => return Err(Stop::Stale),
            _ => "",
        };
        let new_stem = format!("{new_name}{rest}");
        d.rename(
            StepKind::File,
            join(dir, video),
            join(dir, &format!("{new_stem}.{}", extension(video))),
        )?;
        d.companions(&inside, dir, dir, video, &new_stem, &videos)?;
    }
    // Ein einzelner Trailer heißt wie der Film; mehrere behalten ihre Namen
    let mut trailers = inside
        .iter()
        .filter(|(name, is_dir)| !is_dir && extension_in(name, &VIDEO) && is_trailer(name));
    if let (Some((one, _)), None) = (trailers.next(), trailers.next()) {
        d.rename(
            StepKind::File,
            join(dir, one),
            join(dir, &format!("{new_name}-trailer.{}", extension(one))),
        )?;
    }
    d.trailers(&inside, dir, new_name)?;
    d.rename(StepKind::Dir, dir.clone(), join(parent(dir), new_name))?;
    Ok(())
}

/// Film ohne eigenen Ordner: bekommt einen. Bilder, NFO und Metadaten-Datei, die bisher
/// den Namen der Datei trugen, heißen darin so, wie das Einlesen sie in einem Ordner sucht.
fn plan_loose(d: &mut Draft, t: &Title, files: &[FileRow], new_name: &str) -> Result<(), Stop> {
    let dir = parent(&t.folder);
    let inside = entries(&d.root.join(dir)).map_err(|_| Stop::Stale)?;
    let videos = videos_in(&inside);
    let mut own: Vec<&str> = files.iter().map(|f| base(&f.path)).collect();
    own.sort_unstable();
    if own.is_empty()
        || files
            .iter()
            .any(|f| parent(&f.path) != dir || !videos.iter().any(|v| v == base(&f.path)))
    {
        return Err(Stop::Stale);
    }
    let target = join(dir, new_name);
    if d.taken(&target) {
        return Err(Stop::Taken(target));
    }
    d.mkdir(&target)?;
    let part = |video: &str| {
        let stem = stem(video);
        stem[without_part(stem).len()..].to_owned()
    };
    for &video in &own {
        let new_stem = format!("{new_name}{}", part(video));
        d.rename(
            StepKind::File,
            join(dir, video),
            join(&target, &format!("{new_stem}.{}", extension(video))),
        )?;
        for (name, is_dir) in &inside {
            if *is_dir {
                if crate::subs::FOLDERS.contains(&name.to_lowercase().as_str()) {
                    d.subtitles(&join(dir, name), false, &target, video, &new_stem, &videos)?;
                }
            } else if extension_in(name, &SUBTITLES)
                && let Some((mine, rest)) = owner(name, &videos)
                && mine == video
            {
                d.rename(
                    StepKind::File,
                    join(dir, name),
                    join(&target, &format!("{new_stem}{rest}")),
                )?;
            }
        }
    }
    // Was den Namen der ersten Datei trägt, wie das Einlesen es bei losen Filmen sucht
    let first = base(&t.folder);
    let first_new = format!("{new_name}{}", part(first));
    let has_poster = inside.iter().any(|(name, is_dir)| {
        !is_dir
            && extension_in(name, &IMAGE)
            && same(stem(name), &format!("{}-poster", stem(first)))
    });
    for (name, is_dir) in &inside {
        let Some(rest) = after(name, stem(first)).filter(|_| !is_dir) else {
            continue;
        };
        let ext = extension(name);
        let tail = stem(rest).to_lowercase();
        let image = extension_in(name, &IMAGE);
        let new = match tail.as_str() {
            ".couchowl" if ext.eq_ignore_ascii_case("json") => crate::sidecar::FILE.to_owned(),
            "" if ext.eq_ignore_ascii_case("nfo") => format!("{first_new}.nfo"),
            "-trailer" if extension_in(name, &VIDEO) => format!("{new_name}-trailer.{ext}"),
            "-poster" if image => format!("poster.{ext}"),
            "" if image && !has_poster => format!("poster.{ext}"),
            "-fanart" | "-backdrop" | "-logo" | "-clearlogo" if image => {
                format!("{}.{ext}", &tail[1..])
            }
            _ => continue,
        };
        d.rename(StepKind::File, join(dir, name), join(&target, &new))?;
    }
    Ok(())
}

/// Serie: Folgen heißen „S01E02 - Folgentitel“ und liegen in „Staffel 01“; Folgen ohne
/// Staffelordner ziehen in ihren. Zuletzt bekommt der Ordner der Serie seinen Namen.
fn plan_show(d: &mut Draft, t: &Title, files: &[FileRow], new_name: &str) -> Result<(), Stop> {
    let dir = &t.folder;
    let top = entries(&d.root.join(dir)).map_err(|_| Stop::Stale)?;
    // Staffelordner, wie sie heute heißen
    let mut seasons: Vec<(i64, String)> = Vec::new();
    for (name, is_dir) in &top {
        if *is_dir
            && !is_extra_folder(name)
            && let Some(season) = parse_season(name)
        {
            if seasons.iter().any(|(s, _)| *s == season) {
                return Err(Stop::Taken(join(dir, &season_dir(season))));
            }
            seasons.push((season, name.clone()));
        }
    }
    let mut listed: HashMap<String, Vec<(String, bool)>> = HashMap::new();
    listed.insert(dir.clone(), top.clone());
    for file in files {
        let (Some(season), Some(episode)) = (file.season, file.episode) else {
            return Err(Stop::Stale);
        };
        let here = parent(&file.path).to_owned();
        if here != *dir && !here.starts_with(&format!("{dir}/")) {
            return Err(Stop::Stale);
        }
        if !listed.contains_key(&here) {
            let inside = entries(&d.root.join(&here)).map_err(|_| Stop::Stale)?;
            listed.insert(here.clone(), inside);
        }
        let inside = &listed[&here];
        let name = base(&file.path);
        if !inside.iter().any(|(n, is_dir)| !is_dir && n == name) {
            return Err(Stop::Stale);
        }
        let new_stem = episode_stem(
            season,
            episode,
            &more_episodes(name, episode),
            file.name.as_deref(),
        );
        // Folgen ohne Staffelordner ziehen in ihren; er entsteht, wenn er fehlt
        let there = if here == *dir {
            let folder = seasons
                .iter()
                .find(|(s, _)| *s == season)
                .map_or_else(|| season_dir(season), |(_, name)| name.clone());
            let there = join(dir, &folder);
            d.mkdir(&there)?;
            there
        } else {
            here.clone()
        };
        d.rename(
            StepKind::File,
            file.path.clone(),
            join(&there, &format!("{new_stem}.{}", extension(name))),
        )?;
        let videos = videos_in(inside);
        let inside = inside.clone();
        d.companions(&inside, &here, &there, name, &new_stem, &videos)?;
    }
    d.trailers(&top, dir, new_name)?;
    seasons.sort();
    for (season, old) in seasons {
        d.rename(
            StepKind::Dir,
            join(dir, &old),
            join(dir, &season_dir(season)),
        )?;
    }
    d.rename(StepKind::Dir, dir.clone(), join(parent(dir), new_name))?;
    Ok(())
}

/// Plant einen Titel: `Ok(None)`, wenn schon alles richtig heißt.
fn draft(root: &Path, t: &Title, files: &[FileRow]) -> Result<Option<Item>, Skip> {
    let skip = |reason, path: &str| Skip {
        reason,
        title: t.title.clone(),
        path: join(&t.library, path),
    };
    let Some(year) = t.year else {
        return Err(skip("no_year", &t.folder));
    };
    let title = clean(&t.title);
    let show = t.kind == "show";
    let new_name = if show {
        show_name(&title, year, t.ended, t.end_year).ok_or_else(|| skip("no_end", &t.folder))?
    } else {
        named(&title, &format!(" ({year})"))
    };
    // Namen mit „.“, „@“ oder „#“ vorn übergeht das Einlesen
    if title.is_empty() || hidden(&new_name) {
        return Err(skip("bad_name", &t.folder));
    }
    let mut d = Draft::new(root);
    let is_dir = root.join(&t.folder).is_dir();
    let planned = match (show, is_dir) {
        (true, true) => plan_show(&mut d, t, files, &new_name),
        (false, true) => plan_movie(&mut d, t, files, &new_name),
        (false, false) if root.join(&t.folder).is_file() => plan_loose(&mut d, t, files, &new_name),
        _ => Err(Stop::Stale),
    };
    match planned {
        Err(Stop::Stale) => return Err(skip("stale", &t.folder)),
        Err(Stop::Taken(target)) => return Err(skip("same_name", &target)),
        Ok(()) => {}
    }
    if d.steps.is_empty() {
        return Ok(None);
    }
    let new_folder = join(parent(&t.folder), &new_name);
    let stay = if is_dir {
        entries(&root.join(&t.folder))
            .unwrap_or_default()
            .into_iter()
            .filter(|(name, is_dir)| !is_dir && fixed(name))
            .map(|(name, _)| name)
            .collect()
    } else {
        Vec::new()
    };
    Ok(Some(Item {
        title_id: t.id,
        library_id: t.library_id,
        library: t.library.clone(),
        kind: t.kind.clone(),
        folder: t.folder.clone(),
        new_folder,
        steps: d.steps,
        stay,
    }))
}

/// Fragt die Quelle, ob und wann abgeglichene Serien endeten, wo das noch fehlt oder die
/// Auskunft „läuft noch“ alt ist. Fehler beenden das Fragen; die Serien stehen dann unter
/// „Übersprungen“.
async fn fetch_ends(state: &AppState, tick: &(dyn Fn(i64, i64) + Sync)) -> sqlx::Result<()> {
    let rows: Vec<(i64, Option<String>, Option<String>)> = sqlx::query_as(
        "SELECT id, tmdb_id, tvdb_id FROM titles
         WHERE kind = 'show' AND matched_at IS NOT NULL AND missing_since IS NULL
           AND (tmdb_id IS NOT NULL OR tvdb_id IS NOT NULL)
           AND COALESCE(end_checked, 0) < ? AND COALESCE(ended, 0) = 0
         ORDER BY id",
    )
    .bind(now() - END_FRESH_SECS)
    .fetch_all(&state.db)
    .await?;
    if rows.is_empty() {
        return Ok(());
    }
    let Ok(keys) = crate::meta::Keys::load(&state.db).await else {
        return Ok(());
    };
    let total = rows.len() as i64;
    for (done, (id, tmdb, tvdb)) in rows.into_iter().enumerate() {
        tick(done as i64, total);
        let (source, number) = match (tmdb, tvdb) {
            (Some(id), _) => ("tmdb", id),
            (None, Some(id)) => ("tvdb", id),
            (None, None) => continue,
        };
        match crate::meta::plain(state, &keys, crate::meta::Kind::Show, source, &number).await {
            Ok(found) => crate::meta::apply::store_end(&state.db, id, &found).await?,
            Err(crate::meta::MetaError::NotFound) => {}
            Err(e) => {
                tracing::warn!("Umbenennen: Ende der Serien nicht abgefragt ({})", e.code());
                break;
            }
        }
        tokio::time::sleep(std::time::Duration::from_millis(100)).await;
    }
    Ok(())
}

/// Sieht alle abgeglichenen Titel an und sammelt, was umzubenennen wäre.
pub async fn plan(state: &AppState, tick: impl Fn(i64, i64) + Sync) -> sqlx::Result<Plan> {
    recover(state).await?;
    fetch_ends(state, &tick).await?;
    let titles: Vec<Title> = sqlx::query_as(
        "SELECT t.id, t.library_id, l.path AS library, t.kind, t.folder, t.title, t.year,
                t.ended, t.end_year
         FROM titles t JOIN libraries l ON l.id = t.library_id
         WHERE t.matched_at IS NOT NULL AND t.missing_since IS NULL
         ORDER BY l.path, t.folder",
    )
    .fetch_all(&state.db)
    .await?;
    let rows: Vec<FileRow> = sqlx::query_as(
        "SELECT f.title_id, f.path, e.season, e.episode, e.name
         FROM files f JOIN titles t ON t.id = f.title_id
         LEFT JOIN episodes e ON e.id = f.episode_id
         WHERE t.matched_at IS NOT NULL AND t.missing_since IS NULL
         ORDER BY f.path",
    )
    .fetch_all(&state.db)
    .await?;
    let unmatched: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM titles WHERE matched_at IS NULL AND missing_since IS NULL",
    )
    .fetch_one(&state.db)
    .await?;
    let busy = playing(state).await?;
    let mut files: HashMap<i64, Vec<FileRow>> = HashMap::new();
    for row in rows {
        files.entry(row.title_id).or_default().push(row);
    }
    let total = titles.len() as i64;
    let mut items = Vec::new();
    let mut skipped = Vec::new();
    // In Portionen, damit die Platte nicht den ganzen Server aufhält und der Stand mitläuft
    for (part, chunk) in titles.chunks(50).enumerate() {
        tick((part * 50) as i64, total);
        let chunk: Vec<(Title, Vec<FileRow>)> = chunk
            .iter()
            .map(|t| (t.clone(), files.remove(&t.id).unwrap_or_default()))
            .collect();
        let media = state.cfg.media_dir.clone();
        let busy = busy.clone();
        let planned = tokio::task::spawn_blocking(move || {
            chunk
                .iter()
                .map(|(t, files)| {
                    if busy.contains(&t.id) {
                        return Err(Skip {
                            reason: "playing",
                            title: t.title.clone(),
                            path: join(&t.library, &t.folder),
                        });
                    }
                    match library::resolve(&media, &t.library) {
                        Some(root) => draft(&root, t, files),
                        None => Err(Skip {
                            reason: "stale",
                            title: t.title.clone(),
                            path: join(&t.library, &t.folder),
                        }),
                    }
                })
                .collect::<Vec<_>>()
        })
        .await
        .unwrap_or_default();
        for result in planned {
            match result {
                Ok(Some(item)) => items.push(item),
                Ok(None) => {}
                Err(skip) => skipped.push(skip),
            }
        }
    }
    // Zwei Titel, die gleich hießen: Beide bleiben, wie sie sind
    let mut targets: HashMap<(i64, String), i64> = HashMap::new();
    for item in &items {
        *targets
            .entry((item.library_id, item.new_folder.to_lowercase()))
            .or_default() += 1;
    }
    let (items, twice): (Vec<Item>, Vec<Item>) = items
        .into_iter()
        .partition(|item| targets[&(item.library_id, item.new_folder.to_lowercase())] == 1);
    skipped.extend(twice.into_iter().map(|item| Skip {
        reason: "same_name",
        title: base(&item.folder).to_owned(),
        path: join(&item.library, &item.new_folder),
    }));
    tick(total, total);
    Ok(Plan {
        id: crate::auth::random_token(),
        items,
        skipped,
        unmatched,
    })
}
