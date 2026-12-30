//! Verkleinerte Bilder. Plakate und Hintergrundbilder liegen oft in voller Größe neben den
//! Dateien (mehrere MB); die App braucht für eine Kachel nur einen Bruchteil davon. Der
//! Server verkleinert ein Bild einmal je Größenstufe und legt das Ergebnis im Datenordner
//! ab. Die Originale bleiben unberührt.

use crate::state::AppState;
use image::imageops::FilterType;
use sha2::{Digest, Sha256};
use std::path::{Path, PathBuf};
use std::sync::LazyLock;
use tokio::sync::Semaphore;

/// Erlaubte Breiten. Die App nimmt die nächstgrößere zu ihrer Kachel; feste Stufen halten
/// die Zahl der Dateien klein.
pub const WIDTHS: [u32; 5] = [300, 500, 800, 1280, 1920];
/// Diese Stufen erzeugt die Hintergrundaufgabe vorab für alle Plakate (Kacheln am Handy,
/// im Browser und auf dem iPad); alles andere entsteht beim ersten Abruf.
pub const POSTER_AHEAD: [u32; 2] = [300, 500];
/// Qualität der JPEG-Dateien: kaum vom Original zu unterscheiden, ein Bruchteil der Größe
const QUALITY: u8 = 82;

/// Höchstens so viele Bilder gleichzeitig verkleinern, damit die NAS für Wiedergabe und
/// Umwandlung frei bleibt
static WORKERS: LazyLock<Semaphore> = LazyLock::new(|| Semaphore::new(2));

fn dir(state: &AppState, kind: &str) -> PathBuf {
    state.cfg.data_dir.join("thumbs").join(kind)
}

/// Die gewünschte Breite aus `?w=…`, wenn sie eine der Stufen ist
pub fn width(query: Option<&str>) -> Option<u32> {
    query?
        .split('&')
        .find_map(|pair| pair.strip_prefix("w="))
        .and_then(|w| w.parse().ok())
        .filter(|w| WIDTHS.contains(w))
}

/// Kennung des Originals: Ändert es sich (neues Cover, ausgetauschte Datei), passt der
/// Name der verkleinerten Fassung nicht mehr, und sie entsteht neu.
async fn tag(source: &Path) -> Option<String> {
    let meta = tokio::fs::metadata(source).await.ok()?;
    let mtime = meta
        .modified()
        .ok()?
        .duration_since(std::time::UNIX_EPOCH)
        .ok()?
        .as_secs();
    let hash = Sha256::digest(format!("{}|{mtime}|{}", source.display(), meta.len()));
    Some(hash[..6].iter().map(|b| format!("{b:02x}")).collect())
}

/// Liefert den Pfad der verkleinerten Fassung und erzeugt sie, wenn sie fehlt. `None`: Das
/// Original ist nicht lesbar; dann liefert der Aufrufer das Original selbst.
/// `kind` steht für die Art des Bilds (`poster`, `backdrop`, `thumb`, `season`), `id` für
/// den Titel, die Folge oder die Staffel; beide kommen nie aus der Anfrage.
pub async fn ensure(
    state: &AppState,
    kind: &'static str,
    id: i64,
    source: &Path,
    width: u32,
) -> Option<PathBuf> {
    ensure_all(state, kind, id, source, &[width]).await?.pop()
}

/// Wie [`ensure`] für mehrere Breiten; das Original wird dafür nur einmal entpackt.
pub async fn ensure_all(
    state: &AppState,
    kind: &'static str,
    id: i64,
    source: &Path,
    widths: &[u32],
) -> Option<Vec<PathBuf>> {
    let tag = tag(source).await?;
    let dir = dir(state, kind);
    let files: Vec<PathBuf> = widths
        .iter()
        .map(|w| dir.join(format!("{id}-{w}-{tag}.jpg")))
        .collect();
    let missing = async || {
        let mut out = Vec::new();
        for (w, file) in widths.iter().zip(&files) {
            if !tokio::fs::try_exists(file).await.unwrap_or(false) {
                out.push(*w);
            }
        }
        out
    };
    if missing().await.is_empty() {
        return Some(files);
    }
    let _permit = WORKERS.acquire().await.ok()?;
    // Ein zweiter Abruf kann sie inzwischen erzeugt haben
    let todo = missing().await;
    if todo.is_empty() {
        return Some(files);
    }
    let source = source.to_path_buf();
    let jpegs = tokio::task::spawn_blocking(move || shrink(&source, &todo))
        .await
        .ok()??;
    tokio::fs::create_dir_all(&dir).await.ok()?;
    for (w, jpeg) in jpegs {
        // Erst unter anderem Namen schreiben: Ein halb geschriebenes Bild wird nie ausgeliefert
        // Zufälliger Name: Zwei gleichzeitige Abrufe schreiben nie in dieselbe Datei
        let part = dir.join(format!("{id}-{w}-{tag}-{:08x}.part", rand::random::<u32>()));
        tokio::fs::write(&part, jpeg).await.ok()?;
        tokio::fs::rename(&part, dir.join(format!("{id}-{w}-{tag}.jpg")))
            .await
            .ok()?;
    }
    forget_others(&dir, id, &tag).await;
    Some(files)
}

