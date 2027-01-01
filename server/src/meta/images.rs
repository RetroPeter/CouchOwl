//! Bilder der Quellen: laden, prüfen und im Datenordner ablegen. Geladen wird nur von den
//! Rechnern der Quellen, nie von einer beliebigen Adresse.

use crate::state::AppState;
use image::ImageFormat;
use std::path::PathBuf;

pub const MAX_BYTES: usize = 15 * 1024 * 1024;
/// Bildrechner der Quellen; die von TMDB und dem Cover Art Archive stehen zudem in den
/// Einstellungen des Servers
const HOSTS: [&str; 7] = [
    "artworks.thetvdb.com",
    "m.media-amazon.com",
    "image.tmdb.org",
    "assets.fanart.tv",
    "r2.theaudiodb.com",
    "www.theaudiodb.com",
    "coverartarchive.org",
];
/// Das Cover Art Archive leitet zu seinem Speicher bei archive.org weiter
const REDIRECT_DOMAIN: &str = "archive.org";
/// So oft folgt das Laden einer Weiterleitung
const MAX_REDIRECTS: usize = 4;

pub fn dir(state: &AppState) -> PathBuf {
    state.cfg.data_dir.join("images")
}

/// Nur Buchstaben, Ziffern, Bindestrich und ein Punkt vor der Endung: kein Weg hinaus
pub fn valid_name(name: &str) -> bool {
    !name.is_empty()
        && name.len() <= 80
        && !name.starts_with('.')
        && !name.contains("..")
        && name
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'.')
}

/// Name für das Bild eines Menschen, aus der Adresse des Bilds: Derselbe Mensch in
/// mehreren Titeln bekommt so ein Bild für alle. Nur Ziffern und a–f, damit der Name
/// immer als Dateiname gilt.
pub fn person_stem(url: &str) -> String {
    use sha2::{Digest, Sha256};
    let hash = Sha256::digest(url.as_bytes());
    let hex: String = hash[..12].iter().map(|b| format!("{b:02x}")).collect();
    format!("p-{hex}")
}

pub fn allowed(state: &AppState, url: &str) -> bool {
    if [&state.cfg.tmdb_image_url, &state.cfg.caa_url]
        .iter()
        .any(|base| url.starts_with(&format!("{base}/")))
    {
        return true;
    }
    reqwest::Url::parse(url).is_ok_and(|u| {
        u.scheme() == "https" && u.host_str().is_some_and(|host| HOSTS.contains(&host))
    })
}

/// Ziel einer Weiterleitung: nur zu archive.org, nur über https
fn redirect_allowed(url: &reqwest::Url) -> bool {
    url.scheme() == "https"
        && url.host_str().is_some_and(|host| {
            host == REDIRECT_DOMAIN || host.ends_with(&format!(".{REDIRECT_DOMAIN}"))
        })
}

/// Lädt ein Bild. `None`: Adresse nicht erlaubt, nicht erreichbar, zu groß oder kein Bild.
pub async fn fetch(state: &AppState, url: &str) -> Option<(Vec<u8>, ImageFormat)> {
    if !allowed(state, url) {
        return None;
    }
    let mut response = state.http.get(url).send().await.ok()?;
    // Der Server folgt Weiterleitungen sonst nie; hier nur den erlaubten, und selbst
    for _ in 0..MAX_REDIRECTS {
        if !response.status().is_redirection() {
            break;
        }
        let next = response
            .headers()
            .get(reqwest::header::LOCATION)?
            .to_str()
            .ok()
            .and_then(|l| response.url().join(l).ok())
            .filter(redirect_allowed)?;
        response = state.http.get(next).send().await.ok()?;
    }
    if !response.status().is_success()
        || response
            .content_length()
            .is_some_and(|n| n > MAX_BYTES as u64)
    {
        return None;
    }
    let mut bytes = Vec::new();
    while let Some(chunk) = response.chunk().await.ok()? {
        if bytes.len() + chunk.len() > MAX_BYTES {
            return None;
        }
        bytes.extend_from_slice(&chunk);
    }
    let format = image::guess_format(&bytes).ok()?;
    matches!(
        format,
        ImageFormat::Jpeg | ImageFormat::Png | ImageFormat::WebP
    )
    .then_some((bytes, format))
}

pub fn content_type(format: ImageFormat) -> &'static str {
    match format {
        ImageFormat::Png => "image/png",
        ImageFormat::WebP => "image/webp",
        _ => "image/jpeg",
    }
}

/// Lädt ein Bild und legt es als `<stem>.<Endung>` ab; liefert den Dateinamen.
pub async fn store(state: &AppState, url: &str, stem: &str) -> Option<String> {
    let (bytes, format) = fetch(state, url).await?;
    save(state, bytes, format, stem).await
}

