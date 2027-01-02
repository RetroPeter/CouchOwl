//! Bilder in den Medienordnern speichern (Schalter des Verwalters). Eingeschaltet liegt
//! das Bild, das die App zeigt, unter einem festen Namen neben den Dateien: `poster`,
//! `fanart`, `logo`, `seasonNN-poster`, `<Folge>-thumb`, bei Musik `cover` und im
//! Künstlerordner `folder`, `fanart`, `logo`. Andere Namen für dieselbe Art Bild (von
//! anderen Anbietern) werden gelöscht, damit nur die eigenen gelten.
//!
//! Ein Lauf plant erst alle Schritte ([`Plan`]) und führt sie dann aus; die Vorschau vor
//! dem Einschalten zählt dieselben Schritte, ohne etwas anzufassen.

use crate::meta::images;
use crate::scan::{IMAGE, extension_in, stem};
use crate::state::AppState;
use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::Arc;

const SETTING: &str = "media_images";

pub async fn enabled(db: &sqlx::SqlitePool) -> bool {
    crate::routes::system::setting(db, SETTING)
        .await
        .ok()
        .flatten()
        .is_some_and(|v| v == "true")
}

pub async fn set_enabled(db: &sqlx::SqlitePool, on: bool) -> sqlx::Result<()> {
    crate::routes::system::set_setting(db, SETTING, if on { "true" } else { "false" }).await
}

/// Welches Bild die App für ein Feld zeigt
#[derive(Debug, Clone, PartialEq)]
enum Shown {
    /// Neben der Datei, ab dem Ordner der Bibliothek
    Local(String),
    /// Im Datenordner des Servers (Name in `images`)
    Stored(String),
    /// Von Hand entfernt (Logo): auch keins neben der Datei
    Removed,
    None,
}

/// Trägt das Ordnerbild den Namen, unter dem die Ablage das Bild dieser Spalte schreibt
/// (`poster`, `fanart`, `logo`; bei einem einzelnen Film mit dessen Namen und Strich davor)?
pub fn own_copy(rel: &str, column: &str) -> bool {
    let ours = match column {
        "poster" => "poster",
        "backdrop" => "fanart",
        _ => "logo",
    };
    let name = stem(rel.rsplit('/').next().unwrap_or("")).to_lowercase();
    name == ours || name.ends_with(&format!("-{ours}"))
}

fn shown(local: Option<String>, stored: Option<String>, picked: bool) -> Shown {
    match (local, stored) {
        (_, Some(s)) if picked => Shown::Stored(s),
        (Some(l), _) => Shown::Local(l),
        (None, Some(s)) => Shown::Stored(s),
        (None, None) => Shown::None,
    }
}

/// Ein Schritt; Pfade absolut
#[derive(Debug, PartialEq)]
enum Step {
    Copy { from: PathBuf, to: PathBuf },
    Rename { from: PathBuf, to: PathBuf },
    Delete(PathBuf),
}

/// Was nach den Schritten in der Datenbank steht: Spalte und Zeile (feste Werte aus dem
/// Code), neuer Pfad ab dem Ordner der Bibliothek
#[derive(Debug, PartialEq)]
struct Update {
    table: &'static str,
    column: &'static str,
    key: (&'static str, i64, Option<(&'static str, i64)>),
    value: Option<String>,
}

#[derive(Default, Debug)]
pub struct Plan {
    steps: Vec<Step>,
    updates: Vec<Update>,
    /// Ziele, die schon eine Datei haben (werden überschrieben)
    overwrites: usize,
    /// Schon gelesene Ordner. Ohne diese Ablage las die Vorschau einen Staffelordner für
    /// jede Folge darin neu, bei 1000 Folgen 1000-mal, und kam auf der NAS nicht mehr an.
    dirs: HashMap<PathBuf, Arc<Vec<String>>>,
}

/// Was die Vorschau vor dem Einschalten zeigt
#[derive(serde::Serialize, Default, Debug, PartialEq)]
pub struct Counts {
    pub write: usize,
    pub overwrite: usize,
    pub delete: usize,
}

