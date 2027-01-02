//! Intro und Abspann finden, damit die App sie überspringen kann.
//!
//! Zuerst zählen Kapitel mit passendem Namen („Intro“, „Vorspann“, „Abspann“ …). Ohne
//! solche Kapitel vergleicht der Server bei Serien den Ton benachbarter Folgen einer
//! Staffel: Die Titelmelodie am Anfang und die Musik im Abspann klingen in jeder Folge
//! gleich. Dafür liefert ffmpeg einen akustischen Fingerabdruck (Chromaprint), etwa acht
//! Werte je Sekunde; gleiche Stellen unterscheiden sich darin nur in wenigen Bits.

use crate::now;
use crate::probe::{Chapter, MediaInfo};
use crate::state::AppState;
use regex::Regex;
use std::path::Path;
use std::sync::LazyLock;
use std::time::Duration;

/// Sekunden je Wert des Fingerabdrucks (4096 Samples bei 11025 Hz, zu zwei Dritteln überlappend)
const STEP_S: f64 = 0.1238;
/// Bis hierhin wird ein Intro gesucht: die ersten fünf Minuten, höchstens 40 % der Folge
const INTRO_WINDOW_S: f64 = 300.0;
/// So viel vom Ende wird nach dem Abspann durchsucht
const CREDITS_WINDOW_S: f64 = 300.0;
/// Erlaubte Länge eines Intros
const INTRO_MIN_S: f64 = 15.0;
const INTRO_MAX_S: f64 = 150.0;
const CREDITS_MIN_S: f64 = 15.0;
/// Zwei Werte gelten als gleich, wenn sich höchstens so viele ihrer 32 Bits unterscheiden
const MAX_BITS: u32 = 8;
/// Lücken bis zu dieser Länge (in Werten, rund 2,5 s) unterbrechen eine Übereinstimmung nicht
const MAX_GAP: usize = 20;
/// Höchstdauer für das Lesen einer Datei, damit eine kaputte Datei die Aufgabe nicht aufhält
const FFMPEG_TIME: Duration = Duration::from_secs(2 * 60);

/// Ein Abschnitt in Sekunden ab Dateianfang
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Span {
    pub start: f64,
    pub end: f64,
}

static INTRO_NAME: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(?i)^\s*(intro|opening|vorspann|titelsequenz|title sequence|op)\s*$").unwrap()
});
static CREDITS_NAME: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(?i)^\s*(credits|end credits|ending|abspann|outro|ed)\s*$").unwrap()
});

/// Intro und Abspann aus den Kapiteln. Ein Kapitel reicht bis zum Beginn des nächsten.
pub fn from_chapters(chapters: &[Chapter], duration: f64) -> (Option<Span>, Option<f64>) {
    let named = |re: &Regex| {
        chapters.iter().enumerate().find_map(|(i, c)| {
            re.is_match(c.title.as_deref()?).then(|| Span {
                start: c.start_s,
                end: chapters.get(i + 1).map_or(duration, |n| n.start_s),
            })
        })
    };
    let intro = named(&INTRO_NAME).filter(|s| s.end > s.start);
    let credits = named(&CREDITS_NAME).map(|s| s.start).filter(|s| *s > 0.0);
    (intro, credits)
}

/// Längste gemeinsame Stelle zweier Fingerabdrücke. Liefert die Stelle in `a` und in `b`
/// als Abschnitte in Werten.
pub fn longest_match(a: &[u32], b: &[u32]) -> Option<((usize, usize), (usize, usize))> {
    let mut best: Option<((usize, usize), (usize, usize))> = None;
    // Merkt sich die Stelle, wenn sie länger ist als die bisher beste
    let mut keep = |(s, e): (usize, usize), shift: isize| {
        if best.is_none_or(|((from, to), _)| e - s > to - from) {
            let in_b = ((s as isize - shift) as usize, (e as isize - shift) as usize);
            best = Some(((s, e), in_b));
        }
    };
    // `shift`: Wert i in a liegt bei i - shift in b
    for shift in -(b.len() as isize - 1)..a.len() as isize {
        let first = shift.max(0) as usize;
        let last = (b.len() as isize + shift).min(a.len() as isize) as usize;
        let mut run: Option<(usize, usize)> = None;
        let mut gap = 0;
        for i in first..last {
            let j = (i as isize - shift) as usize;
            // Stille ergibt immer denselben Wert; sie gleicht sich überall und zählt nicht
            let sound = i == 0 || a[i] != a[i - 1];
            if sound && (a[i] ^ b[j]).count_ones() <= MAX_BITS {
                run = Some(run.map_or((i, i + 1), |(s, _)| (s, i + 1)));
                gap = 0;
                continue;
            }
            let Some(found) = run else { continue };
            gap += 1;
            if gap > MAX_GAP || i + 1 == last {
                keep(found, shift);
                run = None;
                gap = 0;
            }
        }
        if let Some(found) = run {
            keep(found, shift);
        }
    }
    best
}

