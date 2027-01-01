//! Planen über alle Titel: wohin jeder soll, welche Titel dasselbe Ziel hätten (Fassungen
//! eines Films werden einer, doppelt abgeglichene bleiben), und welche Sammelordner danach
//! leer sind. Geändert wird hier nichts.

use super::draft::{Aim, Drafted, FileRow, Title, draft, name_of};
use super::names::{base, join, parent};
use super::{Collection, Item, Plan, Skip, playing, recover};
use crate::scan::entries;
use crate::state::AppState;
use crate::{library, now};
use regex::Regex;
use std::collections::{HashMap, HashSet};
use std::path::PathBuf;
use std::sync::LazyLock;

/// So lange gilt die Auskunft der Quelle, dass eine Serie noch läuft
const END_FRESH_SECS: i64 = 30 * 86_400;

/// Einstellung: Sammelordner auflösen (Filme direkt in die Bibliothek); ohne Eintrag an
pub const FLAT_KEY: &str = "rename_flat";

/// So viele Namen nennt die Vorschau je Sammelordner, der bleibt
const LEFT_SHOWN: usize = 5;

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

fn skip(t: &Title, reason: &'static str, path: &str) -> Skip {
    Skip {
        id: t.id,
        reason,
        title: t.title.clone(),
        path: join(&t.library, path),
        other: None,
    }
}

/// Zwei Titel, die gleich hießen: Der alte Ordnername unterscheidet die Einträge
fn twice(t: &Title, target: &str) -> Skip {
    Skip {
        title: base(&t.folder).to_owned(),
        ..skip(t, "same_name", target)
    }
}

/// Jahr im alten Ordnernamen: „Film (2001) (Extended)“ → 2001
fn folder_year(folder: &str) -> Option<&str> {
    static YEAR: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"\((\d{4})\)").unwrap());
    YEAR.captures(base(folder))
        .and_then(|c| c.get(1))
        .map(|m| m.as_str())
}

/// Zeigen die Titel auf dasselbe Werk? Dieselbe Nummer bei der Quelle.
fn same_work(members: &[&Title]) -> bool {
    let all = |id: fn(&Title) -> Option<&String>| {
        let first = id(members[0]);
        first.is_some() && members.iter().all(|t| id(t) == first)
    };
    all(|t| t.tmdb_id.as_ref()) || all(|t| t.imdb_id.as_ref()) || all(|t| t.tvdb_id.as_ref())
}

/// Fassungen eines Films, die zusammenkommen dürfen: dasselbe Werk, nur Filme, und das Jahr
/// im alten Ordnernamen widerspricht sich nicht
fn versions(members: &[&Title]) -> bool {
    let years: HashSet<&str> = members
        .iter()
        .filter_map(|t| folder_year(&t.folder))
        .collect();
    members.iter().all(|t| t.kind == "movie") && years.len() <= 1
}

/// Welcher Titel bleibt, wenn Fassungen einer werden: der, dessen Ordner schon richtig
/// heißt, sonst der älteste
fn keeper<'a>(members: &[&'a Title], folder: &str) -> &'a Title {
    members
        .iter()
        .find(|t| t.folder.eq_ignore_ascii_case(folder))
        .or_else(|| members.iter().min_by_key(|t| t.id))
        .copied()
        .unwrap_or(members[0])
}

/// Was in `dir` bleibt, wenn `leaving` (klein geschriebene Namen) gegangen ist
fn left_in(root: &std::path::Path, dir: &str, leaving: &HashSet<String>) -> Vec<String> {
    let mut left: Vec<String> = entries(&root.join(dir))
        .unwrap_or_default()
        .into_iter()
        .map(|(name, _)| name)
        .filter(|name| !leaving.contains(&name.to_lowercase()))
        .collect();
    left.sort();
    left
}

/// Derselbe Film zweimal: Der Eintrag nennt den Ordner des anderen Titels
fn duplicate(t: &Title, members: &[usize], aims: &[(&Title, Aim)]) -> Skip {
    let other = members
        .iter()
        .map(|&o| aims[o].0)
        .find(|o| o.id != t.id)
        .map(|o| join(&o.library, &o.folder));
    Skip {
        other,
        ..skip(t, "duplicate", &t.folder)
    }
}