impl Plan {
    pub fn counts(&self) -> Counts {
        Counts {
            write: self
                .steps
                .iter()
                .filter(|s| !matches!(s, Step::Delete(_)))
                .count(),
            overwrite: self.overwrites,
            delete: self
                .steps
                .iter()
                .filter(|s| matches!(s, Step::Delete(_)))
                .count(),
        }
    }
}

/// Bilddateien eines Ordners (Name → ob Ordner), einmal gelesen
fn images_in(dir: &Path) -> Vec<String> {
    std::fs::read_dir(dir)
        .map(|entries| {
            entries
                .filter_map(Result::ok)
                .filter(|e| e.file_type().is_ok_and(|t| t.is_file()))
                .filter_map(|e| e.file_name().into_string().ok())
                .filter(|n| extension_in(n, &IMAGE))
                .collect()
        })
        .unwrap_or_default()
}

/// „jpeg“ heißt hier „jpg“
fn extension(name: &str) -> String {
    let ext = Path::new(name)
        .extension()
        .and_then(|e| e.to_str())
        .unwrap_or("jpg")
        .to_ascii_lowercase();
    if ext == "jpeg" { "jpg".into() } else { ext }
}

/// Ordner eines Pfads ab der Bibliothek („“ für die Wurzel)
fn parent(rel: &str) -> &str {
    rel.rsplit_once('/').map_or("", |(dir, _)| dir)
}

fn join(dir: &str, name: &str) -> String {
    if dir.is_empty() {
        name.to_owned()
    } else {
        format!("{dir}/{name}")
    }
}

/// Plant ein Feld: das gezeigte Bild unter `ours` in `dir`, andere Namen (`others`, und
/// `ours` mit anderer Endung) weg. Liefert den neuen Pfad für die Datenbank.
struct Field<'a> {
    root: &'a Path,
    dir: &'a str,
    ours: &'a str,
    others: &'a [&'a str],
}

impl Plan {
    /// Bilddateien eines Ordners, je Ordner einmal von der Platte gelesen. Der Plan
    /// entsteht, bevor ein Schritt ausgeführt wird; die Ablage bleibt also gültig.
    fn images_in(&mut self, dir: &Path) -> Arc<Vec<String>> {
        self.dirs
            .entry(dir.to_path_buf())
            .or_insert_with(|| Arc::new(images_in(dir)))
            .clone()
    }

    fn field(&mut self, state: &AppState, f: &Field, shown: Shown) -> Option<Option<String>> {
        let present = self.images_in(&f.root.join(f.dir));
        let matches = |name: &str| {
            let s = stem(name);
            s.eq_ignore_ascii_case(f.ours) || f.others.iter().any(|o| s.eq_ignore_ascii_case(o))
        };
        let source_ext = match &shown {
            Shown::Local(l) => extension(l),
            Shown::Stored(s) => extension(s),
            Shown::Removed => {
                for name in present.iter().filter(|n| matches(n)) {
                    self.steps
                        .push(Step::Delete(f.root.join(join(f.dir, name))));
                }
                return Some(None);
            }
            Shown::None => return None,
        };
        let target = join(f.dir, &format!("{}.{source_ext}", f.ours));
        let target_name = format!("{}.{source_ext}", f.ours);
        let target_exists = present.contains(&target_name);
        let mut moved = None;
        match shown {
            Shown::Local(local) if local == target => {}
            Shown::Local(local) => {
                self.overwrites += usize::from(target_exists);
                self.steps.push(Step::Rename {
                    from: f.root.join(&local),
                    to: f.root.join(&target),
                });
                moved = Some(local);
            }
            Shown::Stored(stored) => {
                self.overwrites += usize::from(target_exists);
                self.steps.push(Step::Copy {
                    from: images::dir(state).join(stored),
                    to: f.root.join(&target),
                });
            }
            Shown::Removed | Shown::None => unreachable!("oben behandelt"),
        }
        for name in present.iter().filter(|n| matches(n) && **n != target_name) {
            let rel = join(f.dir, name);
            if moved.as_deref() != Some(rel.as_str()) {
                self.steps.push(Step::Delete(f.root.join(rel)));
            }
        }
        Some(Some(target))
    }