/// Werte in Sekunden ab `offset`
fn span(range: (usize, usize), offset: f64) -> Span {
    Span {
        start: offset + range.0 as f64 * STEP_S,
        end: offset + range.1 as f64 * STEP_S,
    }
}

/// ffmpeg brauchte länger als [`FFMPEG_TIME`]
struct TooSlow;

/// Fingerabdruck des ersten Tons von `start` an, `length` Sekunden lang
async fn fingerprint(file: &Path, start: f64, length: f64) -> Result<Option<Vec<u32>>, TooSlow> {
    let mut command = tokio::process::Command::new("ffmpeg");
    command
        .args(["-hide_banner", "-loglevel", "error", "-nostdin"])
        .args([
            "-ss",
            &format!("{start:.2}"),
            "-t",
            &format!("{length:.2}"),
            "-i",
        ])
        .arg(file)
        .args([
            "-map",
            "0:a:0",
            "-ac",
            "1",
            "-f",
            "chromaprint",
            "-fp_format",
            "raw",
            "-",
        ])
        .stdin(std::process::Stdio::null())
        .stderr(std::process::Stdio::null())
        .kill_on_drop(true);
    let out = tokio::time::timeout(FFMPEG_TIME, command.output())
        .await
        .map_err(|_| TooSlow)?;
    let Some(out) = out.ok().filter(|o| o.status.success()) else {
        return Ok(None);
    };
    let values: Vec<u32> = out
        .stdout
        .as_chunks::<4>()
        .0
        .iter()
        .map(|c| u32::from_le_bytes(*c))
        .collect();
    Ok((!values.is_empty()).then_some(values))
}

/// Eine Folge mit dem, was für den Vergleich gebraucht wird
#[derive(Clone)]
struct Episode {
    file: i64,
    duration: f64,
    intro: Option<Vec<u32>>,
    /// Fingerabdruck des Endes und wo er in der Datei beginnt
    credits: Option<(Vec<u32>, f64)>,
}

/// Intro und Abspann zweier Folgen aus dem Tonvergleich
fn compare(a: &Episode, b: &Episode) -> ([Option<Span>; 2], [Option<f64>; 2]) {
    let mut intro = [None, None];
    if let (Some(x), Some(y)) = (&a.intro, &b.intro)
        && let Some((ra, rb)) = longest_match(x, y)
    {
        let (sa, sb) = (span(ra, 0.0), span(rb, 0.0));
        if (INTRO_MIN_S..=INTRO_MAX_S).contains(&(sa.end - sa.start)) {
            intro = [Some(sa), Some(sb)];
        }
    }
    let mut credits = [None, None];
    if let (Some((x, ox)), Some((y, oy))) = (&a.credits, &b.credits)
        && let Some((ra, rb)) = longest_match(x, y)
    {
        let (sa, sb) = (span(ra, *ox), span(rb, *oy));
        // Der Abspann reicht bis fast ans Ende; Musik mitten im Schluss zählt nicht
        if sa.end - sa.start >= CREDITS_MIN_S
            && a.duration - sa.end < 20.0
            && b.duration - sb.end < 20.0
        {
            credits = [Some(sa.start), Some(sb.start)];
        }
    }
    (intro, credits)
}

async fn store(state: &AppState, file: i64, kind: &str, span: Span, source: &str) {
    let _ = sqlx::query(
        "INSERT INTO segments (file_id, kind, start_s, end_s, source) VALUES (?, ?, ?, ?, ?)
         ON CONFLICT(file_id, kind) DO UPDATE SET start_s = excluded.start_s,
             end_s = excluded.end_s, source = excluded.source",
    )
    .bind(file)
    .bind(kind)
    .bind(span.start)
    .bind(span.end)
    .bind(source)
    .execute(&state.db)
    .await;
}

type FileRow = (
    i64,
    String,
    String,
    Option<String>,
    i64,
    Option<i64>,
    Option<i64>,
);

