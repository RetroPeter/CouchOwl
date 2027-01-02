//! Metadaten-Quellen, Abgleich mit dem Netz, Bearbeiten von Hand und die eigene
//! Metadaten-Datei.

use crate::auth::{Admin, CurrentUser};
use crate::error::{ApiError, ApiResult};
use crate::meta::apply::{self, FIELDS};
use crate::meta::{self, Candidate, Details, EpisodeMeta, Keys, Kind, SourceError, images};
use crate::state::AppState;
use crate::{scan, sidecar};
use axum::Json;
use axum::extract::{Path, Query, Request, State};
use axum::http::{HeaderValue, StatusCode, header};
use axum::response::{IntoResponse, Response};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::HashSet;
use tower::ServiceExt;
use tower_http::services::ServeFile;

const MAX_KEY_LEN: usize = 400;

/// Was die App über die Schlüssel erfährt: nur, ob sie da sind.
#[derive(Serialize)]
pub struct Sources {
    tmdb_key_set: bool,
    omdb_key_set: bool,
    /// Eigener Schlüssel eingetragen
    tvdb_key_set: bool,
    /// Der Server bringt einen Schlüssel des Projekts mit
    tvdb_builtin: bool,
    tvdb_pin_set: bool,
    fanart_key_set: bool,
    audiodb_key_set: bool,
    /// Quellen ohne Pflichtschlüssel: eingeschaltet
    musicbrainz: bool,
    audiodb: bool,
    lrclib: bool,
    language: String,
}

fn sources(keys: &Keys) -> Sources {
    Sources {
        tmdb_key_set: keys.tmdb().is_some(),
        omdb_key_set: keys.omdb().is_some(),
        tvdb_key_set: !keys.tvdb_key.trim().is_empty(),
        tvdb_builtin: Keys::builtin_tvdb().is_some(),
        tvdb_pin_set: !keys.tvdb_pin.trim().is_empty(),
        fanart_key_set: keys.fanart().is_some(),
        audiodb_key_set: !keys.audiodb_key.trim().is_empty(),
        musicbrainz: keys.musicbrainz(),
        audiodb: !keys.audiodb_off,
        lrclib: keys.lrclib(),
        language: keys.code().into(),
    }
}

pub async fn get_sources(State(state): State<AppState>, _: Admin) -> ApiResult<Json<Sources>> {
    Ok(Json(sources(&Keys::load(&state.db).await?)))
}

/// Fehlt ein Feld, bleibt der Wert; ein leerer Text löscht ihn.
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SourcesInput {
    tmdb_key: Option<String>,
    omdb_key: Option<String>,
    tvdb_key: Option<String>,
    tvdb_pin: Option<String>,
    fanart_key: Option<String>,
    audiodb_key: Option<String>,
    musicbrainz: Option<bool>,
    audiodb: Option<bool>,
    lrclib: Option<bool>,
    language: Option<String>,
}

pub async fn put_sources(
    State(state): State<AppState>,
    _: Admin,
    Json(new): Json<SourcesInput>,
) -> ApiResult<Json<Sources>> {
    let mut keys = Keys::load(&state.db).await?;
    for (target, value) in [
        (&mut keys.tmdb_key, new.tmdb_key),
        (&mut keys.omdb_key, new.omdb_key),
        (&mut keys.tvdb_key, new.tvdb_key),
        (&mut keys.tvdb_pin, new.tvdb_pin),
        (&mut keys.fanart_key, new.fanart_key),
        (&mut keys.audiodb_key, new.audiodb_key),
    ] {
        let Some(value) = value else { continue };
        let value = value.trim();
        if value.len() > MAX_KEY_LEN || value.chars().any(char::is_control) {
            return Err(ApiError::bad_request("invalid_setting"));
        }
        *target = value.to_owned();
    }
    for (target, on) in [
        (&mut keys.musicbrainz_off, new.musicbrainz),
        (&mut keys.audiodb_off, new.audiodb),
        (&mut keys.lrclib_off, new.lrclib),
    ] {
        if let Some(on) = on {
            *target = !on;
        }
    }
    if let Some(language) = new.language {
        if !meta::LANGUAGES.iter().any(|l| l.0 == language) {
            return Err(ApiError::bad_request("invalid_setting"));
        }
        keys.language = language;
    }
    keys.save(&state.db).await?;
    // Ein neuer Schlüssel braucht eine neue Anmeldung bei TheTVDB
    *state.tvdb_token.lock().await = None;
    Ok(Json(sources(&keys)))
}