    fn update(&mut self, u: Update) {
        self.updates.push(u);
    }

    /// Führt alle Schritte aus; ein Schritt, der scheitert (Ordner nur lesbar), zählt als
    /// übersprungen, die übrigen laufen weiter. Liefert die Zahl der gescheiterten.
    pub async fn run(self, db: &sqlx::SqlitePool) -> usize {
        let mut failed = 0;
        let mut broken: HashSet<PathBuf> = HashSet::new();
        for step in &self.steps {
            let ok = match step {
                Step::Copy { from, to } => copy(from, to).await,
                Step::Rename { from, to } => tokio::fs::rename(from, to).await.is_ok(),
                Step::Delete(path) => tokio::fs::remove_file(path).await.is_ok(),
            };
            if !ok {
                failed += 1;
                if let Step::Copy { to, .. } | Step::Rename { to, .. } = step {
                    broken.insert(to.clone());
                }
            }
        }
        for u in self.updates {
            // Ein Bild, das nicht geschrieben werden konnte, bleibt in der Datenbank, wie es war
            if u.value
                .as_ref()
                .is_some_and(|v| broken.iter().any(|b| b.ends_with(v)))
            {
                continue;
            }
            let (id_column, id, extra) = u.key;
            let sql = match extra {
                Some((column, _)) => format!(
                    "UPDATE {} SET {} = ? WHERE {id_column} = ? AND {column} = ?",
                    u.table, u.column
                ),
                None => format!(
                    "UPDATE {} SET {} = ? WHERE {id_column} = ?",
                    u.table, u.column
                ),
            };
            // Tabellen- und Spaltennamen stammen aus dem Code, nie aus einer Anfrage
            let query = sqlx::query(sqlx::AssertSqlSafe(sql))
                .bind(&u.value)
                .bind(id);
            let query = match extra {
                Some((_, value)) => query.bind(value),
                None => query,
            };
            if query.execute(db).await.is_err() {
                failed += 1;
            }
        }
        failed
    }
}

/// Kopiert erst daneben und benennt dann um: nie ein halbes Bild
async fn copy(from: &Path, to: &Path) -> bool {
    let temp = to.with_extension("couchowl-part");
    let ok =
        tokio::fs::copy(from, &temp).await.is_ok() && tokio::fs::rename(&temp, to).await.is_ok();
    if !ok {
        tokio::fs::remove_file(&temp).await.ok();
    }
    ok
}

/// `season01-poster`, Specials `season-specials-poster`
fn season_name(season: i64) -> String {
    if season == 0 {
        "season-specials-poster".into()
    } else {
        format!("season{season:02}-poster")
    }
}

#[derive(sqlx::FromRow)]
struct TitleRow {
    id: i64,
    kind: String,
    folder: String,
    library: String,
    locked: sqlx::types::Json<Vec<String>>,
    poster: Option<String>,
    poster_dl: Option<String>,
    backdrop: Option<String>,
    backdrop_dl: Option<String>,
    logo: Option<String>,
    logo_dl: Option<String>,
}

const TITLE: &str = "SELECT t.id, t.kind, t.folder, l.path AS library, t.locked, t.poster,
    t.poster_dl, t.backdrop, t.backdrop_dl, t.logo, t.logo_dl
    FROM titles t JOIN libraries l ON l.id = t.library_id WHERE t.missing_since IS NULL";