/// Prüft alle Dateien, die neu sind oder sich geändert haben. `progress` meldet
/// (erledigt, gesamt, gerade) in Staffeln und Filmen; schon geprüfte zählen als erledigt,
/// damit die Anzeige dort weitermacht, wo der letzte Lauf aufhörte.
pub async fn run(
    state: &AppState,
    progress: impl Fn(i64, i64, Option<String>),
) -> Result<(), &'static str> {
    const DB: &str = "internal";
    let rows: Vec<FileRow> = sqlx::query_as(
        "SELECT f.id, l.path, f.path, f.probe, f.mtime, e.title_id, e.season
         FROM files f JOIN libraries l ON l.id = f.library_id
              LEFT JOIN episodes e ON e.id = f.episode_id
         WHERE f.probe IS NOT NULL
         ORDER BY e.title_id, e.season, e.episode, f.path",
    )
    .fetch_all(&state.db)
    .await
    .map_err(|_| DB)?;
    let checked: std::collections::HashMap<i64, i64> =
        sqlx::query_as::<_, (i64, i64)>("SELECT file_id, mtime FROM segment_checks")
            .fetch_all(&state.db)
            .await
            .map_err(|_| DB)?
            .into_iter()
            .collect();
    // Eine Gruppe ist eine Staffel oder ein einzelner Film
    let mut groups: Vec<Vec<FileRow>> = Vec::new();
    for row in rows {
        let key = row.5.zip(row.6);
        match groups.last_mut() {
            Some(g) if key.is_some() && g[0].5.zip(g[0].6) == key => g.push(row),
            _ => groups.push(vec![row]),
        }
    }
    let all = groups.len() as i64;
    // Nur Gruppen mit neuen oder geänderten Dateien
    groups.retain(|g| g.iter().any(|r| checked.get(&r.0) != Some(&r.4)));
    let before = all - groups.len() as i64;
    for (done, group) in groups.into_iter().enumerate() {
        if crate::routes::tasks::stopping(state, crate::routes::tasks::SEGMENTS) {
            return Err(crate::routes::tasks::CANCELLED);
        }
        progress(before + done as i64, all, group_name(state, &group).await);
        check_group(state, group, &checked).await;
    }
    progress(all, all, None);
    Ok(())
}

/// „CatDog, Staffel 2“ oder der Name der Filmdatei, für die Anzeige „gerade“
async fn group_name(state: &AppState, group: &[FileRow]) -> Option<String> {
    let first = group.first()?;
    let Some((title, season)) = first.5.zip(first.6) else {
        return Some(first.2.rsplit('/').next().unwrap_or(&first.2).to_owned());
    };
    let name: String = sqlx::query_scalar("SELECT title FROM titles WHERE id = ?")
        .bind(title)
        .fetch_optional(&state.db)
        .await
        .ok()??;
    Some(format!("{name}, S{season:02}"))
}

/// Eine Folge, deren Ton gelesen werden soll, und was davon
struct Job {
    file: i64,
    path: std::path::PathBuf,
    duration: f64,
    intro: bool,
    credits: bool,
}

async fn listen(state: &AppState, job: Job) -> Episode {
    let window = INTRO_WINDOW_S.min(job.duration * 0.4);
    let from = job.duration - CREDITS_WINDOW_S;
    let intro = async {
        if job.intro {
            fingerprint(&job.path, 0.0, window).await
        } else {
            Ok(None)
        }
    };
    let credits = async {
        if job.credits {
            fingerprint(&job.path, from, CREDITS_WINDOW_S)
                .await
                .map(|f| f.map(|f| (f, from)))
        } else {
            Ok(None)
        }
    };
    let (intro, credits) = tokio::join!(intro, credits);
    // Eine Datei, an der ffmpeg hängt, steht im Protokoll; sie zählt trotzdem als geprüft
    if matches!(intro, Err(TooSlow)) || matches!(credits, Err(TooSlow)) {
        let path = job
            .path
            .strip_prefix(&state.cfg.media_dir)
            .unwrap_or(&job.path);
        crate::tasklog::add(
            &state.db,
            "file_too_slow",
            serde_json::json!({ "path": path.to_string_lossy() }),
        )
        .await;
    }
    let (intro, credits) = (intro.ok().flatten(), credits.ok().flatten());
    Episode {
        file: job.file,
        intro,
        credits,
        duration: job.duration,
    }
}