/// Prüft hochgeladene Daten: ein Bild in einem der drei Formate, nicht riesig.
pub fn checked(bytes: &[u8]) -> Option<ImageFormat> {
    let format = image::guess_format(bytes).ok()?;
    if !matches!(
        format,
        ImageFormat::Jpeg | ImageFormat::Png | ImageFormat::WebP
    ) {
        return None;
    }
    let (width, height) = image::ImageReader::with_format(std::io::Cursor::new(bytes), format)
        .into_dimensions()
        .ok()?;
    (width <= 12_000 && height <= 12_000).then_some(format)
}

/// Legt ein geprüftes Bild als `<stem>.<Endung>` ab; liefert den Dateinamen.
pub async fn save(
    state: &AppState,
    bytes: Vec<u8>,
    format: ImageFormat,
    stem: &str,
) -> Option<String> {
    let name = format!(
        "{stem}.{}",
        match format {
            ImageFormat::Png => "png",
            ImageFormat::WebP => "webp",
            _ => "jpg",
        }
    );
    let dir = dir(state);
    tokio::fs::create_dir_all(&dir).await.ok()?;
    // Erst daneben schreiben, dann umbenennen: nie ein halbes Bild
    let temp = dir.join(format!("{name}.tmp"));
    tokio::fs::write(&temp, bytes).await.ok()?;
    tokio::fs::rename(&temp, dir.join(&name)).await.ok()?;
    Some(name)
}

/// Löscht abgelegte Bilder, auf die nichts mehr verweist: Der Titel ist verschwunden oder
/// das Bild wurde ersetzt. Frische Dateien bleiben, sie können zu einem Abgleich gehören,
/// der seine Zeile noch nicht geschrieben hat.
pub async fn sweep(state: &AppState) -> sqlx::Result<usize> {
    const FRESH: std::time::Duration = std::time::Duration::from_secs(3600);
    let used: std::collections::HashSet<String> = sqlx::query_scalar(
        "SELECT poster_dl FROM titles WHERE poster_dl IS NOT NULL
         UNION SELECT backdrop_dl FROM titles WHERE backdrop_dl IS NOT NULL
         UNION SELECT textless_dl FROM titles WHERE textless_dl IS NOT NULL
         UNION SELECT logo_dl FROM titles WHERE logo_dl IS NOT NULL
         UNION SELECT thumb_dl FROM episodes WHERE thumb_dl IS NOT NULL
         UNION SELECT image_dl FROM people WHERE image_dl IS NOT NULL
         UNION SELECT cover_dl FROM season_art WHERE cover_dl IS NOT NULL
         UNION SELECT cover_dl FROM albums WHERE cover_dl IS NOT NULL
         UNION SELECT cover_web FROM albums WHERE cover_web IS NOT NULL
         UNION SELECT photo_dl FROM artists WHERE photo_dl IS NOT NULL
         UNION SELECT backdrop_dl FROM artists WHERE backdrop_dl IS NOT NULL
         UNION SELECT logo_dl FROM artists WHERE logo_dl IS NOT NULL",
    )
    .fetch_all(&state.db)
    .await?
    .into_iter()
    .collect();
    let Ok(mut entries) = tokio::fs::read_dir(dir(state)).await else {
        return Ok(0);
    };
    let mut removed = 0;
    while let Ok(Some(entry)) = entries.next_entry().await {
        let name = entry.file_name().to_string_lossy().into_owned();
        let old = entry
            .metadata()
            .await
            .ok()
            .filter(std::fs::Metadata::is_file)
            .and_then(|m| m.modified().ok()?.elapsed().ok())
            .is_some_and(|age| age > FRESH);
        if old && !used.contains(&name) && tokio::fs::remove_file(entry.path()).await.is_ok() {
            removed += 1;
        }
    }
    Ok(removed)
}

#[cfg(test)]
mod tests {
    #[test]
    fn only_archive_org_redirects() {
        for (url, ok) in [
            ("https://archive.org/download/x/y.jpg", true),
            ("https://ia800.us.archive.org/1/items/x/y.jpg", true),
            ("http://archive.org/x.jpg", false),
            ("https://evilarchive.org/x.jpg", false),
            ("https://archive.org.evil.com/x.jpg", false),
        ] {
            let url = reqwest::Url::parse(url).unwrap();
            assert_eq!(super::redirect_allowed(&url), ok, "{url}");
        }
    }

    #[test]
    fn names() {
        assert!(super::valid_name("t12-poster.jpg"));
        // Jeder Name für das Bild eines Menschen ist ein gültiger Dateiname
        for i in 0..500 {
            let name = format!("{}.jpg", super::person_stem(&format!("https://x/{i}.jpg")));
            assert!(super::valid_name(&name), "{name}");
        }
        for bad in [
            "",
            "../server.db",
            ".versteckt",
            "a/b.jpg",
            "a\\b.jpg",
            "ä.jpg",
        ] {
            assert!(!super::valid_name(bad), "{bad}");
        }
    }
}