/// Plant die Bilder eines Films oder einer Serie
async fn plan_title(state: &AppState, plan: &mut Plan, t: TitleRow) -> sqlx::Result<()> {
    let root = state.cfg.media_dir.join(&t.library);
    let locked = |f: &str| t.locked.0.iter().any(|l| l == f);
    // Ein Film allein in einem Ordner mit anderen: Namen nach der Datei
    let loose = t.kind == "movie" && !root.join(&t.folder).is_dir();
    let (dir, prefix) = if loose {
        (
            parent(&t.folder).to_owned(),
            format!("{}-", stem(t.folder.rsplit('/').next().unwrap_or(""))),
        )
    } else {
        (t.folder.clone(), String::new())
    };
    let base = stem(t.folder.rsplit('/').next().unwrap_or("")).to_owned();
    let poster_others: Vec<String> = if loose {
        vec![base.clone()]
    } else if t.kind == "movie" {
        vec!["folder".into(), "cover".into(), "movie".into()]
    } else {
        vec!["folder".into(), "cover".into()]
    };
    let fields: [(&str, Vec<String>, Shown, &'static str); 3] = [
        (
            "poster",
            poster_others,
            shown(t.poster.clone(), t.poster_dl.clone(), locked("cover")),
            "poster",
        ),
        (
            "fanart",
            vec![format!("{prefix}backdrop")],
            shown(
                t.backdrop.clone(),
                t.backdrop_dl.clone(),
                locked("backdrop"),
            ),
            "backdrop",
        ),
        (
            "logo",
            vec![format!("{prefix}clearlogo")],
            if t.logo_dl.is_none() && locked("logo") {
                Shown::Removed
            } else {
                shown(t.logo.clone(), t.logo_dl.clone(), locked("logo"))
            },
            "logo",
        ),
    ];
    for (ours, others, shown, column) in fields {
        let ours = format!("{prefix}{ours}");
        let others: Vec<&str> = others.iter().map(String::as_str).collect();
        let field = Field {
            root: &root,
            dir: &dir,
            ours: &ours,
            others: &others,
        };
        if let Some(value) = plan.field(state, &field, shown) {
            plan.update(Update {
                table: "titles",
                column,
                key: ("id", t.id, None),
                value,
            });
        }
    }
    if t.kind != "show" {
        return Ok(());
    }
    // Staffeln: Cover im Ordner der Serie; die im Staffelordner fallen weg
    let seasons: Vec<(i64, Option<String>, Option<String>, bool)> =
        sqlx::query_as("SELECT season, local, cover_dl, picked FROM season_art WHERE title_id = ?")
            .bind(t.id)
            .fetch_all(&state.db)
            .await?;
    type EpisodeFile = (String, i64, Option<String>, Option<String>, i64);
    let files: Vec<EpisodeFile> = sqlx::query_as(
        "SELECT f.path, e.season, e.thumb, e.thumb_dl, e.id FROM files f
         JOIN episodes e ON e.id = f.episode_id WHERE f.title_id = ?",
    )
    .bind(t.id)
    .fetch_all(&state.db)
    .await?;
    let present = plan.images_in(&root.join(&t.folder));
    for (season, local, stored, picked) in seasons {
        let ours = season_name(season);
        // Andere Schreibweisen derselben Staffel im Ordner der Serie („season1-poster“)
        let spellings: Vec<String> = present
            .iter()
            .map(|n| stem(n).to_owned())
            .filter(|s| crate::scan::season_of_poster(s) == Some(season))
            .filter(|s| !s.eq_ignore_ascii_case(&ours))
            .collect();
        let others: Vec<&str> = spellings.iter().map(String::as_str).collect();
        let field = Field {
            root: &root,
            dir: &t.folder,
            ours: &ours,
            others: &others,
        };
        // Das gezeigte Bild im Staffelordner wandert; es wird danach nicht noch gelöscht
        let moved = local.as_ref().map(|l| root.join(l));
        let Some(value) = plan.field(state, &field, shown(local, stored, picked)) else {
            continue;
        };
        plan.update(Update {
            table: "season_art",
            column: "local",
            key: ("title_id", t.id, Some(("season", season))),
            value,
        });
        let season_dirs: HashSet<&str> = files
            .iter()
            .filter(|f| f.1 == season)
            .map(|f| parent(&f.0))
            .filter(|d| *d != t.folder)
            .collect();
        for dir in season_dirs {
            for name in plan.images_in(&root.join(dir)).iter() {
                let s = stem(name);
                let path = root.join(join(dir, name));
                if ["folder", "poster", "cover"]
                    .iter()
                    .any(|o| s.eq_ignore_ascii_case(o))
                    && moved.as_ref() != Some(&path)
                {
                    plan.steps.push(Step::Delete(path));
                }
            }
        }
    }
    // Folgen: `<Folge>-thumb` neben jeder Datei der Folge
    for (path, _, thumb, thumb_dl, episode) in &files {
        let ours = format!("{}-thumb", stem(path.rsplit('/').next().unwrap_or("")));
        let field = Field {
            root: &root,
            dir: parent(path),
            ours: &ours,
            others: &[],
        };
        if let Some(value) =
            plan.field(state, &field, shown(thumb.clone(), thumb_dl.clone(), false))
        {
            plan.update(Update {
                table: "episodes",
                column: "thumb",
                key: ("id", *episode, None),
                value,
            });
        }
    }
    Ok(())
}

#[derive(sqlx::FromRow)]
struct AlbumRow {
    id: i64,
    library: String,
    artist: String,
    cover: Option<String>,
    cover_dl: Option<String>,
    cover_web: Option<String>,
}

const ALBUM: &str = "SELECT a.id, l.path AS library, COALESCE(a.artist_web, a.artist) AS artist,
    a.cover, a.cover_dl, a.cover_web FROM albums a JOIN libraries l ON l.id = a.library_id";

/// Ordner der Alben: nur wo alle Stücke eines Albums allein in einem Ordner liegen
async fn album_dirs(state: &AppState) -> sqlx::Result<HashMap<i64, String>> {
    let rows: Vec<(i64, String)> = sqlx::query_as("SELECT album_id, path FROM tracks")
        .fetch_all(&state.db)
        .await?;
    let mut dir_of: HashMap<i64, HashSet<String>> = HashMap::new();
    let mut albums_in: HashMap<String, HashSet<i64>> = HashMap::new();
    for (album, path) in &rows {
        let dir = parent(path).to_owned();
        dir_of.entry(*album).or_default().insert(dir.clone());
        albums_in.entry(dir).or_default().insert(*album);
    }
    Ok(dir_of
        .into_iter()
        .filter_map(|(album, dirs)| {
            let dir = (dirs.len() == 1).then(|| dirs.into_iter().next())??;
            (!dir.is_empty() && albums_in.get(&dir).is_some_and(|a| a.len() == 1))
                .then_some((album, dir))
        })
        .collect())
}

/// Der Ordner eines einzelnen Albums, nach denselben Regeln wie [`album_dirs`], ohne alle
/// Stücke der Sammlung zu lesen (nach jedem geänderten Cover)
async fn album_dir(state: &AppState, album: i64) -> sqlx::Result<Option<String>> {
    let rows: Vec<(i64, String)> =
        sqlx::query_as("SELECT library_id, path FROM tracks WHERE album_id = ?")
            .bind(album)
            .fetch_all(&state.db)
            .await?;
    let dirs: HashSet<&str> = rows.iter().map(|(_, p)| parent(p)).collect();
    let (Some((library, _)), 1) = (rows.first(), dirs.len()) else {
        return Ok(None);
    };
    let Some(dir) = dirs.into_iter().next().filter(|d| !d.is_empty()) else {
        return Ok(None);
    };
    // Kein anderes Album direkt in diesem Ordner
    let others: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM tracks WHERE library_id = ?1 AND album_id != ?2
           AND substr(path, 1, length(?3) + 1) = ?3 || '/'
           AND instr(substr(path, length(?3) + 2), '/') = 0",
    )
    .bind(library)
    .bind(album)
    .bind(dir)
    .fetch_one(&state.db)
    .await?;
    Ok((others == 0).then(|| dir.to_owned()))
}