/// Titel mit demselben Ziel: Fassungen eines Films werden einer (die anderen bekommen
/// `into`), doppelt Abgeglichenes und zufällig gleiche Namen bleiben stehen. Liefert die
/// Titel, die nicht geplant werden, und die Gruppen der Fassungen.
fn group(aims: &mut [(&Title, Aim)], skipped: &mut Vec<Skip>) -> (HashSet<usize>, Vec<Vec<usize>>) {
    let mut groups: HashMap<(i64, String), Vec<usize>> = HashMap::new();
    for (at, (t, aim)) in aims.iter().enumerate() {
        groups
            .entry((t.library_id, aim.folder.to_lowercase()))
            .or_default()
            .push(at);
    }
    let mut drop = HashSet::new();
    let mut merges = Vec::new();
    for members in groups.into_values().filter(|m| m.len() > 1) {
        let list: Vec<&Title> = members.iter().map(|&at| aims[at].0).collect();
        let folder = aims[members[0]].1.folder.clone();
        if same_work(&list) && versions(&list) {
            let keep = keeper(&list, &folder).id;
            for &at in &members {
                if aims[at].0.id != keep {
                    aims[at].1.into = Some(keep);
                }
            }
            merges.push(members);
            continue;
        }
        let twins = same_work(&list);
        for &at in &members {
            let t = aims[at].0;
            skipped.push(if twins {
                duplicate(t, &members, aims)
            } else {
                twice(t, &folder)
            });
            drop.insert(at);
        }
    }
    (drop, merges)
}

/// Prüft die Fassungen nach dem Planen: Heißen zwei Videos danach gleich oder ist ein Name
/// im gemeinsamen Ordner belegt, ist es derselbe Film doppelt, und alle bleiben stehen. Geht
/// der bleibende Titel nicht, bleiben auch die anderen.
fn settle(
    merges: &[Vec<usize>],
    aims: &[(&Title, Aim)],
    results: &mut HashMap<usize, Result<Drafted, Skip>>,
    skipped: &mut Vec<Skip>,
) {
    for members in merges {
        let keep = members
            .iter()
            .find(|&&at| aims[at].1.into.is_none())
            .copied();
        let keep_ok = keep.is_some_and(|k| matches!(results.get(&k), Some(Ok(_))));
        let mut stems: Vec<String> = members
            .iter()
            .filter_map(|at| results.get(at)?.as_ref().ok())
            .flat_map(|d| d.stems.iter().map(|s| s.to_lowercase()))
            .collect();
        let count = stems.len();
        stems.sort();
        stems.dedup();
        let clash = members
            .iter()
            .any(|at| matches!(results.get(at), Some(Err(s)) if s.reason == "same_name"));
        if keep_ok && stems.len() == count && !clash {
            continue;
        }
        let folder = &aims[members[0]].1.folder;
        for &at in members {
            let t = aims[at].0;
            let result = results.remove(&at);
            if keep_ok {
                skipped.push(duplicate(t, members, aims));
            } else if Some(at) == keep {
                skipped.extend(result.and_then(Result::err));
            } else {
                skipped.push(twice(t, folder));
            }
        }
    }
}