#[derive(Serialize)]
pub struct SourceState {
    source: &'static str,
    /// `ok`, `not_set` oder der Code des Fehlers
    status: &'static str,
}

/// Fragt jede Quelle einmal mit ihrem Schlüssel.
pub async fn test_sources(
    State(state): State<AppState>,
    _: Admin,
) -> ApiResult<Json<Vec<SourceState>>> {
    let keys = Keys::load(&state.db).await?;
    let status = |result: meta::MetaResult<()>| match result {
        Ok(()) => "ok",
        Err(meta::MetaError::NoKey) => "not_set",
        // Die Probe fragt einen bekannten Titel; „nicht gefunden“ heißt: Schlüssel gilt
        Err(meta::MetaError::NotFound) => "ok",
        Err(e) => e.code(),
    };
    let (tmdb, tvdb, omdb, fanart, musicbrainz, audiodb, lrclib) = tokio::join!(
        meta::tmdb::search(&state, &keys, Kind::Movie, "Matrix", None),
        meta::tvdb::search(&state, &keys, "Matrix", None),
        meta::omdb::details(&state, &keys, "tt0133093"),
        meta::fanart::title_pictures(&state, &keys, Kind::Movie, "603", meta::Art::Logo),
        meta::musicbrainz::search(&state, &keys, "Abbey Road", Some("The Beatles")),
        meta::audiodb::artist(&state, &keys, "Coldplay", None),
        async {
            if keys.lrclib() {
                meta::lrclib::find(&state, "Fleetwood Mac", "The Chain", "Rumours", Some(271.0))
                    .await
                    .map(|_| ())
            } else {
                Err(meta::MetaError::NoKey)
            }
        },
    );
    Ok(Json(
        [
            ("tmdb", tmdb.map(|_| ())),
            ("tvdb", tvdb.map(|_| ())),
            ("omdb", omdb.map(|_| ())),
            ("fanart", fanart.map(|_| ())),
            ("musicbrainz", musicbrainz.map(|_| ())),
            ("audiodb", audiodb.map(|_| ())),
            ("lrclib", lrclib),
        ]
        .into_iter()
        .map(|(source, result)| SourceState {
            source,
            status: status(result),
        })
        .collect(),
    ))
}

async fn kind_of(state: &AppState, title: i64) -> ApiResult<(Kind, String, Option<i64>)> {
    let (kind, name, year): (String, String, Option<i64>) =
        sqlx::query_as("SELECT kind, title, year FROM titles WHERE id = ?")
            .bind(title)
            .fetch_optional(&state.db)
            .await?
            .ok_or(ApiError::not_found("not_found"))?;
    Ok((Kind::of(&kind), name, year))
}

#[derive(Deserialize)]
pub struct MatchQuery {
    /// Ohne Angabe: Titel und Jahr, wie der Server sie kennt
    q: Option<String>,
    year: Option<i64>,
}

#[derive(Serialize)]
pub struct MatchResults {
    query: String,
    candidates: Vec<Candidate>,
    /// Quellen, die gerade nicht antworten oder den Schlüssel ablehnen
    errors: Vec<SourceError>,
    /// Ohne einen einzigen Schlüssel gibt es nichts zu suchen
    any_source: bool,
}