async fn plan_album(state: &AppState, plan: &mut Plan, a: &AlbumRow, dir: &str) {
    let root = state.cfg.media_dir.join(&a.library);
    let shown = match (&a.cover_web, &a.cover, &a.cover_dl) {
        (Some(web), _, _) => Shown::Stored(web.clone()),
        (None, Some(local), _) => Shown::Local(local.clone()),
        (None, None, Some(dl)) => Shown::Stored(dl.clone()),
        _ => Shown::None,
    };
    let field = Field {
        root: &root,
        dir,
        ours: "cover",
        others: &["folder", "front", "album"],
    };
    if let Some(value) = plan.field(state, &field, shown) {
        plan.update(Update {
            table: "albums",
            column: "cover",
            key: ("id", a.id, None),
            value,
        });
    }
}

/// Der Künstlerordner: der gemeinsame Ordner über allen Alben, wenn er so heißt wie der
/// Künstler
fn artist_dir(name: &str, album_dirs: &[&str]) -> Option<String> {
    let parents: HashSet<&str> = album_dirs.iter().map(|d| parent(d)).collect();
    let dir = (parents.len() == 1).then(|| parents.into_iter().next())??;
    let last = dir.rsplit('/').next()?;
    let same = |a: &str, b: &str| {
        let (a, b) = (crate::meta::auto::norm(a), crate::meta::auto::norm(b));
        !a.is_empty() && a == b
    };
    same(last, name).then(|| dir.to_owned())
}