/// Sieht alle abgeglichenen Titel an und sammelt, was umzubenennen wäre.
pub async fn plan(state: &AppState, tick: impl Fn(i64, i64) + Sync) -> sqlx::Result<Plan> {
    recover(state).await?;
    fetch_ends(state, &tick).await?;
    let flat = crate::routes::system::setting(&state.db, FLAT_KEY)
        .await
        .ok()
        .flatten()
        .is_none_or(|v| v != "0");
    let titles: Vec<Title> = sqlx::query_as(
        "SELECT t.id, t.library_id, l.path AS library, t.kind, t.folder, t.title, t.year,
                t.ended, t.end_year, t.tmdb_id, t.imdb_id, t.tvdb_id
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
    let mut skipped = Vec::new();

    // Ziele ohne Blick auf die Platte: Name und Ordner je Titel
    let mut aims: Vec<(&Title, Aim)> = Vec::new();
    for t in &titles {
        if busy.contains(&t.id) {
            skipped.push(skip(t, "playing", &t.folder));
            continue;
        }
        let (name, work, found) = match name_of(t) {
            Ok(named) => named,
            Err(reason) => {
                skipped.push(skip(t, reason, &t.folder));
                continue;
            }
        };
        // Sammelordner: bei Filmen der Ordner über dem Titel (bei losen Filmen über der Datei)
        let collection = parent(&t.folder);
        let leaves = flat && t.kind == "movie" && !collection.is_empty();
        let home = if leaves { "" } else { collection };
        let mut extra: Vec<String> = found.iter().map(|e| (*e).to_owned()).collect();
        if leaves {
            extra.extend(collection.split('/').map(str::to_owned));
        }
        aims.push((
            t,
            Aim {
                folder: join(home, &name),
                name,
                work,
                extra,
                into: None,
            },
        ));
    }

    // Bliebe in einem Sammelordner genau ein loser Film zurück, hielte das Einlesen den
    // Sammelordner für dessen Ordner, und der Film verlöre seinen Eintrag. Dann bleiben die
    // Titel darin und bekommen dort ihre Ordner.
    let media = state.cfg.media_dir.clone();
    let mut roots: HashMap<String, Option<PathBuf>> = HashMap::new();
    for (t, _) in &aims {
        roots
            .entry(t.library.clone())
            .or_insert_with(|| library::resolve(&media, &t.library));
    }
    let held = hold(&aims, &roots).await;
    for (t, aim) in &mut aims {
        let collection = parent(&t.folder);
        if held.contains_key(&(t.library.clone(), collection.to_owned())) {
            aim.folder = join(collection, &aim.name);
            aim.extra.retain(|e| !collection.split('/').any(|c| c == e));
        }
    }

    let (drop, merges) = group(&mut aims, &mut skipped);

    // Auf der Platte planen, in Portionen, damit der Stand mitläuft
    let total = aims.len() as i64;
    let work: Vec<(usize, Title, Vec<FileRow>, Aim)> = aims
        .iter()
        .enumerate()
        .filter(|(at, _)| !drop.contains(at))
        .map(|(at, (t, aim))| {
            (
                at,
                (*t).clone(),
                files.remove(&t.id).unwrap_or_default(),
                aim.clone(),
            )
        })
        .collect();
    let mut results: HashMap<usize, Result<Drafted, Skip>> = HashMap::new();
    let mut done = 0;
    for chunk in work.chunks(50) {
        tick(done, total);
        done += chunk.len() as i64;
        let chunk = chunk.to_vec();
        let roots = roots.clone();
        let planned = tokio::task::spawn_blocking(move || {
            chunk
                .into_iter()
                .map(|(at, t, files, aim)| {
                    let result = match roots.get(&t.library).cloned().flatten() {
                        Some(root) => draft(&root, &t, &files, &aim),
                        None => Err(skip(&t, "stale", &t.folder)),
                    };
                    (at, result)
                })
                .collect::<Vec<_>>()
        })
        .await
        .unwrap_or_default();
        results.extend(planned);
    }

    settle(&merges, &aims, &mut results, &mut skipped);

    // In der Reihenfolge der Titel; Fassungen nach dem Titel, zu dem sie kommen
    let mut items: Vec<Item> = Vec::new();
    let mut later: Vec<Item> = Vec::new();
    let mut order: Vec<usize> = results.keys().copied().collect();
    order.sort_unstable();
    for at in order {
        match results.remove(&at) {
            Some(Ok(drafted)) => {
                skipped.extend(drafted.kept);
                match drafted.item {
                    Some(item) if item.into.is_some() => later.push(item),
                    Some(item) => items.push(item),
                    None => {}
                }
            }
            Some(Err(skip)) => skipped.push(skip),
            None => {}
        }
    }
    items.extend(later);
    let mut collections = tidy(&mut items, &roots).await;
    collections.extend(held.into_iter().map(|((library, dir), video)| Collection {
        path: join(&library, &dir),
        titles: 0,
        left: vec![video],
        left_count: 1,
    }));
    collections.sort_by(|a, b| a.path.cmp(&b.path));
    tick(total, total);
    Ok(Plan {
        id: crate::auth::random_token(),
        items,
        skipped,
        unmatched,
        flat,
        collections,
    })
}

/// Sammelordner, die nicht aufgelöst werden dürfen, mit dem losen Film, der darin bliebe:
/// Nach dem Auflösen läge dort genau ein Video ohne Filmordner daneben. Das Einlesen nähme
/// den Sammelordner dann für den Ordner dieses Films.
async fn hold(
    aims: &[(&Title, Aim)],
    roots: &HashMap<String, Option<PathBuf>>,
) -> HashMap<(String, String), String> {
    static YEAR: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"\(\d{4}\)").unwrap());
    // Was jeden Sammelordner verlässt: die Ordner und Dateien der Titel, die gehen
    let mut leaving: HashMap<(String, String), HashSet<String>> = HashMap::new();
    for (t, aim) in aims {
        let collection = parent(&t.folder);
        if !collection.is_empty() && parent(&aim.folder) != collection {
            leaving
                .entry((t.library.clone(), collection.to_owned()))
                .or_default()
                .insert(base(&t.folder).to_lowercase());
        }
    }
    let roots = roots.clone();
    tokio::task::spawn_blocking(move || {
        leaving
            .into_iter()
            .filter_map(|((library, dir), gone)| {
                let root = roots.get(&library).cloned().flatten()?;
                let inside = entries(&root.join(&dir)).ok()?;
                let stay: Vec<&(String, bool)> = inside
                    .iter()
                    .filter(|(name, _)| !gone.contains(&name.to_lowercase()))
                    .collect();
                let stay: Vec<(String, bool)> = stay.into_iter().cloned().collect();
                let videos = super::names::videos_in(&stay);
                let films = stay
                    .iter()
                    .any(|(name, is_dir)| *is_dir && YEAR.is_match(name));
                let [video] = videos.as_slice() else {
                    return None;
                };
                (!films).then(|| ((library, dir), video.clone()))
            })
            .collect()
    })
    .await
    .unwrap_or_default()
}