pub async fn match_search(
    State(state): State<AppState>,
    _: Admin,
    Path(title): Path<i64>,
    Query(q): Query<MatchQuery>,
) -> ApiResult<Json<MatchResults>> {
    let (kind, name, known_year) = kind_of(&state, title).await?;
    let keys = Keys::load(&state.db).await?;
    let typed = q.q.as_deref().map(str::trim).filter(|q| !q.is_empty());
    if typed.is_some_and(|q| q.chars().count() > 200) {
        return Err(ApiError::bad_request("invalid_query"));
    }
    // „(Jahr)“ am Ende gehört nicht in die Suche, ob gespeichert oder getippt. Ein getipptes
    // Jahr geht dem mitgeschickten vor; beim gespeicherten Titel gilt das bekannte.
    let (query, year) = match typed {
        Some(text) => {
            let (query, typed_year) = meta::auto::split_year(text);
            (query, typed_year.or(q.year))
        }
        None => {
            let (query, title_year) = meta::auto::split_year(&name);
            (query, known_year.or(title_year))
        }
    };
    let (candidates, errors) = meta::search_wide(&state, &keys, kind, &query, year).await;
    Ok(Json(MatchResults {
        query,
        candidates,
        errors,
        any_source: keys.tmdb().is_some() || keys.tvdb().is_some() || keys.omdb().is_some(),
    }))
}

#[derive(Serialize)]
pub struct Preview {
    #[serde(flatten)]
    details: Details,
    /// So viele Folgen der Serie kennt die Quelle mit Namen
    episodes: usize,
}

async fn load_remote(
    state: &AppState,
    title: i64,
    source: &str,
    id: &str,
) -> ApiResult<(Details, Vec<EpisodeMeta>)> {
    let (kind, _, _) = kind_of(state, title).await?;
    let keys = Keys::load(&state.db).await?;
    let details = meta::details(state, &keys, kind, source, id).await?;
    let episodes = if kind == Kind::Show {
        let seasons: Vec<i64> = sqlx::query_scalar(
            "SELECT DISTINCT season FROM episodes WHERE title_id = ? ORDER BY season",
        )
        .bind(title)
        .fetch_all(&state.db)
        .await?;
        // Die Folgen sind eine Zugabe: Scheitern sie, gilt der Rest trotzdem
        meta::episodes(state, &keys, source, id, &seasons)
            .await
            .unwrap_or_default()
    } else {
        Vec::new()
    };
    Ok((details, episodes))
}

/// Was die Quelle zu einem Treffer weiß, zum Vergleich mit dem jetzigen Stand.
pub async fn match_preview(
    State(state): State<AppState>,
    _: Admin,
    Path((title, source, id)): Path<(i64, String, String)>,
) -> ApiResult<Json<Preview>> {
    let (details, episodes) = load_remote(&state, title, &source, &id).await?;
    Ok(Json(Preview {
        details,
        episodes: episodes.iter().filter(|e| e.name.is_some()).count(),
    }))
}

#[derive(Deserialize)]
pub struct MatchRequest {
    source: String,
    id: String,
    /// Nur diese Felder übernehmen; ohne Angabe alle
    fields: Option<Vec<String>>,
    /// Danach die Metadaten-Datei neben die Medien schreiben
    #[serde(default)]
    write_file: bool,
}

#[derive(Serialize)]
pub struct Written {
    /// `false`: Der Medienordner ist nicht beschreibbar
    file_written: Option<bool>,
}

pub async fn match_apply(
    State(state): State<AppState>,
    _: Admin,
    Path(title): Path<i64>,
    Json(req): Json<MatchRequest>,
) -> ApiResult<Json<Written>> {
    let fields = req
        .fields
        .map(|list| {
            if list.iter().any(|f| !FIELDS.contains(&f.as_str())) {
                return Err(ApiError::bad_request("invalid_field"));
            }
            Ok(list.into_iter().collect::<HashSet<_>>())
        })
        .transpose()?;
    let fields = fields.map(|mut f| {
        // Mit dem Cover kommen die Cover der Staffeln, wie bisher
        if f.contains("cover") {
            f.insert("seasons".to_owned());
        }
        f
    });
    let (details, episodes) = load_remote(&state, title, &req.source, &req.id).await?;
    apply::apply(
        &state,
        title,
        &details,
        &episodes,
        &apply::Options {
            fields,
            only_empty: false,
            folder_title_empty: false,
            ignore_locks: false,
        },
    )
    .await?;
    let file_written = if req.write_file {
        Some(sidecar::write(&state, title).await?)
    } else {
        None
    };
    Ok(Json(Written { file_written }))
}