async fn plan_artist(
    state: &AppState,
    plan: &mut Plan,
    library: &str,
    name: &str,
    dir: &str,
) -> sqlx::Result<()> {
    let found: Option<(Option<String>, Option<String>, Option<String>)> =
        sqlx::query_as("SELECT photo_dl, backdrop_dl, logo_dl FROM artists WHERE name = ?")
            .bind(name)
            .fetch_optional(&state.db)
            .await?;
    let Some((photo, backdrop, logo)) = found else {
        return Ok(());
    };
    let root = state.cfg.media_dir.join(library);
    for (ours, others, stored) in [
        ("folder", &[][..], photo),
        ("fanart", &["backdrop"][..], backdrop),
        ("logo", &["clearlogo"][..], logo),
    ] {
        let field = Field {
            root: &root,
            dir,
            ours,
            others,
        };
        plan.field(state, &field, shown(None, stored, false));
    }
    Ok(())
}

/// Plant alles: Titel, Alben und Künstler. `only`: nur dieser Titel bzw. dieses Album.
pub async fn plan(state: &AppState, only: Only<'_>) -> sqlx::Result<Plan> {
    let mut plan = Plan::default();
    if matches!(only, Only::All | Only::Title(_)) {
        let rows: Vec<TitleRow> = match only {
            Only::Title(id) => {
                sqlx::query_as(sqlx::AssertSqlSafe(format!("{TITLE} AND t.id = ?")))
                    .bind(id)
                    .fetch_all(&state.db)
                    .await?
            }
            _ => {
                sqlx::query_as(sqlx::AssertSqlSafe(TITLE))
                    .fetch_all(&state.db)
                    .await?
            }
        };
        for row in rows {
            plan_title(state, &mut plan, row).await?;
        }
    }
    if matches!(only, Only::Title(_)) {
        return Ok(plan);
    }
    let albums: Vec<AlbumRow> = match only {
        Only::Album(id) => {
            sqlx::query_as(sqlx::AssertSqlSafe(format!("{ALBUM} WHERE a.id = ?")))
                .bind(id)
                .fetch_all(&state.db)
                .await?
        }
        Only::Artist(name) => {
            sqlx::query_as(sqlx::AssertSqlSafe(format!(
                "{ALBUM} WHERE COALESCE(a.artist_web, a.artist) = ? COLLATE NOCASE"
            )))
            .bind(name)
            .fetch_all(&state.db)
            .await?
        }
        _ => {
            sqlx::query_as(sqlx::AssertSqlSafe(ALBUM))
                .fetch_all(&state.db)
                .await?
        }
    };
    if albums.is_empty() {
        return Ok(plan);
    }
    // Alles: einmal alle Stücke; sonst nur die der betroffenen Alben
    let dirs = if matches!(only, Only::All) {
        album_dirs(state).await?
    } else {
        let mut dirs = HashMap::new();
        for a in &albums {
            if let Some(dir) = album_dir(state, a.id).await? {
                dirs.insert(a.id, dir);
            }
        }
        dirs
    };
    if !matches!(only, Only::Artist(_)) {
        for a in &albums {
            if let Some(dir) = dirs.get(&a.id) {
                plan_album(state, &mut plan, a, dir).await;
            }
        }
    }
    if matches!(only, Only::Album(_)) {
        return Ok(plan);
    }
    // Künstler: je Name und Bibliothek
    let mut by_artist: HashMap<(String, String), Vec<&str>> = HashMap::new();
    for a in &albums {
        if let Some(dir) = dirs.get(&a.id) {
            by_artist
                .entry((a.artist.to_lowercase(), a.library.clone()))
                .or_default()
                .push(dir);
        }
    }
    for ((_, library), album_dirs) in by_artist {
        let name = albums
            .iter()
            .find(|a| {
                a.library == library
                    && dirs
                        .get(&a.id)
                        .is_some_and(|d| album_dirs.contains(&d.as_str()))
            })
            .map(|a| a.artist.clone())
            .unwrap_or_default();
        if let Some(dir) = artist_dir(&name, &album_dirs) {
            plan_artist(state, &mut plan, &library, &name, &dir).await?;
        }
    }
    Ok(plan)
}

