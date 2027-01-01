//! Planen je Titel: sieht einen Titel auf der Platte an und sammelt die Schritte, die ihm
//! seine Namen gäben. Geändert wird hier nichts.

use super::edition::{editions, part_letter, part_title, split_title, without_year};
use super::names::{
    SUBTITLES, after, base, clean, episode_stem, extension, fixed, is_version, join, more_episodes,
    owner, parent, same, season_dir, used, videos_in,
};
use super::{Item, Skip, Step, StepKind};
use crate::scan::{
    IMAGE, VIDEO, entries, extension_in, is_extra_folder, is_trailer, parse_season, stem,
    without_part,
};
use std::collections::{HashMap, HashSet};
use std::path::Path;

/// Warum ein Titel nicht geplant werden kann
pub(super) enum Stop {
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

/// Stand eines Entwurfs, zu dem er zurück kann, wenn eine Folge nicht geht
struct Mark {
    steps: usize,
    gone: HashSet<String>,
    made: HashSet<String>,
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

    fn mark(&self) -> Mark {
        Mark {
            steps: self.steps.len(),
            gone: self.gone.clone(),
            made: self.made.clone(),
        }
    }

    fn back_to(&mut self, mark: Mark) {
        self.steps.truncate(mark.steps);
        self.gone = mark.gone;
        self.made = mark.made;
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
pub(super) struct Title {
    pub id: i64,
    pub library_id: i64,
    pub library: String,
    pub kind: String,
    pub folder: String,
    pub title: String,
    pub year: Option<i64>,
    pub ended: Option<bool>,
    pub end_year: Option<i64>,
    pub tmdb_id: Option<String>,
    pub imdb_id: Option<String>,
    pub tvdb_id: Option<String>,
}

#[derive(sqlx::FromRow, Debug, Clone)]
pub(super) struct FileRow {
    pub title_id: i64,
    pub path: String,
    pub season: Option<i64>,
    pub episode: Option<i64>,
    pub name: Option<String>,
}

/// Wohin ein Titel soll
#[derive(Debug, Clone)]
pub(super) struct Aim {
    /// „Titel (Jahr)“ bzw. „Serie (2005 - 2019)“
    pub name: String,
    /// Der Titel des Werks ohne Jahr und Fassung: Was darin steht, ist keine Fassung
    pub work: String,
    /// Der neue Ordner des Werks, ab dem Ordner der Bibliothek
    pub folder: String,
    /// Namen, die zusätzlich eine Fassung nennen können: die Fassung aus dem gespeicherten
    /// Titel und der Sammelordner, den der Film verlässt
    pub extra: Vec<String>,
    /// `Some(id)`: Fassung des Titels `id`; die Videos ziehen in dessen Ordner
    pub into: Option<i64>,
}

/// Was ein Titel ergab
pub(super) struct Drafted {
    /// `None`: Alles heißt schon richtig
    pub item: Option<Item>,
    /// Folgen, die ihren Namen behalten
    pub kept: Vec<Skip>,
    /// Die Namen der Videos danach, ohne Endung: Fassungen desselben Films dürfen nicht gleich
    /// heißen
    pub stems: Vec<String>,
}

/// Zusatz einer Fassung: „ - Extended Regrade“, mit „ cd1“ dahinter; ohne Fassung bleibt ein
/// Zusatz wie „ - 4K“ oder „ cd1“ hinter dem alten Ordnernamen
fn suffix(
    work: &str,
    video: &str,
    folder: Option<&str>,
    extra: &[String],
    several: bool,
) -> String {
    let vstem = stem(video);
    let part = &vstem[without_part(vstem).len()..];
    let mut names = vec![vstem];
    if !several {
        names.extend(folder);
    }
    let own = editions(&names, work);
    let rest = folder.and_then(|f| after(vstem, f));
    // Fassungen in einem Ordner ohne eigene Angabe behalten, was hinter dem Ordnernamen steht
    if own.is_empty() && several && folder.is_some() {
        return rest.unwrap_or_default().to_owned();
    }
    let mut all = own;
    for e in editions(&extra.iter().map(String::as_str).collect::<Vec<_>>(), work) {
        if !all.contains(&e) {
            all.push(e);
        }
    }
    if all.is_empty() {
        return rest.filter(|r| is_version(r)).unwrap_or(part).to_owned();
    }
    format!(" - {}{part}", all.join(" "))
}

/// Film im eigenen Ordner: Ordner und Video heißen wie der Titel, Fassungen tragen ihren
/// Zusatz, Begleitdateien ziehen mit. Als Fassung eines anderen Titels ziehen die Videos in
/// dessen Ordner, der eigene Ordner bleibt und kommt weg, wenn er leer ist.
fn plan_movie(d: &mut Draft, t: &Title, files: &[FileRow], aim: &Aim) -> Result<Vec<String>, Stop> {
    let dir = &t.folder;
    let inside = entries(&d.root.join(dir)).map_err(|_| Stop::Stale)?;
    let videos = videos_in(&inside);
    let known: HashSet<String> = files.iter().map(|f| f.path.clone()).collect();
    let found: HashSet<String> = videos.iter().map(|v| join(dir, v)).collect();
    if videos.is_empty() || known != found {
        return Err(Stop::Stale);
    }
    let several = videos.len() > 1;
    // Mehrere Videos ohne den Ordnernamen vorn wären mehrere Filme
    if several && videos.iter().any(|v| after(stem(v), base(dir)).is_none()) {
        return Err(Stop::Stale);
    }
    let there = if aim.into.is_some() { &aim.folder } else { dir };
    let mut stems = Vec::new();
    for video in &videos {
        let new_stem = format!(
            "{}{}",
            aim.name,
            suffix(&aim.work, video, Some(base(dir)), &aim.extra, several)
        );
        d.rename(
            StepKind::File,
            join(dir, video),
            join(there, &format!("{new_stem}.{}", extension(video))),
        )?;
        d.companions(&inside, dir, there, video, &new_stem, &videos)?;
        stems.push(new_stem);
    }
    if aim.into.is_some() {
        return Ok(stems);
    }
    // Ein einzelner Trailer heißt wie der Film; mehrere behalten ihre Namen
    let mut trailers = inside
        .iter()
        .filter(|(name, is_dir)| !is_dir && extension_in(name, &VIDEO) && is_trailer(name));
    if let (Some((one, _)), None) = (trailers.next(), trailers.next()) {
        d.rename(
            StepKind::File,
            join(dir, one),
            join(dir, &format!("{}-trailer.{}", aim.name, extension(one))),
        )?;
    }
    d.trailers(&inside, dir, &aim.name)?;
    d.rename(StepKind::Dir, dir.clone(), aim.folder.clone())?;
    Ok(stems)
}

/// Film ohne eigenen Ordner: bekommt einen. Bilder, NFO und Metadaten-Datei, die bisher
/// den Namen der Datei trugen, heißen darin so, wie das Einlesen sie in einem Ordner sucht.
fn plan_loose(d: &mut Draft, t: &Title, files: &[FileRow], aim: &Aim) -> Result<Vec<String>, Stop> {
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
    let target = aim.folder.clone();
    if aim.into.is_none() {
        if d.taken(&target) {
            return Err(Stop::Taken(target));
        }
        d.mkdir(&target)?;
    }
    let mut stems = Vec::new();
    for &video in &own {
        let new_stem = format!(
            "{}{}",
            aim.name,
            suffix(&aim.work, video, None, &aim.extra, own.len() > 1)
        );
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
        stems.push(new_stem);
    }
    if aim.into.is_some() {
        return Ok(stems);
    }
    // Was den Namen der ersten Datei trägt, wie das Einlesen es bei losen Filmen sucht
    let first = base(&t.folder);
    let first_new = own
        .iter()
        .position(|v| *v == first)
        .and_then(|at| stems.get(at))
        .map_or_else(|| format!("{}.nfo", aim.name), |s| format!("{s}.nfo"));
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
            "" if ext.eq_ignore_ascii_case("nfo") => first_new.clone(),
            "-trailer" if extension_in(name, &VIDEO) => format!("{}-trailer.{ext}", aim.name),
            "-poster" if image => format!("poster.{ext}"),
            "" if image && !has_poster => format!("poster.{ext}"),
            "-fanart" | "-backdrop" | "-logo" | "-clearlogo" if image => {
                format!("{}.{ext}", &tail[1..])
            }
            _ => continue,
        };
        d.rename(StepKind::File, join(dir, name), join(&target, &new))?;
    }
    Ok(stems)
}

/// Teile geteilter Folgen: je Datei der Buchstabe, wenn sich mehrere Dateien eine Folge
/// teilen. Eine Datei ohne Angabe bekommt „a“, wenn sie die einzige ohne ist und „a“ frei
/// ist; sonst bleibt sie ohne Buchstaben (und behält bei gleichem Namen ihren alten).
fn parts(files: &[FileRow]) -> HashMap<String, char> {
    let mut shared: HashMap<(i64, i64), Vec<&FileRow>> = HashMap::new();
    for f in files {
        if let (Some(s), Some(e)) = (f.season, f.episode) {
            shared.entry((s, e)).or_default().push(f);
        }
    }
    let mut letters = HashMap::new();
    for group in shared.values().filter(|g| g.len() > 1) {
        let found: Vec<(&FileRow, Option<char>)> = group
            .iter()
            .map(|f| (*f, part_letter(base(&f.path), true)))
            .collect();
        let without: Vec<&&FileRow> = found
            .iter()
            .filter(|(_, l)| l.is_none())
            .map(|(f, _)| f)
            .collect();
        let a_used = found.iter().any(|(_, l)| *l == Some('a'));
        for (f, letter) in &found {
            let letter =
                letter.or((without.len() == 1 && !a_used && found.len() > 1).then_some('a'));
            if let Some(letter) = letter {
                letters.insert(f.path.clone(), letter);
            }
        }
    }
    letters
}

/// Serie: Folgen heißen „S01E02 - Folgentitel“ und liegen in „Staffel 01“; Folgen ohne
/// Staffelordner ziehen in ihren. Eine Folge, deren neuer Name belegt wäre, behält ihren
/// alten; der Rest der Serie wird trotzdem umbenannt. Zuletzt bekommt der Ordner der Serie
/// seinen Namen.
fn plan_show(
    d: &mut Draft,
    t: &Title,
    files: &[FileRow],
    aim: &Aim,
    kept: &mut Vec<String>,
) -> Result<(), Stop> {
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
    let letters = parts(files);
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
        let inside = listed[&here].clone();
        let name = base(&file.path);
        if !inside.iter().any(|(n, is_dir)| !is_dir && n == name) {
            return Err(Stop::Stale);
        }
        let part = letters.get(&file.path).copied();
        // Die Quelle kennt je Folge nur einen Titel; Teile heißen, wie ihre Datei sie nennt
        let own_title = part.and_then(|_| part_title(stem(name)));
        let new_stem = episode_stem(
            season,
            episode,
            part,
            &more_episodes(name, episode),
            own_title.as_deref().or(file.name.as_deref()),
        );
        let mark = d.mark();
        // Folgen ohne Staffelordner ziehen in ihren; er entsteht, wenn er fehlt
        let planned = (|| {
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
            let videos = videos_in(&inside);
            d.companions(&inside, &here, &there, name, &new_stem, &videos)
        })();
        if planned.is_err() {
            d.back_to(mark);
            kept.push(file.path.clone());
        }
    }
    d.trailers(&top, dir, &aim.name)?;
    seasons.sort();
    for (season, old) in seasons {
        d.rename(
            StepKind::Dir,
            join(dir, &old),
            join(dir, &season_dir(season)),
        )?;
    }
    d.rename(StepKind::Dir, dir.clone(), aim.folder.clone())?;
    Ok(())
}