pub async fn write_file(
    State(state): State<AppState>,
    _: Admin,
    Path(title): Path<i64>,
) -> ApiResult<Json<Written>> {
    Ok(Json(Written {
        file_written: Some(sidecar::write(&state, title).await?),
    }))
}

fn text_field(value: &Value, max: usize) -> ApiResult<Option<String>> {
    match value {
        Value::Null => Ok(None),
        Value::String(s) if s.chars().count() <= max => {
            Ok(Some(s.trim().to_owned()).filter(|s| !s.is_empty()))
        }
        _ => Err(ApiError::bad_request("invalid_value")),
    }
}

fn number_field(value: &Value, valid: impl Fn(i64) -> bool) -> ApiResult<Option<i64>> {
    match value {
        Value::Null => Ok(None),
        Value::Number(n) => n
            .as_i64()
            .filter(|n| valid(*n))
            .map(Some)
            .ok_or(ApiError::bad_request("invalid_value")),
        _ => Err(ApiError::bad_request("invalid_value")),
    }
}

fn list_field(value: &Value) -> ApiResult<Vec<String>> {
    let invalid = || ApiError::bad_request("invalid_value");
    let list = value.as_array().ok_or_else(invalid)?;
    if list.len() > 30 {
        return Err(invalid());
    }
    list.iter()
        .map(|v| {
            v.as_str()
                .map(str::trim)
                .filter(|s| !s.is_empty() && s.chars().count() <= 80)
                .map(str::to_owned)
                .ok_or_else(invalid)
        })
        .collect()
}

/// Ändert Angaben von Hand. Jedes geänderte Feld ist danach gesperrt, damit der nächste
/// Abgleich es nicht zurückdreht; `locked` setzt die Sperren ausdrücklich.
pub async fn edit_title(
    State(state): State<AppState>,
    _: Admin,
    Path(title): Path<i64>,
    Json(body): Json<serde_json::Map<String, Value>>,
) -> ApiResult<Json<Written>> {
    let locked: sqlx::types::Json<Vec<String>> =
        sqlx::query_scalar("SELECT locked FROM titles WHERE id = ?")
            .bind(title)
            .fetch_optional(&state.db)
            .await?
            .ok_or(ApiError::not_found("not_found"))?;
    let mut locked: Vec<String> = locked.0;
    let mut tx = state.db.begin_with("BEGIN IMMEDIATE").await?;
    let mut write_file = true;
    let mut explicit_locks = None;
    for (key, value) in &body {
        // Der Spaltenname stammt aus dieser festen Liste, nie aus der Anfrage
        let (column, bound): (&str, BoundValue) = match key.as_str() {
            "title" => (
                "title",
                BoundValue::Text(Some(
                    text_field(value, 300)?.ok_or(ApiError::bad_request("invalid_value"))?,
                )),
            ),
            "original_title" => ("original_title", BoundValue::Text(text_field(value, 300)?)),
            "sort_title" => ("sort_title", BoundValue::Text(text_field(value, 300)?)),
            "plot" => ("plot", BoundValue::Text(text_field(value, 10_000)?)),
            "tagline" => ("tagline", BoundValue::Text(text_field(value, 500)?)),
            "premiered" => ("premiered", BoundValue::Text(text_field(value, 10)?)),
            "trailer" => (
                "trailer",
                BoundValue::Text(
                    text_field(value, 500)?
                        .map(|url| {
                            url.starts_with("https://")
                                .then_some(url)
                                .ok_or(ApiError::bad_request("invalid_value"))
                        })
                        .transpose()?,
                ),
            ),
            "tmdb_id" => ("tmdb_id", BoundValue::Text(text_field(value, 20)?)),
            "imdb_id" => ("imdb_id", BoundValue::Text(text_field(value, 20)?)),
            "tvdb_id" => ("tvdb_id", BoundValue::Text(text_field(value, 20)?)),
            "year" => (
                "year",
                BoundValue::Number(number_field(value, |y| (1870..=2200).contains(&y))?),
            ),
            "age" => (
                "age",
                BoundValue::Number(number_field(value, |a| [0, 6, 12, 16, 18].contains(&a))?),
            ),
            "runtime_min" => (
                "runtime_min",
                BoundValue::Number(number_field(value, |m| (1..=3000).contains(&m))?),
            ),
            "genres" => ("genres", BoundValue::List(list_field(value)?)),
            "studios" => ("studios", BoundValue::List(list_field(value)?)),
            "locked" => {
                let list = list_field(value)?;
                if list.iter().any(|f| !FIELDS.contains(&f.as_str())) {
                    return Err(ApiError::bad_request("invalid_field"));
                }
                explicit_locks = Some(list);
                continue;
            }
            "write_file" => {
                write_file = value.as_bool().unwrap_or(true);
                continue;
            }
            _ => return Err(ApiError::bad_request("invalid_field")),
        };
        let query = sqlx::query(sqlx::AssertSqlSafe(format!(
            "UPDATE titles SET {column} = ? WHERE id = ?"
        )));
        match bound {
            BoundValue::Text(v) => query.bind(v),
            BoundValue::Number(v) => query.bind(v),
            BoundValue::List(v) => query.bind(sqlx::types::Json(v)),
        }
        .bind(title)
        .execute(&mut *tx)
        .await?;
        if FIELDS.contains(&column) && !locked.iter().any(|l| l == column) {
            locked.push(column.to_owned());
        }
    }
    sqlx::query("UPDATE titles SET locked = ? WHERE id = ?")
        .bind(sqlx::types::Json(explicit_locks.unwrap_or(locked)))
        .bind(title)
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;
    let file_written = if write_file {
        Some(sidecar::write(&state, title).await?)
    } else {
        None
    };
    Ok(Json(Written { file_written }))
}

