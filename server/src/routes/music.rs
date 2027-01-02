//! Musik für die App: Alben, Künstler, Stücke und ihre Dateien.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::routes::playback::{self, Target};
use crate::routes::titles::serve;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, Query, Request, State};
use axum::response::Response;
use serde::{Deserialize, Serialize};

#[derive(Serialize, sqlx::FromRow)]
pub struct Album {
    id: i64,
    name: String,
    artist: String,
    year: Option<i64>,
    has_cover: bool,
    tracks: i64,
    /// Seit wann der Server das Album kennt, für „Neu in der Sammlung“
    added_at: i64,
}

/// Was aus dem Netz übernommen wurde, geht vor dem aus den Dateien
const ALBUM: &str = "SELECT a.id, COALESCE(a.name_web, a.name) AS name,
    COALESCE(a.artist_web, a.artist) AS artist, COALESCE(a.year_web, a.year) AS year,
    (a.cover IS NOT NULL OR a.cover_dl IS NOT NULL OR a.cover_web IS NOT NULL) AS has_cover,
    (SELECT COUNT(*) FROM tracks t WHERE t.album_id = a.id) AS tracks, a.added_at
    FROM albums a";
/// Bibliothek und Cover eines Albums: aus dem Netz, sonst im Ordner, sonst aus dem Stück
pub const COVER: &str = "SELECT l.path,
    CASE WHEN a.cover_web IS NULL THEN a.cover END, COALESCE(a.cover_web, a.cover_dl)
    FROM albums a JOIN libraries l ON l.id = a.library_id";
/// Dasselbe mit der Nummer des Albums vorn, für die Vorschaubilder
pub const COVER_WITH_ID: &str = "SELECT a.id, l.path,
    CASE WHEN a.cover_web IS NULL THEN a.cover END, COALESCE(a.cover_web, a.cover_dl)
    FROM albums a JOIN libraries l ON l.id = a.library_id";

pub async fn albums(
    State(state): State<AppState>,
    user: CurrentUser,
) -> ApiResult<Json<Vec<Album>>> {
    Ok(Json(
        sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "{ALBUM} WHERE {} ORDER BY artist COLLATE NOCASE, year, name COLLATE NOCASE",
            user.sees_library("a.library_id")
        )))
        .fetch_all(&state.db)
        .await?,
    ))
}

#[derive(Serialize, sqlx::FromRow)]
pub struct Track {
    id: i64,
    title: String,
    artist: String,
    disc_no: i64,
    track_no: Option<i64>,
    duration_s: Option<f64>,
    codec: Option<String>,
    track_gain: Option<f64>,
    album_gain: Option<f64>,
}

#[derive(Serialize)]
pub struct AlbumDetail {
    #[serde(flatten)]
    album: Album,
    genre: Option<String>,
    label: Option<String>,
    /// Nummer bei MusicBrainz (aus den Tags oder vom Abgleich)
    mbid: Option<String>,
    matched_at: Option<i64>,
    /// Wo das Album liegt, ab der Bibliothek (nur für den Verwalter)
    #[serde(skip_serializing_if = "Option::is_none")]
    folder: Option<String>,
    tracks_list: Vec<Track>,
}

pub async fn album(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
) -> ApiResult<Json<AlbumDetail>> {
    let album: Album = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "{ALBUM} WHERE a.id = ? AND {}",
        user.sees_library("a.library_id")
    )))
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or(ApiError::not_found("not_found"))?;
    let tracks_list = sqlx::query_as(
        "SELECT id, title, artist, disc_no, track_no, duration_s, codec, track_gain, album_gain
         FROM tracks
         WHERE album_id = ? ORDER BY disc_no, track_no IS NULL, track_no, path",
    )
    .bind(id)
    .fetch_all(&state.db)
    .await?;
    #[derive(sqlx::FromRow)]
    struct More {
        genre: Option<String>,
        label: Option<String>,
        mbid: Option<String>,
        matched_at: Option<i64>,
        first: Option<String>,
    }
    let More {
        genre,
        label,
        mbid,
        matched_at,
        first,
    } = sqlx::query_as(
        "SELECT genre, label, mbid, matched_at,
                (SELECT MIN(path) FROM tracks WHERE album_id = albums.id) AS first
         FROM albums WHERE id = ?",
    )
    .bind(id)
    .fetch_one(&state.db)
    .await?;
    let folder = first.filter(|_| user.is_admin).map(|p| {
        p.rsplit_once('/')
            .map_or(String::new(), |(dir, _)| dir.to_owned())
    });
    Ok(Json(AlbumDetail {
        album,
        genre,
        label,
        mbid,
        matched_at,
        folder,
        tracks_list,
    }))
}

pub async fn cover(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    let found: Option<(String, Option<String>, Option<String>)> =
        sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "{COVER} WHERE a.id = ? AND {}",
            user.sees_library("a.library_id")
        )))
        .bind(id)
        .fetch_optional(&state.db)
        .await?;
    // Das Bild im Ordner, sonst das aus dem Netz oder aus den Tags; mit `?w=…` verkleinert.
    // In voller Größe ließen hunderte Cover die App auf dem iPad abstürzen.
    super::titles::local_or_stored(&state, found, req, Some(("album", id))).await
}