/// Prüft eine Staffel oder einen Film. Den Ton liest sie nur von neuen oder geänderten
/// Folgen und ihren direkten Nachbarn (zum Vergleich), zwei Lesevorgänge gleichzeitig.
async fn check_group(
    state: &AppState,
    group: Vec<FileRow>,
    checked: &std::collections::HashMap<i64, i64>,
) {
    let is_show = group[0].5.is_some();
    let fresh: Vec<bool> = group
        .iter()
        .map(|r| checked.get(&r.0) != Some(&r.4))
        .collect();
    let mut jobs = Vec::new();
    for (i, (file, library, path, probe, _, _, _)) in group.iter().enumerate() {
        let info: Option<MediaInfo> = probe.as_deref().and_then(|p| serde_json::from_str(p).ok());
        let duration = info.as_ref().and_then(|i| i.duration_s).unwrap_or(0.0);
        let chapters = info.map(|i| i.chapters).unwrap_or_default();
        let (intro, credits) = from_chapters(&chapters, duration);
        if fresh[i] {
            if let Some(span) = intro {
                store(state, *file, "intro", span, "chapter").await;
            }
            if let Some(start) = credits {
                let span = Span {
                    start,
                    end: duration,
                };
                store(state, *file, "credits", span, "chapter").await;
            }
        }
        let neighbour = (i > 0 && fresh[i - 1]) || fresh.get(i + 1) == Some(&true);
        // Filme haben keine Nachbarn zum Vergleichen
        if is_show && duration > 2.0 * CREDITS_WINDOW_S && (fresh[i] || neighbour) {
            jobs.push(Job {
                file: *file,
                path: state.cfg.media_dir.join(library).join(path),
                duration,
                intro: intro.is_none(),
                credits: credits.is_none(),
            });
        }
    }
    let mut episodes = Vec::new();
    let mut jobs = jobs.into_iter();
    while let Some(a) = jobs.next() {
        match jobs.next() {
            Some(b) => {
                let (a, b) = tokio::join!(listen(state, a), listen(state, b));
                episodes.extend([a, b]);
            }
            None => episodes.push(listen(state, a).await),
        }
    }
    for (file, _, _, _, mtime, _, _) in group.iter().filter(|r| checked.get(&r.0) != Some(&r.4)) {
        let _ = sqlx::query(
            "INSERT INTO segment_checks (file_id, mtime, checked_at) VALUES (?, ?, ?)
             ON CONFLICT(file_id) DO UPDATE SET mtime = excluded.mtime, checked_at = excluded.checked_at",
        )
        .bind(file)
        .bind(mtime)
        .bind(now())
        .execute(&state.db)
        .await;
    }
    // Jede Folge mit der nächsten vergleichen, die letzte mit der vorletzten
    let mut found_intro = vec![false; episodes.len()];
    let mut found_credits = vec![false; episodes.len()];
    for i in 0..episodes.len().saturating_sub(1) {
        let (a, b) = (episodes[i].clone(), episodes[i + 1].clone());
        // Der Vergleich rechnet einige Millionen Schritte; nicht auf dem Netz-Thread
        let Ok((intro, credits)) = tokio::task::spawn_blocking(move || compare(&a, &b)).await
        else {
            continue;
        };
        for (k, idx) in [i, i + 1].into_iter().enumerate() {
            if let Some(span) = intro[k]
                && !found_intro[idx]
            {
                store(state, episodes[idx].file, "intro", span, "audio").await;
                found_intro[idx] = true;
            }
            if let Some(start) = credits[k]
                && !found_credits[idx]
            {
                let end = episodes[idx].duration;
                store(
                    state,
                    episodes[idx].file,
                    "credits",
                    Span { start, end },
                    "audio",
                )
                .await;
                found_credits[idx] = true;
            }
        }
    }
}

/// Stunde (Ortszeit), zu der die nächtliche Prüfung läuft; `None` aus.
pub const SCHEDULE_KEY: &str = "segments_hour";
pub const DEFAULT_HOUR: i64 = 3;

/// Startet die Prüfung einmal am Tag zur eingestellten Stunde.
pub async fn nightly(state: AppState) {
    let mut last_day = String::new();
    loop {
        tokio::time::sleep(Duration::from_secs(10 * 60)).await;
        let hour = schedule(&state).await;
        if let (Some(hour), Some((current, day))) = (hour, local_time(&state.db).await)
            && current == hour
            && day != last_day
        {
            last_day = day;
            crate::routes::tasks::start(&state, crate::routes::tasks::SEGMENTS);
        }
    }
}

/// Stunde und Tag in Ortszeit; SQLite kennt sie über TZ des Containers.
pub(crate) async fn local_time(db: &sqlx::SqlitePool) -> Option<(i64, String)> {
    sqlx::query_as(
        "SELECT CAST(strftime('%H', 'now', 'localtime') AS INTEGER), date('now', 'localtime')",
    )
    .fetch_optional(db)
    .await
    .ok()
    .flatten()
}