#[derive(Clone, Copy)]
pub enum Only<'a> {
    All,
    Title(i64),
    Album(i64),
    Artist(&'a str),
}

/// Nach einer Änderung an den Bildern: schreibt die neuen gleich in die Medienordner,
/// wenn der Schalter an ist. Fehler verschluckt es; das Bild gilt im Datenordner weiter.
pub async fn sync(state: &AppState, only: Only<'_>) {
    if !enabled(&state.db).await {
        return;
    }
    if let Ok(plan) = plan(state, only).await {
        plan.run(&state.db).await;
    }
}

/// Die Aufgabe nach dem Einschalten: alles einmal. `progress(done, total, failed)`.
pub async fn run_all(
    state: &AppState,
    progress: impl Fn(i64, i64, i64),
) -> Result<(), &'static str> {
    if !enabled(&state.db).await {
        return Ok(());
    }
    let plan = plan(state, Only::All).await.map_err(|_| "internal")?;
    let total = plan.steps.len() as i64;
    progress(0, total, 0);
    let failed = plan.run(&state.db).await as i64;
    progress(total, total, failed);
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn own_copies_by_name() {
        assert!(own_copy("Filme/Matrix (1999)/poster.jpg", "poster"));
        assert!(own_copy("Filme/Matrix (1999)/Fanart.PNG", "backdrop"));
        assert!(own_copy("Filme/Lose/Matrix-logo.png", "logo"));
        assert!(!own_copy("Filme/Matrix (1999)/folder.jpg", "poster"));
        assert!(!own_copy("Filme/Matrix (1999)/backdrop.jpg", "backdrop"));
        assert!(!own_copy("Filme/Matrix (1999)/clearlogo.png", "logo"));
    }

    #[test]
    fn names_and_choices() {
        assert_eq!(season_name(0), "season-specials-poster");
        assert_eq!(season_name(3), "season03-poster");
        assert_eq!(extension("a/B.JPEG"), "jpg");
        assert_eq!(extension("p-1.png"), "png");
        // Von Hand gewählt gilt vor dem Bild neben der Datei
        assert_eq!(
            shown(Some("a.jpg".into()), Some("s.jpg".into()), true),
            Shown::Stored("s.jpg".into())
        );
        assert_eq!(
            shown(Some("a.jpg".into()), Some("s.jpg".into()), false),
            Shown::Local("a.jpg".into())
        );
        assert_eq!(shown(None, None, true), Shown::None);
        assert_eq!(
            artist_dir(
                "Vektor 84",
                &["Musik/Vektor 84/Blaue Stunde", "Musik/Vektor 84/Live"]
            ),
            Some("Musik/Vektor 84".into())
        );
        // Sammelordner heißen nicht wie der Künstler
        assert_eq!(
            artist_dir("Atlantis", &["Weihnachten/Atlantis - Bald (2008)"]),
            None
        );
        assert_eq!(artist_dir("A", &["A/x", "B/y"]), None);
    }
}