enum BoundValue {
    Text(Option<String>),
    Number(Option<i64>),
    List(Vec<String>),
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct EpisodeInput {
    name: Option<String>,
    plot: Option<String>,
    aired: Option<String>,
}

/// Name, Beschreibung und Sendetag einer Folge; ein leerer Text löscht.
pub async fn edit_episode(
    State(state): State<AppState>,
    _: Admin,
    Path(episode): Path<i64>,
    Json(new): Json<EpisodeInput>,
) -> ApiResult<StatusCode> {
    if new.name.as_ref().is_some_and(|n| n.chars().count() > 300)
        || new
            .plot
            .as_ref()
            .is_some_and(|p| p.chars().count() > 10_000)
        || new.aired.as_ref().is_some_and(|a| a.chars().count() > 10)
    {
        return Err(ApiError::bad_request("invalid_value"));
    }
    let clean = |v: &Option<String>| v.as_deref().map(str::trim).map(str::to_owned);
    let title: Option<i64> = sqlx::query_scalar(
        "UPDATE episodes SET
           name = CASE WHEN ?1 IS NULL THEN name ELSE NULLIF(?1, '') END,
           plot = CASE WHEN ?2 IS NULL THEN plot ELSE NULLIF(?2, '') END,
           aired = CASE WHEN ?3 IS NULL THEN aired ELSE NULLIF(?3, '') END
         WHERE id = ?4 RETURNING title_id",
    )
    .bind(clean(&new.name))
    .bind(clean(&new.plot))
    .bind(clean(&new.aired))
    .bind(episode)
    .fetch_optional(&state.db)
    .await?;
    let title = title.ok_or(ApiError::not_found("not_found"))?;
    // Die Folgen stehen in der Datei der Serie; ohne Schreibrecht bleibt es bei der Datenbank
    sidecar::write(&state, title).await?;
    Ok(StatusCode::NO_CONTENT)
}

#[derive(Deserialize)]
pub struct ImageQuery {
    url: String,
}

/// Reicht ein Bild einer Quelle durch (Plakate in der Trefferliste), damit die App nichts
/// von fremden Rechnern lädt.
pub async fn remote_image(
    State(state): State<AppState>,
    _: Admin,
    Query(q): Query<ImageQuery>,
) -> ApiResult<Response> {
    let (bytes, format) = images::fetch(&state, &q.url)
        .await
        .ok_or(ApiError::not_found("not_found"))?;
    Ok((
        [
            (header::CONTENT_TYPE, images::content_type(format)),
            (header::CACHE_CONTROL, "private, max-age=86400"),
        ],
        bytes,
    )
        .into_response())
}

/// Ein aus dem Netz geladenes und abgelegtes Bild (Darsteller).
pub async fn stored_image(
    State(state): State<AppState>,
    _: CurrentUser,
    Path(name): Path<String>,
    req: Request,
) -> ApiResult<Response> {
    let missing = || ApiError::not_found("not_found");
    if !images::valid_name(&name) {
        return Err(missing());
    }
    serve_stored(&state, &name, req, "private, max-age=86400").await
}

pub async fn serve_stored(
    state: &AppState,
    name: &str,
    req: Request,
    cache: &'static str,
) -> ApiResult<Response> {
    let mut response = ServeFile::new(images::dir(state).join(name))
        .oneshot(req)
        .await
        .map_err(|_| ApiError::INTERNAL)?
        .into_response();
    // 304: Der Browser hat das Bild schon und darf es weiter zeigen; das ist kein Fehler
    if !(response.status().is_success() || response.status() == StatusCode::NOT_MODIFIED) {
        return Err(ApiError::not_found("not_found"));
    }
    response
        .headers_mut()
        .insert(header::CACHE_CONTROL, HeaderValue::from_static(cache));
    Ok(response)
}

#[derive(Serialize)]
pub struct NfoFiles {
    /// NFO-Dateien von Titeln, die schon eine eigene Metadaten-Datei haben
    files: Vec<String>,
}

/// Sucht die NFO-Dateien, die eine eigene Metadaten-Datei abgelöst hat. Die Liste entsteht
/// immer frisch von der Platte; die App schickt nie Pfade.
async fn replaced_nfo(state: &AppState) -> ApiResult<Vec<std::path::PathBuf>> {
    let libraries: Vec<(String, String)> =
        sqlx::query_as("SELECT kind, path FROM libraries WHERE kind IN ('movies', 'shows')")
            .fetch_all(&state.db)
            .await?;
    let media = state.cfg.media_dir.clone();
    tokio::task::spawn_blocking(move || {
        let mut out = Vec::new();
        for (kind, path) in libraries {
            let root = media.join(&path);
            let Ok(found) = scan::walk(&root, crate::library::kind_of(&kind)) else {
                continue;
            };
            for title in found.titles.iter().filter(|t| t.sidecar.is_some()) {
                out.extend(title.nfo.iter().map(|nfo| root.join(nfo)));
                out.extend(
                    title
                        .files
                        .iter()
                        .filter_map(|f| f.nfo.as_ref())
                        .map(|nfo| root.join(nfo)),
                );
            }
        }
        out
    })
    .await
    .map_err(|_| ApiError::INTERNAL)
}

fn shown(state: &AppState, file: &std::path::Path) -> String {
    file.strip_prefix(&state.cfg.media_dir)
        .unwrap_or(file)
        .to_string_lossy()
        .into_owned()
}

pub async fn nfo_preview(State(state): State<AppState>, _: Admin) -> ApiResult<Json<NfoFiles>> {
    Ok(Json(NfoFiles {
        files: replaced_nfo(&state)
            .await?
            .iter()
            .map(|f| shown(&state, f))
            .collect(),
    }))
}

#[derive(Serialize)]
pub struct NfoDeleted {
    deleted: usize,
    /// Dateien, die sich nicht löschen ließen (Ordner nur lesbar)
    failed: Vec<String>,
}

pub async fn nfo_delete(State(state): State<AppState>, _: Admin) -> ApiResult<Json<NfoDeleted>> {
    let mut deleted = 0;
    let mut failed = Vec::new();
    for file in replaced_nfo(&state).await? {
        match tokio::fs::remove_file(&file).await {
            Ok(()) => deleted += 1,
            Err(_) => failed.push(shown(&state, &file)),
        }
    }
    Ok(Json(NfoDeleted { deleted, failed }))
}