/// Eingestellte Stunde; nichts gespeichert heißt 3 Uhr, „off“ aus.
pub async fn schedule(state: &AppState) -> Option<i64> {
    match crate::routes::system::setting(&state.db, SCHEDULE_KEY)
        .await
        .ok()
        .flatten()
    {
        None => Some(DEFAULT_HOUR),
        Some(v) => v.parse().ok().filter(|h| (0..24).contains(h)),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn chapter(start_s: f64, title: &str) -> Chapter {
        Chapter {
            start_s,
            title: Some(title.into()),
        }
    }

    #[test]
    fn chapters_name_intro_and_credits() {
        let list = [
            chapter(0.0, "Kapitel 1"),
            chapter(62.0, "Intro"),
            chapter(120.0, "Kapitel 3"),
            chapter(1250.0, "Abspann"),
        ];
        let (intro, credits) = from_chapters(&list, 1300.0);
        assert_eq!(
            intro,
            Some(Span {
                start: 62.0,
                end: 120.0
            })
        );
        assert_eq!(credits, Some(1250.0));
        assert_eq!(
            from_chapters(&[chapter(0.0, "Introduction to Physics")], 100.0),
            (None, None)
        );
    }

    #[test]
    fn finds_shared_melody_at_different_places() {
        // Pseudozufällige Werte; dieselbe „Melodie“ steckt in a bei 100, in b bei 30
        let mut seed = 7u32;
        let mut next = || {
            seed ^= seed << 13;
            seed ^= seed >> 17;
            seed ^= seed << 5;
            seed
        };
        let melody: Vec<u32> = (0..250).map(|_| next()).collect();
        let mut a: Vec<u32> = (0..100).map(|_| next()).collect();
        a.extend(&melody);
        a.extend((0..80).map(|_| next()));
        let mut b: Vec<u32> = (0..30).map(|_| next()).collect();
        // Ein paar gestörte Bits zählen noch als gleich
        b.extend(melody.iter().map(|v| v ^ 0b101));
        b.extend((0..60).map(|_| next()));
        let ((a0, a1), (b0, b1)) = longest_match(&a, &b).unwrap();
        assert_eq!((a0, a1, b0, b1), (100, 350, 30, 280));
    }

    /// Echter Ton durch ffmpeg: dasselbe Stück steckt in zwei Dateien an anderer Stelle
    #[tokio::test]
    async fn fingerprints_of_real_audio_line_up() {
        let dir = tempfile::tempdir().unwrap();
        let make = |name: &str, lead: u32, seed: u32| {
            let out = dir.path().join(name);
            // Tonfolgen: Notenwechsel alle paar Zehntelsekunden, je Datei andere Ränder
            let notes = |len: u32, rate: u32, base: u32| {
                format!(
                    "aevalsrc='sin(2*PI*t*({base}+90*floor(mod(t*{rate}+t*t/7,9))))':d={len}:s=22050"
                )
            };
            let filter = format!(
                "{}[a];{}[m];{}[b];[a][m][b]concat=n=3:v=0:a=1",
                notes(lead, 3 + seed, 400 + 70 * seed),
                notes(40, 4, 250),
                notes(20, 5 + seed, 700 + 50 * seed)
            );
            let ok = std::process::Command::new("ffmpeg")
                .args([
                    "-hide_banner",
                    "-loglevel",
                    "error",
                    "-y",
                    "-filter_complex",
                    &filter,
                ])
                .arg(&out)
                .status()
                .is_ok_and(|s| s.success());
            ok.then_some(out)
        };
        let (Some(a), Some(b)) = (make("a.wav", 30, 1), make("b.wav", 10, 2)) else {
            return; // ohne ffmpeg nichts zu prüfen
        };
        let fa = fingerprint(&a, 0.0, 90.0).await.ok().flatten().unwrap();
        let fb = fingerprint(&b, 0.0, 70.0).await.ok().flatten().unwrap();
        let (ra, rb) = longest_match(&fa, &fb).unwrap();
        let (sa, sb) = (span(ra, 0.0), span(rb, 0.0));
        assert!(
            (sa.start - 30.0).abs() < 3.0 && (sb.start - 10.0).abs() < 3.0,
            "{sa:?} {sb:?}"
        );
        assert!((sa.end - sa.start - 40.0).abs() < 4.0, "{sa:?}");
    }
}