/// Plant einen Titel auf das Ziel `aim` hin.
pub(super) fn draft(root: &Path, t: &Title, files: &[FileRow], aim: &Aim) -> Result<Drafted, Skip> {
    let skip = |reason, path: &str| Skip {
        id: t.id,
        reason,
        title: t.title.clone(),
        path: join(&t.library, path),
        other: None,
    };
    let mut d = Draft::new(root);
    let is_dir = root.join(&t.folder).is_dir();
    let mut kept = Vec::new();
    let planned = match (t.kind == "show", is_dir) {
        (true, true) => plan_show(&mut d, t, files, aim, &mut kept).map(|()| Vec::new()),
        (false, true) => plan_movie(&mut d, t, files, aim),
        (false, false) if root.join(&t.folder).is_file() => plan_loose(&mut d, t, files, aim),
        _ => Err(Stop::Stale),
    };
    let stems = match planned {
        Err(Stop::Stale) => return Err(skip("stale", &t.folder)),
        Err(Stop::Taken(target)) => return Err(skip("same_name", &target)),
        Ok(stems) => stems,
    };
    let kept = kept
        .into_iter()
        .map(|path| Skip {
            id: t.id,
            reason: "episode_kept",
            title: t.title.clone(),
            path: join(&t.library, &path),
            other: None,
        })
        .collect();
    if d.steps.is_empty() {
        return Ok(Drafted {
            item: None,
            kept,
            stems,
        });
    }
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
    Ok(Drafted {
        item: Some(Item {
            title_id: t.id,
            library_id: t.library_id,
            library: t.library.clone(),
            kind: t.kind.clone(),
            folder: t.folder.clone(),
            new_folder: aim.folder.clone(),
            steps: d.steps,
            stay,
            into: aim.into,
            tidy: Vec::new(),
        }),
        kept,
        stems,
    })
}

/// Der Name eines Titels aus Titel und Jahr, dazu das Werk und die Fassungen, die im
/// gespeicherten Titel standen. `Err`: warum es keinen Namen gibt.
pub(super) fn name_of(t: &Title) -> Result<(String, String, Vec<&'static str>), &'static str> {
    let year = t.year.ok_or("no_year")?;
    let (work, found) = split_title(&t.title);
    // Serien haben keine Fassungen: Dort bleibt ein solches Wort im Namen
    let (work, found) = if t.kind == "show" {
        (without_year(&t.title), Vec::new())
    } else {
        (work, found)
    };
    let title = clean(&work);
    let name = if t.kind == "show" {
        super::names::show_name(&title, year, t.ended, t.end_year).ok_or("no_end")?
    } else {
        super::names::named(&title, &format!(" ({year})"))
    };
    // Namen mit „.“, „@“ oder „#“ vorn übergeht das Einlesen
    if title.is_empty() || crate::scan::skipped(&name) {
        return Err("bad_name");
    }
    Ok((name, work, found))
}