/// Größte `.lrc`-Datei, die der Server liest
const MAX_LRC: u64 = 256 * 1024;

#[derive(Serialize)]
pub struct Lyrics {
    /// `null`: keiner gefunden
    text: Option<String>,
    /// Mit Zeitmarken „[01:23.45]“ je Zeile
    synced: bool,
    /// `file` (`.lrc` daneben), `tags` oder `lrclib`; ohne Text `null`
    source: Option<&'static str>,
}

/// Liedtext eines Stücks: aus einer `.lrc`-Datei gleichen Namens daneben, sonst aus den
/// Tags, sonst von LRCLIB.
pub async fn lyrics(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(id): Path<i64>,
) -> ApiResult<Json<Lyrics>> {
    type Row = (String, String, String, String, String, Option<f64>);
    let (library, path, title, artist, album, duration_s): Row =
        sqlx::query_as(sqlx::AssertSqlSafe(format!(
            "SELECT l.path, t.path, t.title, t.artist, COALESCE(a.name_web, a.name), t.duration_s
             FROM tracks t JOIN libraries l ON l.id = t.library_id
             JOIN albums a ON a.id = t.album_id
             WHERE t.id = ? AND {}",
            user.sees_library("t.library_id")
        )))
        .bind(id)
        .fetch_optional(&state.db)
        .await?
        .ok_or(ApiError::not_found("not_found"))?;
    let file = state.cfg.media_dir.join(library).join(path);
    let lrc = file.with_extension("lrc");
    let from_file = match tokio::fs::metadata(&lrc).await {
        Ok(m) if m.is_file() && m.len() <= MAX_LRC => tokio::fs::read_to_string(&lrc)
            .await
            .ok()
            .filter(|t| !t.trim().is_empty()),
        _ => None,
    };
    let (mut text, mut source) = match from_file {
        Some(text) => (Some(text), Some("file")),
        None => {
            let tags = crate::probe::lyrics(&file).await;
            let source = tags.as_ref().map(|_| "tags");
            (tags, source)
        }
    };
    if text.is_none() && crate::meta::Keys::load(&state.db).await?.lrclib() {
        // Nicht erreichbar oder nichts gefunden: dann eben kein Text
        if let Ok(found) =
            crate::meta::lrclib::find(&state, &artist, &title, &album, duration_s).await
        {
            text = Some(found.text);
            source = Some("lrclib");
        }
    }
    // Zeitmarken stehen am Zeilenanfang: „[mm:ss“
    let synced = text.as_deref().is_some_and(|t| {
        t.lines().any(|l| {
            let b = l.trim_start().as_bytes();
            b.len() > 3
                && b[0] == b'['
                && b[1].is_ascii_digit()
                && b[2].is_ascii_digit()
                && b[3] == b':'
        })
    });
    Ok(Json(Lyrics {
        text,
        synced,
        source,
    }))
}

#[derive(Deserialize)]
pub struct ArtistQuery {
    name: String,
}

#[derive(Deserialize)]
pub struct ArtistImageQuery {
    name: String,
    kind: ArtistImage,
}

#[derive(Deserialize, Clone, Copy)]
#[serde(rename_all = "lowercase")]
pub enum ArtistImage {
    Photo,
    Backdrop,
    Logo,
}

#[derive(Serialize, sqlx::FromRow)]
pub struct ArtistInfo {
    country: Option<String>,
    genre: Option<String>,
    formed: Option<i64>,
    bio: Option<String>,
    /// „TheAudioDB · fanart.tv“
    bio_source: Option<String>,
    has_photo: bool,
    has_backdrop: bool,
    has_logo: bool,
}

#[derive(Serialize)]
pub struct Artist {
    name: String,
    /// `null`: noch nichts aus dem Netz
    info: Option<ArtistInfo>,
    albums: Vec<Album>,
}

fn artist_name(name: &str) -> ApiResult<&str> {
    let name = name.trim();
    if name.is_empty() || name.chars().count() > 300 {
        return Err(ApiError::bad_request("invalid_name"));
    }
    Ok(name)
}

/// Schlüssel eines Künstlernamens: ohne Groß/Klein, Leerzeichen und Satzzeichen. So sind
/// „a-ha“, „A-Ha“ und „A - HA“ ein Künstler. Die App fasst die Liste genauso zusammen.
pub fn artist_key(name: &str) -> String {
    let key: String = name
        .chars()
        .filter(|c| c.is_alphanumeric())
        .flat_map(char::to_lowercase)
        .collect();
    // Nur Zeichen wie „?“: dann zählt der Name selbst
    if key.is_empty() {
        name.trim().to_lowercase()
    } else {
        key
    }
}