/// Was aus `names` (Pfade ab der Bibliothek) direkt in `dir` liegt, klein geschrieben
fn names_in(dir: &str, paths: impl Iterator<Item = String>) -> HashSet<String> {
    paths
        .filter(|p| parent(p) == dir)
        .map(|p| base(&p).to_lowercase())
        .collect()
}

/// Prüft auf der Platte, was in jedem Ordner bleibt, wenn die genannten Namen gegangen sind
async fn leftovers(
    wanted: HashMap<(String, String), HashSet<String>>,
    roots: &HashMap<String, Option<PathBuf>>,
) -> HashMap<(String, String), Vec<String>> {
    let roots = roots.clone();
    tokio::task::spawn_blocking(move || {
        wanted
            .into_iter()
            .map(|((library, dir), names)| {
                // Ohne Ordner der Bibliothek bleibt etwas: Dann wird nichts entfernt
                let left = match roots.get(&library).cloned().flatten() {
                    Some(root) => left_in(&root, &dir, &names),
                    None => vec![String::new()],
                };
                ((library, dir), left)
            })
            .collect()
    })
    .await
    .unwrap_or_default()
}

/// Ordner, die nach dem Lauf leer wären: der alte Ordner einer Fassung, wenn alles darin
/// umzieht, und Sammelordner, die alle ihre Filme verlassen. Der Titel, der als letzter aus
/// einem Ordner geht, räumt ihn weg; die Ordner der Fassungen vor ihrem Sammelordner.
async fn tidy(items: &mut [Item], roots: &HashMap<String, Option<PathBuf>>) -> Vec<Collection> {
    let olds = |item: &Item| item.steps.iter().map(|s| s.old.clone()).collect::<Vec<_>>();
    // Erst die Ordner der Fassungen
    let mut wanted = HashMap::new();
    for item in items.iter().filter(|i| i.into.is_some()) {
        let names = names_in(&item.folder, olds(item).into_iter());
        if !names.is_empty() {
            wanted.insert((item.library.clone(), item.folder.clone()), names);
        }
    }
    let own_left = leftovers(wanted, roots).await;
    for item in items.iter_mut() {
        if own_left
            .get(&(item.library.clone(), item.folder.clone()))
            .is_some_and(Vec::is_empty)
        {
            item.tidy.push(item.folder.clone());
        }
    }
    // Dann die Sammelordner, die Titel verlassen
    let mut wanted: HashMap<(String, String), HashSet<String>> = HashMap::new();
    let mut last: HashMap<(String, String), usize> = HashMap::new();
    let mut count: HashMap<(String, String), usize> = HashMap::new();
    for (at, item) in items.iter().enumerate() {
        let from = parent(&item.folder);
        if from.is_empty() || from == parent(&item.new_folder) {
            continue;
        }
        let key = (item.library.clone(), from.to_owned());
        let names = wanted.entry(key.clone()).or_default();
        // Der Ordner des Titels geht mit, wenn er umzieht oder leer ausgeht; ein loser Film
        // nimmt seine Dateien einzeln mit
        let moves =
            item.steps.iter().any(|s| s.old == item.folder) || item.tidy.contains(&item.folder);
        if moves {
            names.insert(base(&item.folder).to_lowercase());
        }
        names.extend(names_in(from, olds(item).into_iter()));
        *count.entry(key.clone()).or_default() += 1;
        last.insert(key, at);
    }
    let left = leftovers(wanted, roots).await;
    let mut collections: Vec<Collection> = left
        .into_iter()
        .map(|(key, rest)| {
            if rest.is_empty() {
                items[last[&key]].tidy.push(key.1.clone());
            }
            Collection {
                path: join(&key.0, &key.1),
                titles: count.get(&key).copied().unwrap_or_default(),
                left_count: rest.len(),
                left: rest.into_iter().take(LEFT_SHOWN).collect(),
            }
        })
        .collect();
    collections.sort_by(|a, b| a.path.cmp(&b.path));
    // Tiefere Ordner zuerst: der Ordner einer Fassung vor seinem Sammelordner
    for item in items.iter_mut() {
        item.tidy
            .sort_by_key(|d| std::cmp::Reverse(d.matches('/').count()));
    }
    collections
}