/// Entpackt das Original einmal und verkleinert es auf jede Breite, nie größer als es ist
fn shrink(source: &Path, widths: &[u32]) -> Option<Vec<(u32, Vec<u8>)>> {
    let mut reader = image::ImageReader::open(source)
        .ok()?
        .with_guessed_format()
        .ok()?;
    // Ein präpariertes Bild darf den Server nicht um Arbeitsspeicher bringen
    let mut limits = image::Limits::default();
    limits.max_alloc = Some(256 * 1024 * 1024);
    reader.limits(limits);
    let img = reader.decode().ok()?;
    widths
        .iter()
        .map(|&width| {
            let small = if img.width() > width {
                img.resize(width, u32::MAX, FilterType::Triangle)
            } else {
                img.clone()
            };
            let mut out = Vec::new();
            image::codecs::jpeg::JpegEncoder::new_with_quality(&mut out, QUALITY)
                .encode_image(&small.to_rgb8())
                .ok()?;
            Some((width, out))
        })
        .collect()
}

/// Entfernt die Fassungen eines älteren Originals desselben Bilds
async fn forget_others(dir: &Path, id: i64, tag: &str) {
    let Ok(mut entries) = tokio::fs::read_dir(dir).await else {
        return;
    };
    let prefix = format!("{id}-");
    let current = format!("-{tag}.jpg");
    while let Ok(Some(entry)) = entries.next_entry().await {
        let name = entry.file_name();
        let name = name.to_string_lossy();
        // Zwischendateien gehören einem Abruf, der gerade schreibt
        if name.starts_with(&prefix) && name.ends_with(".jpg") && !name.ends_with(&current) {
            let _ = tokio::fs::remove_file(entry.path()).await;
        }
    }
}

/// Entfernt die Fassungen von Titeln oder Folgen, die es nicht mehr gibt
pub async fn sweep(state: &AppState, kind: &str, known: &std::collections::HashSet<i64>) {
    let Ok(mut entries) = tokio::fs::read_dir(dir(state, kind)).await else {
        return;
    };
    while let Ok(Some(entry)) = entries.next_entry().await {
        let name = entry.file_name();
        let id = name
            .to_string_lossy()
            .split('-')
            .next()
            .and_then(|n| n.parse::<i64>().ok());
        if id.is_some_and(|id| !known.contains(&id)) {
            let _ = tokio::fs::remove_file(entry.path()).await;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_listed_widths() {
        assert_eq!(width(Some("w=300")), Some(300));
        assert_eq!(width(Some("x=1&w=1280")), Some(1280));
        assert_eq!(width(Some("w=301")), None);
        assert_eq!(width(Some("w=../1")), None);
        assert_eq!(width(None), None);
    }

    #[test]
    fn shrinks_and_never_enlarges() {
        let dir = tempfile::tempdir().unwrap();
        let big = dir.path().join("big.png");
        image::RgbImage::from_pixel(1000, 1500, image::Rgb([200, 100, 50]))
            .save(&big)
            .unwrap();
        let out = shrink(&big, &[300, 1920]).unwrap();
        let small = image::load_from_memory(&out[0].1).unwrap();
        assert_eq!((small.width(), small.height()), (300, 450));
        let same = image::load_from_memory(&out[1].1).unwrap();
        assert_eq!(same.width(), 1000);
    }
}