/// Die Alben eines Künstlers, wie die App ihn nennt, in allen Schreibweisen
async fn artist_albums(state: &AppState, user: &CurrentUser, name: &str) -> ApiResult<Vec<Album>> {
    let albums: Vec<Album> = sqlx::query_as(sqlx::AssertSqlSafe(format!(
        "{ALBUM} WHERE {} ORDER BY year DESC, name COLLATE NOCASE",
        user.sees_library("a.library_id")
    )))
    .fetch_all(&state.db)
    .await?;
    let key = artist_key(name);
    Ok(albums
        .into_iter()
        .filter(|a| artist_key(&a.artist) == key)
        .collect())
}

/// Angaben zum Künstler stehen unter einer der Schreibweisen seiner Alben
async fn artist_row<T>(
    state: &AppState,
    name: &str,
    albums: &[Album],
    sql: &str,
) -> ApiResult<Option<T>>
where
    T: for<'r> sqlx::FromRow<'r, sqlx::sqlite::SqliteRow> + Send + Unpin,
{
    let mut names = vec![name];
    for a in albums {
        if !names.contains(&a.artist.as_str()) {
            names.push(&a.artist);
        }
    }
    for candidate in names {
        let found = sqlx::query_as(sqlx::AssertSqlSafe(sql.to_owned()))
            .bind(candidate)
            .fetch_optional(&state.db)
            .await?;
        if found.is_some() {
            return Ok(found);
        }
    }
    Ok(None)
}

/// Die häufigste Schreibweise unter den Alben
fn usual_name(albums: &[Album]) -> String {
    let mut counts: Vec<(&str, usize)> = Vec::new();
    for a in albums {
        match counts.iter_mut().find(|(n, _)| *n == a.artist) {
            Some((_, c)) => *c += 1,
            None => counts.push((&a.artist, 1)),
        }
    }
    counts
        .into_iter()
        .max_by_key(|&(_, c)| c)
        .map(|(n, _)| n.to_owned())
        .unwrap_or_default()
}

/// Seite eines Künstlers: Foto, Biografie und seine Alben. Ohne sichtbares Album gibt es
/// ihn nicht.
pub async fn artist(
    State(state): State<AppState>,
    user: CurrentUser,
    Query(q): Query<ArtistQuery>,
) -> ApiResult<Json<Artist>> {
    let name = artist_name(&q.name)?;
    let albums = artist_albums(&state, &user, name).await?;
    if albums.is_empty() {
        return Err(ApiError::not_found("not_found"));
    }
    let info = artist_row(
        &state,
        name,
        &albums,
        "SELECT country, genre, formed, bio, bio_source, photo_dl IS NOT NULL AS has_photo,
                backdrop_dl IS NOT NULL AS has_backdrop, logo_dl IS NOT NULL AS has_logo
         FROM artists WHERE name = ?",
    )
    .await?;
    Ok(Json(Artist {
        name: usual_name(&albums),
        info,
        albums,
    }))
}

pub async fn artist_image(
    State(state): State<AppState>,
    user: CurrentUser,
    Query(q): Query<ArtistImageQuery>,
    req: Request,
) -> ApiResult<Response> {
    let name = artist_name(&q.name)?;
    let albums = artist_albums(&state, &user, name).await?;
    if albums.is_empty() {
        return Err(ApiError::not_found("not_found"));
    }
    // Der Spaltenname stammt aus dieser festen Liste
    let column = match q.kind {
        ArtistImage::Photo => "photo_dl",
        ArtistImage::Backdrop => "backdrop_dl",
        ArtistImage::Logo => "logo_dl",
    };
    let stored: Option<(String,)> = artist_row(
        &state,
        name,
        &albums,
        &format!("SELECT {column} FROM artists WHERE name = ? AND {column} IS NOT NULL"),
    )
    .await?;
    let (stored,) = stored.ok_or(ApiError::not_found("not_found"))?;
    super::metadata::serve_stored(&state, &stored, req, "private, no-cache").await
}

/// Das Stück selbst, unverändert. Zugang mit Anmeldung oder Karte, wie bei Filmen.
pub async fn stream(
    State(state): State<AppState>,
    Path(id): Path<i64>,
    req: Request,
) -> ApiResult<Response> {
    let (mut parts, body) = req.into_parts();
    playback::authorize(&state, &mut parts, Target::Track(id)).await?;
    let found = sqlx::query_as(
        "SELECT l.path, t.path FROM tracks t JOIN libraries l ON l.id = t.library_id
         WHERE t.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?;
    serve(&state, found, Request::from_parts(parts, body), "no-store").await
}

#[cfg(test)]
mod tests {
    use super::artist_key;

    #[test]
    fn spellings_of_one_artist_share_a_key() {
        for name in ["a-ha", "A-ha", "A-Ha", "A-HA", "A - HA"] {
            assert_eq!(artist_key(name), "aha", "{name}");
        }
        assert_eq!(artist_key("Beyoncé"), artist_key("BEYONCÉ"));
        assert_ne!(artist_key("50 Cent"), artist_key("50 Cent & G Unit"));
        assert_eq!(artist_key(" ? "), "?");
    }
}