#[cfg(test)]
mod tests {
    use super::*;

    fn title(id: i64, folder: &str, tmdb: Option<&str>) -> Title {
        Title {
            id,
            library_id: 1,
            library: "Filme".into(),
            kind: "movie".into(),
            folder: folder.into(),
            title: "Der Herr der Ringe - Die Gefährten".into(),
            year: Some(2001),
            ended: None,
            end_year: None,
            tmdb_id: tmdb.map(Into::into),
            imdb_id: None,
            tvdb_id: None,
        }
    }

    #[test]
    fn versions_need_the_same_work_and_year() {
        let a = title(
            1,
            "Sammlung/Der Herr der Ringe (1) - Die Gefährten (2001) (Extended)",
            Some("120"),
        );
        let b = title(
            2,
            "Sammlung/Der Herr der Ringe (1) - Die Gefährten (2001) (Extended) (Regrade)",
            Some("120"),
        );
        let c = title(3, "Transporter 2 (2005)", Some("120"));
        let d = title(4, "Ohne Nummer", None);
        assert!(same_work(&[&a, &b]) && versions(&[&a, &b]));
        // Anderes Jahr im Ordnernamen: kein Film in zwei Fassungen, sondern falsch abgeglichen
        assert!(same_work(&[&a, &c]) && !versions(&[&a, &c]));
        assert!(!same_work(&[&a, &d]));
        assert_eq!(
            keeper(&[&b, &a], "Der Herr der Ringe - Die Gefährten (2001)").id,
            1
        );
        assert_eq!(folder_year("Film (2001) (Extended)"), Some("2001"));
        assert_eq!(folder_year("Unter Geiern 1964"), None);
    }
}
