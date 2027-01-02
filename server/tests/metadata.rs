//! Metadaten-Quellen, Abgleich, Bearbeiten, eigene Metadaten-Datei, Suche, Musik, Extras,
//! Aufgaben und Sicherung. Die drei Quellen sind hier ein nachgebauter Server mit Antworten
//! in der Form, die TMDB, TheTVDB und OMDb dokumentieren.

mod common;

use axum::extract::{Path as UrlPath, Query, State};
use axum::http::{HeaderMap, StatusCode};
use axum::routing::{get, post};
use axum::{Json, Router};
use common::*;
use couchowl::{config::Config, state::AppState};
use serde_json::{Value, json};
use std::collections::HashMap;
use std::path::Path;
use std::sync::{Arc, Mutex};

type Seen = Arc<Mutex<Vec<String>>>;

const MB_BLUE: &str = "11111111-2222-4333-8444-555555555555";
const MB_OTHER: &str = "66666666-7777-4888-8999-aaaaaaaaaaaa";
const MB_ARTIST: &str = "bbbbbbbb-cccc-4ddd-8eee-ffffffffffff";
type Params = Query<HashMap<String, String>>;
/// Mit diesem Eintrag in [`Seen`] hat OMDb wieder Kontingent
const OMDB_OPEN: &str = "omdb-offen";

fn note(seen: &Seen, what: impl Into<String>) {
    seen.lock().unwrap().push(what.into());
}

fn tmdb_key_ok(q: &HashMap<String, String>, headers: &HeaderMap) -> bool {
    q.get("api_key").is_some_and(|k| k == "tmdb-ok")
        || headers
            .get("authorization")
            .is_some_and(|v| v.to_str().unwrap().len() > 60)
}

fn png() -> Vec<u8> {
    let mut bytes = std::io::Cursor::new(Vec::new());
    image::RgbImage::from_pixel(20, 30, image::Rgb([200, 60, 30]))
        .write_to(&mut bytes, image::ImageFormat::Png)
        .unwrap();
    bytes.into_inner()
}

/// Startet die nachgebauten Quellen und liefert ihre Adresse.
async fn sources(seen: Seen) -> String {
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let base = format!("http://{}", listener.local_addr().unwrap());
    let img = format!("{base}/img");
    let movie = {
        let img = img.clone();
        move |Query(q): Params, headers: HeaderMap| {
            let img = img.clone();
            async move {
                if !tmdb_key_ok(&q, &headers) {
                    return (StatusCode::UNAUTHORIZED, Json(json!({"status_code": 7})));
                }
                assert_eq!(q["language"], "de-DE");
                let _ = img;
                (
                    StatusCode::OK,
                    Json(json!({
                        "id": 603, "title": "Matrix", "original_title": "The Matrix",
                        "overview": "Ein Hacker erfährt, dass seine Welt eine Simulation ist.",
                        "tagline": "Willkommen in der Wirklichkeit.",
                        "release_date": "1999-03-31", "runtime": 136,
                        "vote_average": 8.234, "vote_count": 26000,
                        "poster_path": "/matrix.png", "backdrop_path": "/matrix-bg.png",
                        "imdb_id": "tt0133093",
                        "genres": [{"id": 28, "name": "Action"}, {"id": 878, "name": "Science Fiction"}],
                        "production_companies": [{"id": 79, "name": "Village Roadshow Pictures"}],
                        "release_dates": {"results": [
                            {"iso_3166_1": "US", "release_dates": [{"certification": "R"}]},
                            {"iso_3166_1": "DE", "release_dates": [{"certification": ""}, {"certification": "16"}]}
                        ]},
                        "credits": {
                            "cast": [
                                {"id": 6384, "name": "Keanu Reeves", "character": "Neo", "profile_path": "/keanu.png"},
                                {"name": "Carrie-Anne Moss", "character": "Trinity", "profile_path": null}
                            ],
                            "crew": [
                                {"name": "Lana Wachowski", "job": "Director", "department": "Directing"},
                                {"name": "Lilly Wachowski", "job": "Screenplay", "department": "Writing"}
                            ]
                        },
                        "images": {"posters": [
                            {"file_path": "/matrix-de.png", "iso_639_1": "de", "vote_average": 9.0},
                            {"file_path": "/matrix-leer.png", "iso_639_1": null, "vote_average": 5.0}
                        ]},
                        "videos": {"results": [
                            {"site": "YouTube", "type": "Featurette", "key": "nein", "iso_639_1": "de"},
                            {"site": "YouTube", "type": "Trailer", "key": "vKQi3bBA1y8", "iso_639_1": "en"}
                        ]},
                        "external_ids": {"imdb_id": "tt0133093"}
                    })),
                )
            }
        }
    };
    let app = Router::new()
        .route(
            "/tmdb/search/movie",
            get({
                let seen = seen.clone();
                move |Query(q): Params, headers: HeaderMap| {
                    let seen = seen.clone();
                    async move {
                        if !tmdb_key_ok(&q, &headers) {
                            return (StatusCode::UNAUTHORIZED, Json(json!({"status_code": 7})));
                        }
                        let year = q.get("year").map_or("", String::as_str);
                        note(&seen, format!("tmdb-suche {}|{year}", q["query"]));
                        let query = q["query"].to_lowercase();
                        // Wie die echte Quelle: mit Jahr nur Filme aus diesem Jahr
                        let in_year = |y: &str| year.is_empty() || year == y;
                        let hits = if query.contains("matrix") {
                            json!([
                                {"id": 603, "title": "Matrix", "original_title": "The Matrix",
                                 "release_date": "1999-03-31", "overview": "Ein Hacker …",
                                 "poster_path": "/matrix.png"},
                                {"id": 604, "title": "Matrix Reloaded", "release_date": "2003-05-15",
                                 "poster_path": null}
                            ])
                        } else if query == "kevin allein" && in_year("1990") {
                            json!([{"id": 771, "title": "Kevin – Allein zu Haus",
                                    "original_title": "Home Alone", "release_date": "1990-11-16",
                                    "poster_path": null}])
                        } else if query == "der profi" && in_year("1981") {
                            json!([{"id": 772, "title": "Der Profi",
                                    "original_title": "Le Professionnel",
                                    "release_date": "1981-10-21", "poster_path": null}])
                        } else {
                            json!([])
                        };
                        (StatusCode::OK, Json(json!({"results": hits})))
                    }
                }
            }),
        )
        .route("/tmdb/movie/603", get(movie))
        .route(
            "/tmdb/movie/771",
            get(|| async {
                Json(json!({"id": 771, "title": "Kevin – Allein zu Haus",
                    "original_title": "Home Alone", "overview": "Kevin bleibt allein zurück.",
                    "release_date": "1990-11-16", "runtime": 103, "vote_average": 7.4,
                    "vote_count": 11000, "imdb_id": "tt0099785",
                    "credits": {"cast": [{"name": "Macaulay Culkin", "character": "Kevin"}], "crew": []},
                    "external_ids": {"imdb_id": "tt0099785"}}))
            }),
        )
        .route(
            "/tmdb/movie/771/images",
            get(|| async {
                Json(json!({"posters": [
                    {"file_path": "/kevin.png", "iso_639_1": "de", "width": 1000, "height": 1500}
                ]}))
            }),
        )
        .route(
            "/tmdb/movie/772",
            get(|| async {
                Json(json!({"id": 772, "title": "Der Profi",
                    "original_title": "Le Professionnel", "overview": "Ein Agent kehrt zurück.",
                    "release_date": "1981-10-21", "runtime": 108, "vote_average": 7.1,
                    "vote_count": 400, "imdb_id": "tt0082949",
                    "credits": {"cast": [{"name": "Jean-Paul Belmondo", "character": "Joss"}], "crew": []},
                    "external_ids": {"imdb_id": "tt0082949"}}))
            }),
        )
        .route(
            "/tmdb/person/6384",
            get({
                let seen = seen.clone();
                move |Query(q): Params| {
                    let seen = seen.clone();
                    async move {
                        note(&seen, format!("tmdb-person {}", q["language"]));
                        // Auf Deutsch gibt es keine Biografie, nur auf Englisch
                        let bio = if q["language"] == "en-US" {
                            "Keanu Reeves is a Canadian actor."
                        } else {
                            ""
                        };
                        Json(json!({
                            "id": 6384, "name": "Keanu Reeves", "birthday": "1964-09-02",
                            "deathday": null, "place_of_birth": "Beirut, Lebanon",
                            "biography": bio
                        }))
                    }
                }
            }),
        )
        .route(
            "/tmdb/find/{external}",
            get(|UrlPath(external): UrlPath<String>, Query(q): Params| async move {
                assert_eq!(q["external_source"], "imdb_id");
                let hits = if external == "tt0133093" {
                    json!([{"id": 603}])
                } else {
                    json!([])
                };
                Json(json!({"movie_results": hits, "tv_results": []}))
            }),
        )
        .route(
            "/tmdb/search/tv",
            get(|Query(_): Params| async {
                Json(json!({"results": [
                    {"id": 4087, "name": "Akte X", "original_name": "The X-Files",
                     "first_air_date": "1993-09-10", "poster_path": "/akte.png"}
                ]}))
            }),
        )
        .route(
            "/tmdb/tv/4087",
            get(|| async {
                Json(json!({
                    "id": 4087, "name": "Akte X – Die unheimlichen Fälle des FBI",
                    "original_name": "The X-Files", "first_air_date": "1993-09-10",
                    "status": "Ended", "last_air_date": "2018-03-21",
                    "overview": "Zwei FBI-Agenten untersuchen ungeklärte Fälle.",
                    "episode_run_time": [45], "vote_average": 8.4, "vote_count": 3000,
                    "poster_path": "/akte.png", "genres": [{"name": "Mystery"}],
                    "created_by": [{"name": "Chris Carter"}],
                    "content_ratings": {"results": [{"iso_3166_1": "DE", "rating": "16"}]},
                    "credits": {"cast": [{"name": "Gillian Anderson", "character": "Dana Scully"}], "crew": []},
                    "aggregate_credits": {"cast": [
                        {"name": "Gillian Anderson", "total_episode_count": 217,
                         "roles": [{"character": "Dana Scully", "episode_count": 217}]}
                    ]},
                    "seasons": [
                        {"season_number": 1, "poster_path": "/staffel1.png"},
                        {"season_number": 11, "poster_path": "/staffel11.png"}
                    ],
                    "external_ids": {"imdb_id": "tt0106179", "tvdb_id": 77398}
                }))
            }),
        )
        .route(
            "/tmdb/tv/4087/season/{season}",
            get(|UrlPath(season): UrlPath<i64>| async move {
                if season != 11 {
                    return (StatusCode::NOT_FOUND, Json(json!({})));
                }
                (
                    StatusCode::OK,
                    Json(json!({"episodes": [
                        {"episode_number": 1, "name": "Der Kampf", "overview": "…", "air_date": "2018-01-03"},
                        {"episode_number": 2, "name": "Dies", "overview": "Zwei tote Freunde melden sich.",
                         "air_date": "2018-01-10", "still_path": "/s11e02.png"}
                    ]})),
                )
            }),
        )
        .route(
            "/img/{size}/{file}",
            get(|| async { ([("content-type", "image/png")], png()) }),
        )
        .route(
            "/tvdb/login",
            post({
                let seen = seen.clone();
                move |Json(body): Json<Value>| {
                    let seen = seen.clone();
                    async move {
                        note(&seen, format!("tvdb-login pin={}", body["pin"]));
                        if body["apikey"] != "tvdb-ok" {
                            return (StatusCode::UNAUTHORIZED, Json(json!({"status": "failure"})));
                        }
                        (StatusCode::OK, Json(json!({"data": {"token": "tvdb-token"}})))
                    }
                }
            }),
        )
        .route(
            "/tvdb/search",
            get(|headers: HeaderMap, Query(q): Params| async move {
                assert_eq!(headers["authorization"], "Bearer tvdb-token");
                assert_eq!(q["type"], "series");
                Json(json!({"data": [
                    {"tvdb_id": "77398", "name": "The X-Files", "year": "1993",
                     "translations": {"deu": "Akte X", "eng": "The X-Files"},
                     "overviews": {"deu": "Zwei Agenten."}, "image_url": null}
                ]}))
            }),
        )
        .route(
            "/tvdb/series/77398/extended",
            get({
                let img = img.clone();
                move |Query(q): Params| {
                    let img = img.clone();
                    async move {
                        assert_eq!(q["meta"], "translations");
                        Json(json!({"data": {
                            "id": 77398, "name": "The X-Files", "firstAired": "1993-09-10",
                            "year": "1993", "averageRuntime": 45,
                            "overview": "Two agents.",
                            "image": format!("{img}/tvdb/akte.png"),
                            "genres": [{"name": "Science Fiction"}],
                            "originalNetwork": {"name": "FOX"},
                            "translations": {
                                "nameTranslations": [{"language": "deu", "name": "Akte X"}],
                                "overviewTranslations": [{"language": "deu", "overview": "Zwei Agenten vom FBI."}]
                            },
                            "characters": [
                                {"personName": "David Duchovny", "name": "Fox Mulder", "peopleType": "Actor", "sort": 1},
                                {"personName": "Chris Carter", "name": null, "peopleType": "Creator", "sort": 0}
                            ],
                            "artworks": [
                                {"type": 2, "image": format!("{img}/tvdb/plakat.png"), "language": "eng", "score": 100},
                                {"type": 2, "image": format!("{img}/tvdb/leer.png"), "language": null, "score": 50},
                                {"type": 3, "image": format!("{img}/tvdb/bg.png"), "language": null, "score": 10}
                            ],
                            "remoteIds": [
                                {"id": "tt0106179", "sourceName": "IMDB"},
                                {"id": "4087", "sourceName": "TheMovieDB.com"}
                            ],
                            "contentRatings": [{"name": "16", "country": "deu"}, {"name": "TV-14", "country": "usa"}]
                        }}))
                    }
                }
            }),
        )
        .route(
            "/tvdb/series/77398/episodes/default/deu",
            get(|| async {
                Json(json!({"data": {"episodes": [
                    {"seasonNumber": 11, "number": 2, "name": "Dieses Leben", "overview": "Von TheTVDB.", "aired": "2018-01-10"}
                ]}, "links": {"next": null}}))
            }),
        )
        .route(
            "/omdb/",
            get({
                let seen = seen.clone();
                move |Query(q): Params| {
                    let seen = seen.clone();
                    async move {
                if q["apikey"] != "omdb-ok" {
                    return (
                        StatusCode::UNAUTHORIZED,
                        Json(json!({"Response": "False", "Error": "Invalid API key!"})),
                    );
                }
                let kevin = q.get("i").is_some_and(|id| id == "tt0099785");
                // So meldet OMDb das verbrauchte Tageskontingent
                if kevin && !seen.lock().unwrap().iter().any(|s| s == OMDB_OPEN) {
                    return (
                        StatusCode::UNAUTHORIZED,
                        Json(json!({"Response": "False", "Error": "Request limit reached!"})),
                    );
                }
                let body = if kevin {
                    json!({"Response": "True", "Title": "Home Alone", "Year": "1990",
                           "imdbRating": "7.7", "imdbID": "tt0099785",
                           "Ratings": [
                               {"Source": "Internet Movie Database", "Value": "7.7/10"},
                               {"Source": "Rotten Tomatoes", "Value": "66%"},
                               {"Source": "Metacritic", "Value": "63/100"}
                           ]})
                } else if let Some(id) = q.get("i") {
                    if id == "tt0133093" {
                        json!({"Response": "True", "Title": "The Matrix", "Year": "1999",
                               "Runtime": "136 min", "Genre": "Action, Sci-Fi", "Rated": "R",
                               "Director": "Lana Wachowski, Lilly Wachowski",
                               "Actors": "Keanu Reeves, Laurence Fishburne", "Plot": "A hacker learns.",
                               "Poster": "N/A", "imdbRating": "8.7", "imdbID": "tt0133093",
                               "Ratings": [
                                   {"Source": "Internet Movie Database", "Value": "8.7/10"},
                                   {"Source": "Rotten Tomatoes", "Value": "83%"},
                                   {"Source": "Metacritic", "Value": "73/100"}
                               ]})
                    } else {
                        json!({"Response": "False", "Error": "Incorrect IMDb ID."})
                    }
                } else if q["s"].to_lowercase().contains("matrix") {
                    json!({"Response": "True", "Search": [
                        {"Title": "The Matrix", "Year": "1999", "imdbID": "tt0133093", "Type": "movie", "Poster": "N/A"}
                    ]})
                } else {
                    json!({"Response": "False", "Error": "Movie not found!"})
                };
                (StatusCode::OK, Json(body))
                    }
                }
            }),
        )
        // MusicBrainz, Cover Art Archive, TheAudioDB und LRCLIB, wie sie dokumentiert sind
        .route(
            "/mb/release/",
            get(|Query(q): Params, headers: HeaderMap| async move {
                assert!(headers["user-agent"].to_str().unwrap().contains("github.com"));
                let hits = if q["query"].contains("Blaue Stunde") {
                    json!([
                        {"id": MB_BLUE, "score": 100, "title": "Blaue Stunde", "date": "2024-05-01",
                         "country": "DE", "track-count": 1, "status": "Official",
                         "media": [{"format": "Digital Media", "track-count": 1}],
                         "artist-credit": [{"name": "Vektor 84", "joinphrase": "", "artist": {"id": MB_ARTIST}}]},
                        {"id": MB_OTHER, "score": 60, "title": "Blaue Stunde Live", "date": "2019",
                         "track-count": 12,
                         "artist-credit": [{"name": "Andere Band"}]}
                    ])
                } else {
                    json!([])
                };
                Json(json!({"releases": hits}))
            }),
        )
        .route(
            "/mb/release/{id}",
            get(|UrlPath(id): UrlPath<String>| async move {
                if id != MB_BLUE {
                    return (StatusCode::NOT_FOUND, Json(json!({"error": "Not Found"})));
                }
                (
                    StatusCode::OK,
                    Json(json!({
                        "id": MB_BLUE, "title": "Blaue Stunde", "date": "2024-05-01",
                        "artist-credit": [{"name": "Vektor 84", "joinphrase": "", "artist": {"id": MB_ARTIST}}],
                        "label-info": [{"label": {"name": "Nachtlabel"}}],
                        "genres": [{"name": "synthwave", "count": 3}, {"name": "electronic", "count": 1}],
                        "cover-art-archive": {"artwork": true, "front": true, "count": 1},
                        "media": [{"position": 1, "format": "Digital Media", "tracks": [
                            {"position": 3, "number": "3", "title": "Spiegelsee (Remaster)", "length": 201000}
                        ]}]
                    })),
                )
            }),
        )
        .route(
            "/caa/release/{id}/{size}",
            get(|| async { ([("content-type", "image/png")], png()) }),
        )
        .route(
            "/adb/{key}/{page}",
            get(|UrlPath((key, page)): UrlPath<(String, String)>| async move {
                assert_eq!(key, "123", "ohne eigenen Schlüssel der freie");
                Json(match page.as_str() {
                    "artist-mb.php" | "search.php" => json!({"artists": [{
                        "strArtist": "Vektor 84", "strBiographyDE": "Synthwave aus dem Norden.",
                        "strCountry": "Deutschland", "intFormedYear": "2019",
                        "strArtistThumb": null
                    }]}),
                    _ => json!({"album": null}),
                })
            }),
        )
        .route(
            "/lrclib/get",
            get(|Query(q): Params| async move {
                if q["track_name"].starts_with("Spiegelsee") {
                    (StatusCode::OK, Json(json!({"syncedLyrics": "[00:01.00]Aus dem Netz", "plainLyrics": "Aus dem Netz"})))
                } else {
                    (StatusCode::NOT_FOUND, Json(json!({"message": "Failed to find specified track"})))
                }
            }),
        )
        .route("/lrclib/search", get(|| async { Json(json!([])) }))
        .with_state(());
    let _: State<()> = State(());
    tokio::spawn(async move { axum::serve(listener, app).await.unwrap() });
    base
}

fn put(root: &Path, path: &str, from: Option<&str>) {
    let file = root.join(path);
    std::fs::create_dir_all(file.parent().unwrap()).unwrap();
    match from {
        Some(source) => std::fs::copy(
            format!("{}/../testdata/{source}", env!("CARGO_MANIFEST_DIR")),
            file,
        )
        .map(|_| ()),
        None => std::fs::write(file, b"x"),
    }
    .unwrap();
}

const VIDEO: Option<&str> = Some("media/sample.mkv");

/// Server mit den nachgebauten Quellen und einer kleinen Sammlung.
async fn ctx_with(dir: tempfile::TempDir, base: &str) -> Ctx {
    let cfg = Config {
        data_dir: dir.path().join("data"),
        media_dir: dir.path().join("media"),
        tmdb_url: format!("{base}/tmdb"),
        tmdb_image_url: format!("{base}/img"),
        tvdb_url: format!("{base}/tvdb"),
        omdb_url: format!("{base}/omdb"),
        musicbrainz_url: format!("{base}/mb"),
        caa_url: format!("{base}/caa"),
        audiodb_url: format!("{base}/adb"),
        fanart_url: format!("{base}/fanart"),
        lrclib_url: format!("{base}/lrclib"),
        ..Config::default()
    };
    Ctx {
        state: AppState::open(cfg).await.unwrap(),
        dir,
    }
}

fn collection(root: &Path) {
    put(root, "Filme/Matrix (1999)/Matrix (1999).mkv", VIDEO);
    put(root, "Filme/Matrix (1999)/Matrix (1999)-trailer.mkv", VIDEO);
    put(root, "Filme/Matrix (1999)/Featurettes/Am Set.mkv", VIDEO);
    put(
        root,
        "Filme/Rostrot (2022) [imdbid-tt0133093]/Rostrot.mkv",
        VIDEO,
    );
    put(
        root,
        "Serien/Akte X (1993)/tvshow.nfo",
        Some("nfo/tvshow.nfo"),
    );
    put(
        root,
        "Serien/Akte X (1993)/Staffel 11/Akte X S11E02.mkv",
        VIDEO,
    );
    put(
        root,
        "Serien/Akte X (1993)/Staffel 11/Akte X S11E02.nfo",
        Some("nfo/episode.nfo"),
    );
    put(root, "Serien/Akte X (1993)/Trailers/Staffel 11.mkv", VIDEO);
    put(root, "Serien/Akte X (1993)/Extras/Bloopers.mkv", VIDEO);
    put(
        root,
        "Musik/Vektor 84/Blaue Stunde/03 Spiegelsee.flac",
        Some("media/sample.flac"),
    );
    put(root, "Musik/Vektor 84/Blaue Stunde/cover.jpg", None);
    put(root, "Musik/Lose/ohne angaben.mp3", None);
}

async fn library(ctx: &Ctx, token: &str, name: &str, kind: &str) -> i64 {
    let (s, v) = call(
        ctx,
        "POST",
        "/api/v1/libraries",
        Some(token),
        Some(json!({"name": name, "kind": kind, "path": name})),
    )
    .await;
    assert_eq!(s, StatusCode::CREATED, "{v}");
    let id = v["id"].as_i64().unwrap();
    for _ in 0..200 {
        let (_, list) = call(ctx, "GET", "/api/v1/libraries", Some(token), None).await;
        let me = list
            .as_array()
            .unwrap()
            .iter()
            .find(|l| l["id"] == id)
            .unwrap()
            .clone();
        if me["scan"]["finished"].is_number() && me["scan"]["running"] == false {
            assert_eq!(me["scan"]["error"], Value::Null, "{me}");
            return id;
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }
    panic!("Einlesen von {name} wird nicht fertig");
}

async fn title_id(ctx: &Ctx, token: &str, name: &str) -> i64 {
    let (_, list) = call(ctx, "GET", "/api/v1/titles", Some(token), None).await;
    list.as_array()
        .unwrap()
        .iter()
        .find(|t| t["title"] == name)
        .unwrap_or_else(|| panic!("{name} fehlt in {list}"))["id"]
        .as_i64()
        .unwrap()
}

async fn keys(ctx: &Ctx, token: &str, body: Value) -> Value {
    let (s, v) = call(
        ctx,
        "PUT",
        "/api/v1/settings/metadata",
        Some(token),
        Some(body),
    )
    .await;
    assert_eq!(s, StatusCode::OK, "{v}");
    v
}

async fn wait_task(ctx: &Ctx, token: &str, name: &str) -> Value {
    let (s, v) = call(
        ctx,
        "POST",
        &format!("/api/v1/tasks/{name}"),
        Some(token),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::ACCEPTED, "{v}");
    idle(ctx, token, name).await
}

/// Wartet, bis die Aufgabe nicht mehr läuft, und gibt ihren Stand zurück
async fn idle(ctx: &Ctx, token: &str, name: &str) -> Value {
    for _ in 0..200 {
        let (_, list) = call(ctx, "GET", "/api/v1/tasks", Some(token), None).await;
        let me = list
            .as_array()
            .unwrap()
            .iter()
            .find(|t| t["id"] == name)
            .unwrap()
            .clone();
        if me["running"] == false {
            return me;
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }
    panic!("Aufgabe {name} wird nicht fertig");
}

#[tokio::test]
async fn keys_stay_on_the_server_and_sources_report_their_state() {
    let seen = Seen::default();
    let base = sources(seen.clone()).await;
    let ctx = ctx_with(tempfile::tempdir().unwrap(), &base).await;
    let admin = admin_token(&ctx).await;

    let (_, v) = call(&ctx, "GET", "/api/v1/settings/metadata", Some(&admin), None).await;
    assert_eq!(v["tmdb_key_set"], false);
    let v = keys(
        &ctx,
        &admin,
        json!({"tmdb_key": " tmdb-ok ", "omdb_key": "falsch", "tvdb_key": "tvdb-ok", "tvdb_pin": "4711"}),
    )
    .await;
    assert_eq!(
        (
            &v["tmdb_key_set"],
            &v["omdb_key_set"],
            &v["tvdb_key_set"],
            &v["tvdb_pin_set"]
        ),
        (&json!(true), &json!(true), &json!(true), &json!(true))
    );
    // Kein Schlüssel kommt je zurück, auch nicht verdeckt
    assert!(
        !v.to_string().contains("tmdb-ok") && !v.to_string().contains("4711"),
        "{v}"
    );

    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/settings/metadata/test",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let status = |name: &str| {
        v.as_array()
            .unwrap()
            .iter()
            .find(|x| x["source"] == name)
            .unwrap()["status"]
            .clone()
    };
    assert_eq!(
        (status("tmdb"), status("tvdb"), status("omdb")),
        (json!("ok"), json!("ok"), json!("invalid_key"))
    );
    // Die PIN geht mit dem Schlüssel an TheTVDB
    assert!(
        seen.lock()
            .unwrap()
            .iter()
            .any(|s| s == "tvdb-login pin=\"4711\"")
    );

    // Ein Feld weglassen lässt es stehen, leerer Text löscht
    let v = keys(&ctx, &admin, json!({"omdb_key": ""})).await;
    assert_eq!(
        (&v["tmdb_key_set"], &v["omdb_key_set"]),
        (&json!(true), &json!(false))
    );
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/settings/metadata",
        Some(&admin),
        Some(json!({"language": "fr"})),
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST);

    // Nur der Verwalter
    call(
        &ctx,
        "POST",
        "/api/v1/users",
        Some(&admin),
        Some(json!({"username": "kind", "password": "geheim123"})),
    )
    .await;
    let (_, tokens) = login(&ctx, "kind", "geheim123").await;
    let user = tokens["access_token"].as_str().unwrap();
    for (method, uri) in [
        ("GET", "/api/v1/settings/metadata"),
        ("POST", "/api/v1/settings/metadata/test"),
        ("GET", "/api/v1/tasks"),
        ("GET", "/api/v1/backups"),
        ("POST", "/api/v1/backups/couchowl-1.db/restore"),
        ("GET", "/api/v1/maintenance/nfo"),
        ("POST", "/api/v1/maintenance/nfo/delete"),
        ("GET", "/api/v1/meta/image?url=x"),
        ("GET", "/api/v1/music/albums/1/match"),
        ("POST", "/api/v1/music/albums/1/match"),
        ("GET", "/api/v1/music/albums/1/match/musicbrainz/x"),
    ] {
        let (s, _) = call(&ctx, method, uri, Some(user), None).await;
        assert_eq!(s, StatusCode::FORBIDDEN, "{method} {uri}");
    }
}

#[tokio::test]
async fn match_edit_lock_and_own_metadata_file() {
    let seen = Seen::default();
    let base = sources(seen.clone()).await;
    let dir = tempfile::tempdir().unwrap();
    collection(&dir.path().join("media"));
    let ctx = ctx_with(dir, &base).await;
    let admin = admin_token(&ctx).await;
    library(&ctx, &admin, "Filme", "movies").await;
    let matrix = title_id(&ctx, &admin, "Matrix").await;
    let uri = format!("/api/v1/titles/{matrix}");

    // Ohne Schlüssel: nichts zu suchen, aber kein Fehler
    let (s, v) = call(&ctx, "GET", &format!("{uri}/match"), Some(&admin), None).await;
    assert_eq!(
        (
            s,
            &v["any_source"],
            v["candidates"].as_array().unwrap().len()
        ),
        (StatusCode::OK, &json!(false), 0)
    );

    keys(
        &ctx,
        &admin,
        json!({"tmdb_key": "tmdb-ok", "omdb_key": "omdb-ok"}),
    )
    .await;
    let (_, v) = call(&ctx, "GET", &format!("{uri}/match"), Some(&admin), None).await;
    assert_eq!(v["query"], "Matrix");
    let hits = v["candidates"].as_array().unwrap();
    assert_eq!(hits.len(), 3, "{v}");
    assert_eq!(
        (&hits[0]["source"], &hits[0]["id"], &hits[0]["year"]),
        (&json!("tmdb"), &json!("603"), &json!(1999))
    );
    assert_eq!(
        (&hits[2]["source"], &hits[2]["id"]),
        (&json!("omdb"), &json!("tt0133093"))
    );
    // Eine Nummer statt eines Titels meint genau einen Treffer
    let (_, v) = call(
        &ctx,
        "GET",
        &format!("{uri}/match?q=tt0133093"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(v["candidates"].as_array().unwrap().len(), 1, "{v}");
    assert_eq!(v["candidates"][0]["title"], "Matrix");

    // Ein falscher Schlüssel nennt die Quelle, die anderen liefern weiter
    keys(&ctx, &admin, json!({"tmdb_key": "falsch"})).await;
    let (_, v) = call(&ctx, "GET", &format!("{uri}/match"), Some(&admin), None).await;
    assert_eq!(
        v["errors"],
        json!([{"source": "tmdb", "code": "invalid_key"}])
    );
    assert_eq!(v["candidates"].as_array().unwrap().len(), 1);
    keys(&ctx, &admin, json!({"tmdb_key": "tmdb-ok"})).await;

    let (s, preview) = call(
        &ctx,
        "GET",
        &format!("{uri}/match/tmdb/603"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK, "{preview}");
    assert_eq!(
        (&preview["age"], &preview["runtime_min"]),
        (&json!(16), &json!(136))
    );
    assert_eq!(
        preview["ratings"],
        json!({"imdb": 8.7, "metacritic": 73.0, "rt": 83.0, "tmdb": 8.2})
    );
    assert_eq!(
        preview["trailer"],
        "https://www.youtube.com/watch?v=vKQi3bBA1y8"
    );
    assert!(
        preview["textless"]
            .as_str()
            .unwrap()
            .ends_with("/w780/matrix-leer.png")
    );

    // Eine Nummer, die keine ist, erreicht die Quelle gar nicht
    for bad in ["603%2F..%2F..%2Faccount", "abc"] {
        let (s, _) = call(
            &ctx,
            "GET",
            &format!("{uri}/match/tmdb/{bad}"),
            Some(&admin),
            None,
        )
        .await;
        assert_eq!(s, StatusCode::NOT_FOUND, "{bad}");
    }

    // Von Hand: Der Titel ist danach gesperrt
    let (s, v) = call(
        &ctx,
        "PATCH",
        &uri,
        Some(&admin),
        Some(json!({"title": "Matrix (Lieblingsfilm)", "write_file": false})),
    )
    .await;
    assert_eq!(
        (s, &v["file_written"]),
        (StatusCode::OK, &Value::Null),
        "{v}"
    );
    for bad in [
        json!({"year": 12}),
        json!({"age": 13}),
        json!({"title": ""}),
        json!({"folder": "x"}),
        json!({"trailer": "http://x"}),
        json!({"locked": ["folder"]}),
    ] {
        let (s, _) = call(&ctx, "PATCH", &uri, Some(&admin), Some(bad.clone())).await;
        assert_eq!(s, StatusCode::BAD_REQUEST, "{bad}");
    }

    // Nur ausgewählte Felder übernehmen
    let (s, v) = call(&ctx, "POST", &format!("{uri}/match"), Some(&admin), Some(json!({"source": "tmdb", "id": "603", "fields": ["plot", "title", "cover", "cast", "ratings", "age"], "write_file": true}))).await;
    assert_eq!(
        (s, &v["file_written"]),
        (StatusCode::OK, &json!(true)),
        "{v}"
    );
    let (_, t) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(t["title"], "Matrix (Lieblingsfilm)", "gesperrt");
    assert_eq!(t["locked"], json!(["title"]));
    assert!(t["plot"].as_str().unwrap().starts_with("Ein Hacker"));
    assert_eq!(
        (&t["age"], &t["tagline"], &t["runtime_min"]),
        (&json!(16), &Value::Null, &Value::Null),
        "nicht gewählt bleibt leer"
    );
    assert_eq!(
        (&t["tmdb_id"], &t["imdb_id"], &t["matched"]),
        (&json!("603"), &json!("tt0133093"), &json!(true))
    );
    assert_eq!(t["ratings"]["rt"], 83.0);
    assert_eq!(t["has_poster"], true);
    assert_eq!(
        t["color"].as_str().map(str::len),
        Some(7),
        "Farbe aus dem geladenen Plakat"
    );
    let people = t["people"].as_array().unwrap();
    assert_eq!(people.len(), 4, "{people:?}");
    let neo = people.iter().find(|p| p["role"] == "Neo").unwrap();
    assert_eq!(
        (&neo["kind"], &neo["name"]),
        (&json!("actor"), &json!("Keanu Reeves"))
    );
    assert!(
        people
            .iter()
            .any(|p| p["kind"] == "director" && p["name"] == "Lana Wachowski")
    );

    // Zur Person: Lebensdaten und Biografie von TMDB, auf Englisch, wenn es keine deutsche
    // gibt; ein zweites Öffnen fragt nicht noch einmal
    for _ in 0..2 {
        let (s, person) = call(
            &ctx,
            "GET",
            "/api/v1/people?name=keanu%20reeves",
            Some(&admin),
            None,
        )
        .await;
        assert_eq!(s, StatusCode::OK);
        assert_eq!(
            (
                &person["info"]["birthday"],
                &person["info"]["deathday"],
                &person["info"]["place"],
                &person["info"]["bio"]
            ),
            (
                &json!("1964-09-02"),
                &json!(null),
                &json!("Beirut, Lebanon"),
                &json!("Keanu Reeves is a Canadian actor.")
            )
        );
    }
    let asked: Vec<_> = seen
        .lock()
        .unwrap()
        .iter()
        .filter(|s| s.starts_with("tmdb-person"))
        .cloned()
        .collect();
    assert_eq!(asked, ["tmdb-person de-DE", "tmdb-person en-US"]);
    // Ohne Nummer bei TMDB (nur aus der NFO): keine Angaben, aber auch kein Fehler
    let (_, person) = call(
        &ctx,
        "GET",
        "/api/v1/people?name=carrie-anne%20moss",
        Some(&admin),
        None,
    )
    .await;
    assert!(person.get("info").is_none(), "{person}");

    // Geladene Bilder kommen vom eigenen Server
    let (s, headers, bytes) = fetch(&ctx, None, &format!("{uri}/poster"), Some(&admin), None).await;
    assert_eq!(
        (s, headers["content-type"].to_str().unwrap()),
        (StatusCode::OK, "image/png")
    );
    assert_eq!(bytes, png());
    let (s, _, _) = fetch(
        &ctx,
        None,
        &format!("/api/v1/images/{}", neo["image"].as_str().unwrap()),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    for bad in ["..%2Fserver.db", "nichts.jpg"] {
        let (s, _, _) = fetch(
            &ctx,
            None,
            &format!("/api/v1/images/{bad}"),
            Some(&admin),
            None,
        )
        .await;
        assert_eq!(s, StatusCode::NOT_FOUND, "{bad}");
    }
    // Die Vorschau der Treffer lädt nur von den Quellen
    let (s, _, _) = fetch(
        &ctx,
        None,
        &format!("/api/v1/meta/image?url={base}/img/w185/matrix.png"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    for foreign in [
        "http://127.0.0.1:1/x.png",
        "https://example.org/x.png",
        "file:///etc/passwd",
    ] {
        let (s, _, _) = fetch(
            &ctx,
            None,
            &format!("/api/v1/meta/image?url={foreign}"),
            Some(&admin),
            None,
        )
        .await;
        assert_eq!(s, StatusCode::NOT_FOUND, "{foreign}");
    }

    // Alles übernehmen: Der gesperrte Titel bleibt trotzdem
    call(
        &ctx,
        "POST",
        &format!("{uri}/match"),
        Some(&admin),
        Some(json!({"source": "tmdb", "id": "603", "write_file": true})),
    )
    .await;
    let (_, t) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(
        (&t["title"], &t["runtime_min"], &t["studios"]),
        (
            &json!("Matrix (Lieblingsfilm)"),
            &json!(136),
            &json!(["Village Roadshow Pictures"])
        )
    );
    // Sperre von Hand aufheben
    let (s, _) = call(
        &ctx,
        "PATCH",
        &uri,
        Some(&admin),
        Some(json!({"locked": [], "genres": ["Kult"]})),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let (_, t) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!((&t["locked"], &t["genres"]), (&json!([]), &json!(["Kult"])));
    // Sortiertitel: gesperrt wie jedes Feld von Hand, in der Liste mitgeschickt
    let (s, _) = call(
        &ctx,
        "PATCH",
        &uri,
        Some(&admin),
        Some(json!({"sort_title": "Matrix 1"})),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let (_, t) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(
        (&t["sort_title"], &t["locked"]),
        (&json!("Matrix 1"), &json!(["sort_title"]))
    );

    // Die eigene Datei liegt neben dem Film und trägt alles
    let media = ctx.dir.path().join("media");
    let own = media.join("Filme/Matrix (1999)/couchowl.json");
    let text: Value = serde_json::from_str(&std::fs::read_to_string(&own).unwrap()).unwrap();
    assert_eq!(
        (&text["couchowl"], &text["title"], &text["genres"]),
        (
            &json!(1),
            &json!("Matrix (Lieblingsfilm)"),
            &json!(["Kult"])
        )
    );
    assert_eq!(text["people"].as_array().unwrap().len(), 4);
    assert_eq!(text["sort_title"], "Matrix 1");

    // Ein neuer Server mit leerer Datenbank liest sie wieder ein, samt Sperren
    let mut changed = text.clone();
    changed["locked"] = json!(["plot"]);
    changed["plot"] = json!("Von Hand geschrieben.");
    std::fs::write(&own, changed.to_string()).unwrap();
    let dir2 = tempfile::tempdir().unwrap();
    std::fs::rename(&media, dir2.path().join("media")).unwrap();
    let fresh = ctx_with(dir2, &base).await;
    let admin2 = admin_token(&fresh).await;
    library(&fresh, &admin2, "Filme", "movies").await;
    let matrix2 = title_id(&fresh, &admin2, "Matrix (Lieblingsfilm)").await;
    let (_, t) = call(
        &fresh,
        "GET",
        &format!("/api/v1/titles/{matrix2}"),
        Some(&admin2),
        None,
    )
    .await;
    assert_eq!(
        (&t["plot"], &t["locked"], &t["age"]),
        (
            &json!("Von Hand geschrieben."),
            &json!(["plot"]),
            &json!(16)
        )
    );
    assert_eq!(t["people"].as_array().unwrap().len(), 4);
    assert_eq!(t["ratings"]["imdb"], 8.7);

    // Extras: Trailer neben dem Film und der Ordner „Featurettes“
    let extras = t["extras"].as_array().unwrap();
    assert_eq!(extras.len(), 2, "{extras:?}");
    assert_eq!(
        (&extras[0]["kind"], &extras[1]["kind"], &extras[1]["name"]),
        (&json!("trailer"), &json!("extra"), &json!("Am Set"))
    );
    assert_eq!(
        t["files"].as_array().unwrap().len(),
        1,
        "der Trailer ist keine Fassung"
    );
    let extra = extras[0]["id"].as_i64().unwrap();
    let stream = format!("/api/v1/extras/{extra}/stream");
    let (s, _, _) = fetch(&fresh, None, &stream, None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
    let (_, ticket) = call(
        &fresh,
        "POST",
        &format!("/api/v1/extras/{extra}/ticket"),
        Some(&admin2),
        None,
    )
    .await;
    let ticket = ticket["ticket"].as_str().unwrap();
    let (s, _, bytes) = fetch(
        &fresh,
        None,
        &format!("{stream}?ticket={ticket}"),
        None,
        Some("bytes=0-3"),
    )
    .await;
    assert_eq!((s, bytes.len()), (StatusCode::PARTIAL_CONTENT, 4));
    // Die Karte eines Extras öffnet keine Datei mit derselben Nummer
    let (s, _, _) = fetch(
        &fresh,
        None,
        &format!("/api/v1/files/{extra}/stream?ticket={ticket}"),
        None,
        None,
    )
    .await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);

    // Automatischer Abgleich: über die bekannte Nummer, nur leere Felder. Der Lauf nach
    // dem Einlesen (noch ohne Schlüssel) muss erst durch sein.
    idle(&fresh, &admin2, "auto_match").await;
    keys(
        &fresh,
        &admin2,
        json!({"tmdb_key": "tmdb-ok", "omdb_key": "omdb-ok"}),
    )
    .await;
    let rostrot = title_id(&fresh, &admin2, "Rostrot").await;
    let done = wait_task(&fresh, &admin2, "auto_match").await;
    assert_eq!(
        (&done["error"], &done["total"], &done["done"]),
        (&Value::Null, &json!(2), &json!(2)),
        "{done}"
    );
    let (_, t) = call(
        &fresh,
        "GET",
        &format!("/api/v1/titles/{rostrot}"),
        Some(&admin2),
        None,
    )
    .await;
    assert_eq!(t["title"], "Rostrot", "der Name bleibt beim Ergänzen");
    assert!(
        t["plot"].as_str().unwrap().starts_with("Ein Hacker"),
        "über die IMDb-Nummer gefunden"
    );
    let (_, t) = call(
        &fresh,
        "GET",
        &format!("/api/v1/titles/{matrix2}"),
        Some(&admin2),
        None,
    )
    .await;
    assert_eq!(t["plot"], "Von Hand geschrieben.", "nichts überschrieben");

    // Sicherung: anlegen, auflisten, löschen
    let (s, list) = call(&fresh, "POST", "/api/v1/backups", Some(&admin2), None).await;
    assert_eq!(s, StatusCode::OK);
    let name = list[0]["name"].as_str().unwrap().to_owned();
    assert!(list[0]["size"].as_u64().unwrap() > 10_000);
    let copy = fresh.dir.path().join("data/backups").join(&name);
    assert_eq!(&std::fs::read(&copy).unwrap()[..15], b"SQLite format 3");
    let (s, _) = call(
        &fresh,
        "DELETE",
        "/api/v1/backups/server.db",
        Some(&admin2),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);
    // Zurückspielen nur mit eigenem Namen und vorhandener Datei (der Erfolg beendet den
    // Server und lässt sich hier nicht prüfen; das Übernehmen beim Start prüft ein eigener Test)
    for bad in ["server.db", "couchowl-1.db"] {
        let (s, _) = call(
            &fresh,
            "POST",
            &format!("/api/v1/backups/{bad}/restore"),
            Some(&admin2),
            None,
        )
        .await;
        assert_eq!(s, StatusCode::NOT_FOUND, "{bad}");
    }
    let (s, _) = call(
        &fresh,
        "DELETE",
        &format!("/api/v1/backups/{name}"),
        Some(&admin2),
        None,
    )
    .await;
    assert_eq!((s, copy.exists()), (StatusCode::NO_CONTENT, false));
}

#[tokio::test]
async fn shows_episodes_nfo_cleanup_search_and_music() {
    let seen = Seen::default();
    let base = sources(seen.clone()).await;
    let dir = tempfile::tempdir().unwrap();
    collection(&dir.path().join("media"));
    let ctx = ctx_with(dir, &base).await;
    let admin = admin_token(&ctx).await;
    let shows = library(&ctx, &admin, "Serien", "shows").await;
    // Der Abgleich im Hintergrund würde der zweiten Serie je nach Zeitpunkt Angaben
    // ergänzen; hier geht es um NFO, Aufräumen und Suche
    let auto = format!("/api/v1/libraries/{shows}/auto-match");
    let (_, mut settings) = call(&ctx, "GET", &auto, Some(&admin), None).await;
    settings["enabled"] = json!(false);
    let (s, v) = call(&ctx, "PUT", &auto, Some(&admin), Some(settings)).await;
    assert_eq!(s, StatusCode::OK, "{v}");
    let show = title_id(&ctx, &admin, "Akte X - Die unheimlichen Fälle des FBI").await;
    let uri = format!("/api/v1/titles/{show}");
    let (_, t) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(t["has_nfo"], true);
    assert_eq!(
        t["seasons"][0]["episodes"].as_array().unwrap().len(),
        1,
        "Trailer und Extras sind keine Folgen"
    );
    // Trailer vor den übrigen Extras
    assert_eq!(t["extras"][0]["name"], "Staffel 11");
    assert_eq!(t["extras"][1]["name"], "Bloopers");
    assert_eq!(t["extras"][1]["kind"], "extra");
    let episode = t["seasons"][0]["episodes"][0]["id"].as_i64().unwrap();

    // TheTVDB nur mit Schlüssel; ohne PIN geht keine mit
    keys(&ctx, &admin, json!({"tvdb_key": "tvdb-ok"})).await;
    let (_, v) = call(
        &ctx,
        "GET",
        &format!("{uri}/match?q=Akte%20X"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        v["candidates"],
        json!([{"source": "tvdb", "id": "77398", "title": "Akte X", "original_title": "The X-Files", "year": 1993, "plot": "Zwei Agenten.", "image": null}])
    );
    assert!(
        seen.lock()
            .unwrap()
            .contains(&"tvdb-login pin=null".to_owned())
    );
    let (s, p) = call(
        &ctx,
        "GET",
        &format!("{uri}/match/tvdb/77398"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK, "{p}");
    assert_eq!(
        (&p["title"], &p["plot"], &p["age"], &p["episodes"]),
        (
            &json!("Akte X"),
            &json!("Zwei Agenten vom FBI."),
            &json!(16),
            &json!(1)
        )
    );
    assert_eq!(
        (&p["imdb_id"], &p["tmdb_id"], &p["studios"]),
        (&json!("tt0106179"), &json!("4087"), &json!(["FOX"]))
    );
    assert!(p["textless"].as_str().unwrap().ends_with("/tvdb/leer.png"));
    assert_eq!(
        p["people"][0],
        json!({"kind": "creator", "name": "Chris Carter", "role": null})
    );

    // Von TMDB übernehmen: Folgen bekommen Namen, eine gesperrte Folge gibt es nicht,
    // aber von Hand geänderte Angaben bleiben über die Datei erhalten
    keys(&ctx, &admin, json!({"tmdb_key": "tmdb-ok"})).await;
    let (s, v) = call(
        &ctx,
        "POST",
        &format!("{uri}/match"),
        Some(&admin),
        Some(json!({"source": "tmdb", "id": "4087", "write_file": true})),
    )
    .await;
    assert_eq!(
        (s, &v["file_written"]),
        (StatusCode::OK, &json!(true)),
        "{v}"
    );
    let (_, t) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    let e = &t["seasons"][0]["episodes"][0];
    assert_eq!(
        (&e["name"], &e["has_thumb"]),
        (&json!("Dies"), &json!(true))
    );
    // Der Abgleich merkt sich, wann die Serie endete. Fehlt das (Abgleich vor diesem Stand),
    // holt das Umbenennen es bei der Quelle nach und schreibt es in den Ordnernamen.
    let end = || async {
        sqlx::query_as::<_, (Option<bool>, Option<i64>)>(
            "SELECT ended, end_year FROM titles WHERE id = ?",
        )
        .bind(show)
        .fetch_one(&ctx.state.db)
        .await
        .unwrap()
    };
    assert_eq!(end().await, (Some(true), Some(2018)));
    sqlx::query("UPDATE titles SET ended = NULL, end_year = NULL, end_checked = NULL")
        .execute(&ctx.state.db)
        .await
        .unwrap();
    let (s, _) = call(&ctx, "POST", "/api/v1/rename/scan", Some(&admin), None).await;
    assert_eq!(s, StatusCode::ACCEPTED);
    let mut seen = Value::Null;
    for _ in 0..200 {
        seen = call(&ctx, "GET", "/api/v1/rename", Some(&admin), None)
            .await
            .1;
        if seen["scan"]["running"] == false {
            break;
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }
    assert_eq!(end().await, (Some(true), Some(2018)));
    let item = seen["plan"]["items"]
        .as_array()
        .unwrap()
        .iter()
        .find(|item| item["id"] == show)
        .unwrap_or_else(|| panic!("Serie fehlt in der Vorschau: {seen}"));
    assert_eq!(
        (
            &item["old"],
            item["new"].as_str().unwrap().rsplit_once(" (").unwrap().1
        ),
        (&json!("Akte X (1993)"), "1993 - 2018)"),
        "{item}"
    );
    assert_eq!(
        (&t["tvdb_id"], &t["runtime_min"]),
        (&json!("77398"), &json!(45))
    );
    assert!(
        t["people"]
            .as_array()
            .unwrap()
            .iter()
            .any(|p| p["kind"] == "creator")
    );
    // Bei Serien steht, in wie vielen Folgen jemand mitspielt
    let scully = t["people"]
        .as_array()
        .unwrap()
        .iter()
        .find(|p| p["kind"] == "actor")
        .unwrap();
    assert_eq!(
        (&scully["role"], &scully["episodes"]),
        (&json!("Dana Scully"), &json!(217))
    );
    // Der Abgleich holt das Cover der Staffel, die es hier gibt, und nur dieses
    assert_eq!(t["seasons"][0]["has_cover"], true);
    let covers: Vec<(i64, String)> =
        sqlx::query_as("SELECT season, cover_dl FROM season_art WHERE title_id = ?")
            .bind(show)
            .fetch_all(&ctx.state.db)
            .await
            .unwrap();
    assert_eq!(covers.len(), 1);
    assert_eq!(covers[0].0, 11);
    // Ein altes Bild ohne Verweis räumt das nächste Einlesen weg, das geholte bleibt
    let images = ctx.state.cfg.data_dir.join("images");
    let orphan = images.join("t999-poster.png");
    std::fs::write(&orphan, b"alt").unwrap();
    std::fs::File::options()
        .write(true)
        .open(&orphan)
        .unwrap()
        .set_modified(std::time::SystemTime::now() - std::time::Duration::from_secs(7200))
        .unwrap();
    let kept = images.join(&covers[0].1);
    std::fs::File::options()
        .write(true)
        .open(&kept)
        .unwrap()
        .set_modified(std::time::SystemTime::now() - std::time::Duration::from_secs(7200))
        .unwrap();
    assert_eq!(couchowl::meta::images::sweep(&ctx.state).await.unwrap(), 1);
    assert!(!orphan.exists() && kept.exists());
    let (s, _) = call(
        &ctx,
        "PATCH",
        &format!("/api/v1/episodes/{episode}"),
        Some(&admin),
        Some(json!({"name": "Dieses Leben, jenes Leben", "plot": ""})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, t) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    let e = &t["seasons"][0]["episodes"][0];
    assert_eq!(
        (&e["name"], &e["plot"]),
        (&json!("Dieses Leben, jenes Leben"), &Value::Null)
    );

    // Alte NFO: erst ansehen, dann löschen. Nur von Titeln mit eigener Datei.
    let media = ctx.dir.path().join("media");
    put(
        &media,
        "Serien/Ohne Datei (2001)/tvshow.nfo",
        Some("nfo/tvshow.nfo"),
    );
    put(
        &media,
        "Serien/Ohne Datei (2001)/Staffel 1/Ohne Datei S01E01.mkv",
        VIDEO,
    );
    let (_, v) = call(&ctx, "GET", "/api/v1/maintenance/nfo", Some(&admin), None).await;
    assert_eq!(
        v["files"],
        json!([
            "Serien/Akte X (1993)/tvshow.nfo",
            "Serien/Akte X (1993)/Staffel 11/Akte X S11E02.nfo"
        ])
    );
    let (_, v) = call(
        &ctx,
        "POST",
        "/api/v1/maintenance/nfo/delete",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(v, json!({"deleted": 2, "failed": []}));
    assert!(!media.join("Serien/Akte X (1993)/tvshow.nfo").exists());
    assert!(media.join("Serien/Ohne Datei (2001)/tvshow.nfo").exists());
    assert!(media.join("Serien/Akte X (1993)/couchowl.json").exists());
    // Nach dem Aufräumen liest der Server weiter dasselbe
    let done = wait_task(&ctx, &admin, "scan").await;
    assert_eq!(
        (&done["error"], &done["skipped"]),
        (&Value::Null, &json!(0)),
        "{done}"
    );
    let (_, t) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(
        t["seasons"][0]["episodes"][0]["name"],
        "Dieses Leben, jenes Leben"
    );
    assert!(t["plot"].as_str().unwrap().starts_with("Zwei FBI-Agenten"));

    // Musik: Angaben aus der Datei, sonst aus den Ordnern
    library(&ctx, &admin, "Musik", "music").await;
    let (_, albums) = call(&ctx, "GET", "/api/v1/music/albums", Some(&admin), None).await;
    let albums = albums.as_array().unwrap();
    assert_eq!(albums.len(), 2, "{albums:?}");
    let blue = albums.iter().find(|a| a["name"] == "Blaue Stunde").unwrap();
    assert_eq!(
        (
            &blue["artist"],
            &blue["year"],
            &blue["has_cover"],
            &blue["tracks"]
        ),
        (&json!("Vektor 84"), &json!(2024), &json!(true), &json!(1))
    );
    let (_, album) = call(
        &ctx,
        "GET",
        &format!("/api/v1/music/albums/{}", blue["id"]),
        Some(&admin),
        None,
    )
    .await;
    let track = &album["tracks_list"][0];
    assert_eq!(
        (&track["title"], &track["track_no"], &track["codec"]),
        (&json!("Spiegelsee"), &json!(3), &json!("flac"))
    );
    let loose = albums.iter().find(|a| a["name"] == "Lose").unwrap();
    assert_eq!(loose["artist"], "?", "kein Ordner für den Künstler");
    let id = track["id"].as_i64().unwrap();
    let (_, ticket) = call(
        &ctx,
        "POST",
        &format!("/api/v1/tracks/{id}/ticket"),
        Some(&admin),
        None,
    )
    .await;
    let (s, _, bytes) = fetch(
        &ctx,
        None,
        &format!(
            "/api/v1/tracks/{id}/stream?ticket={}",
            ticket["ticket"].as_str().unwrap()
        ),
        None,
        Some("bytes=0-3"),
    )
    .await;
    assert_eq!(
        (s, bytes.as_slice()),
        (StatusCode::PARTIAL_CONTENT, b"fLaC".as_slice())
    );
    let (s, _, _) = fetch(
        &ctx,
        None,
        &format!("/api/v1/music/albums/{}/cover", blue["id"]),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);

    // Liedtext: eine .lrc-Datei neben dem Stück hat Vorrang und trägt Zeitmarken
    std::fs::write(
        media.join("Musik/Vektor 84/Blaue Stunde/03 Spiegelsee.lrc"),
        "[00:01.00]Erste Zeile\n[00:05.50]Zweite Zeile\n",
    )
    .unwrap();
    let (s, lyrics) = call(
        &ctx,
        "GET",
        &format!("/api/v1/tracks/{id}/lyrics"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        (
            s,
            &lyrics["synced"],
            lyrics["text"].as_str().map(|t| t.contains("Zweite Zeile"))
        ),
        (StatusCode::OK, &json!(true), Some(true))
    );
    // Ohne Datei und ohne Text in den Tags fragt der Server LRCLIB
    std::fs::remove_file(media.join("Musik/Vektor 84/Blaue Stunde/03 Spiegelsee.lrc")).unwrap();
    let (_, lyrics) = call(
        &ctx,
        "GET",
        &format!("/api/v1/tracks/{id}/lyrics"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        (&lyrics["source"], &lyrics["synced"]),
        (&json!("lrclib"), &json!(true)),
        "{lyrics}"
    );

    // Der automatische Abgleich nach dem Einlesen: sicherer Treffer bei MusicBrainz, nur
    // leere Felder; das Cover im Ordner bleibt
    idle(&ctx, &admin, "auto_match").await;
    let album_uri = format!("/api/v1/music/albums/{}", blue["id"]);
    let (_, album) = call(&ctx, "GET", &album_uri, Some(&admin), None).await;
    assert_eq!(
        (&album["genre"], &album["label"], &album["mbid"]),
        (
            &json!("Synthwave, Electronic"),
            &json!("Nachtlabel"),
            &json!(MB_BLUE)
        ),
        "{album}"
    );
    assert_eq!(album["tracks_list"][0]["title"], "Spiegelsee");
    // Ohne Treffer: das lose Album steht als Album in „Abgleich prüfen“
    let (_, v) = call(
        &ctx,
        "GET",
        "/api/v1/auto-match/review?tab=none",
        Some(&admin),
        None,
    )
    .await;
    let albums_open: Vec<&Value> = v["items"]
        .as_array()
        .unwrap()
        .iter()
        .filter(|i| i["kind"] == "album")
        .collect();
    assert_eq!(albums_open.len(), 1, "{v}");
    assert_eq!(albums_open[0]["reason"], "none");
    // „Passt“ übernimmt den Vorschlag mit den Einstellungen der Bibliothek, nur leere Felder
    let blue_id = blue["id"].as_i64().unwrap();
    sqlx::query("UPDATE albums SET matched_at = NULL, label = NULL WHERE id = ?")
        .bind(blue_id)
        .execute(&ctx.state.db)
        .await
        .unwrap();
    let best = json!({"source": "musicbrainz", "id": MB_BLUE, "title": "Blaue Stunde",
        "artist": "Vektor 84", "year": 2024, "tracks": 1, "image": null, "score": 90});
    sqlx::query(
        "INSERT INTO album_review (album_id, reason, best, created_at) VALUES (?, 'close', ?, 0)",
    )
    .bind(blue_id)
    .bind(best.to_string())
    .execute(&ctx.state.db)
    .await
    .unwrap();
    let (s, v) = call(
        &ctx,
        "POST",
        &format!("/api/v1/auto-match/review/albums/{blue_id}/accept"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT, "{v}");
    let (_, album) = call(&ctx, "GET", &album_uri, Some(&admin), None).await;
    assert_eq!(album["label"], "Nachtlabel");
    let left: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM album_review WHERE album_id = ?")
        .bind(blue_id)
        .fetch_one(&ctx.state.db)
        .await
        .unwrap();
    assert_eq!(left, 0, "abgeglichen: raus aus der Prüfliste");
    // Die Künstlerseite mit Biografie von TheAudioDB
    let (s, artist) = call(
        &ctx,
        "GET",
        "/api/v1/music/artist?name=vektor%2084",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK, "{artist}");
    assert_eq!(
        (
            &artist["name"],
            &artist["info"]["bio"],
            &artist["info"]["formed"],
            &artist["albums"][0]["id"]
        ),
        (
            &json!("Vektor 84"),
            &json!("Synthwave aus dem Norden."),
            &json!(2019),
            &blue["id"]
        )
    );
    let (s, _) = call(
        &ctx,
        "GET",
        "/api/v1/music/artist?name=Niemand",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Von Hand: Treffer mit Punkten, dann Titelliste und Cover übernehmen
    let (_, found) = call(
        &ctx,
        "GET",
        &format!("{album_uri}/match"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        (
            &found["candidates"][0]["id"],
            &found["candidates"][0]["score"]
        ),
        (&json!(MB_BLUE), &json!(100)),
        "{found}"
    );
    assert!(found["candidates"][1]["score"].as_i64().unwrap() < 50);
    let (s, preview) = call(
        &ctx,
        "GET",
        &format!("{album_uri}/match/musicbrainz/{MB_BLUE}"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    assert_eq!(preview["tracks"][0]["title"], "Spiegelsee (Remaster)");
    let (s, _) = call(
        &ctx,
        "POST",
        &format!("{album_uri}/match"),
        Some(&admin),
        Some(json!({"source": "musicbrainz", "id": MB_BLUE, "fields": ["passwort"]})),
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST);
    let (s, _) = call(
        &ctx,
        "POST",
        &format!("{album_uri}/match"),
        Some(&admin),
        Some(json!({"source": "musicbrainz", "id": MB_BLUE, "fields": ["tracks", "cover"]})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, album) = call(&ctx, "GET", &album_uri, Some(&admin), None).await;
    assert_eq!(album["tracks_list"][0]["title"], "Spiegelsee (Remaster)");
    // Der Name aus dem Netz bleibt auch nach erneutem Einlesen
    sqlx::query("UPDATE tracks SET mtime = 0")
        .execute(&ctx.state.db)
        .await
        .unwrap();
    idle(&ctx, &admin, "scan").await;
    wait_task(&ctx, &admin, "scan").await;
    let (_, album) = call(&ctx, "GET", &album_uri, Some(&admin), None).await;
    assert_eq!(album["tracks_list"][0]["title"], "Spiegelsee (Remaster)");
    let stored: Option<String> = sqlx::query_scalar("SELECT cover_web FROM albums WHERE id = ?")
        .bind(blue["id"].as_i64().unwrap())
        .fetch_one(&ctx.state.db)
        .await
        .unwrap();
    assert!(stored.is_some(), "Cover aus dem Cover Art Archive abgelegt");

    // Favoriten und Playlists gehören dem eigenen Konto
    let put_on = |uri: String, on: bool| {
        let ctx = &ctx;
        let admin = admin.clone();
        async move {
            call(ctx, "PUT", &uri, Some(&admin), Some(json!({"on": on})))
                .await
                .0
        }
    };
    assert_eq!(
        put_on(format!("/api/v1/tracks/{id}/favorite"), true).await,
        StatusCode::NO_CONTENT
    );
    assert_eq!(
        put_on("/api/v1/tracks/99999/favorite".into(), true).await,
        StatusCode::NOT_FOUND
    );
    assert_eq!(
        put_on(format!("/api/v1/titles/{show}/favorite"), true).await,
        StatusCode::NO_CONTENT
    );
    let (_, favs) = call(&ctx, "GET", "/api/v1/music/favorites", Some(&admin), None).await;
    assert_eq!(
        (&favs[0]["id"], &favs[0]["album"]),
        (&json!(id), &json!("Blaue Stunde"))
    );
    let (_, titles) = call(&ctx, "GET", "/api/v1/titles", Some(&admin), None).await;
    let favorite = |titles: &Value| {
        titles
            .as_array()
            .unwrap()
            .iter()
            .filter(|t| t["favorite"] == true)
            .map(|t| t["id"].clone())
            .collect::<Vec<_>>()
    };
    assert_eq!(favorite(&titles), [json!(show)]);
    let (s, created) = call(
        &ctx,
        "POST",
        "/api/v1/music/playlists",
        Some(&admin),
        Some(json!({"name": "  Autofahrt "})),
    )
    .await;
    assert_eq!(s, StatusCode::CREATED);
    let list = format!("/api/v1/music/playlists/{}", created["id"]);
    for _ in 0..2 {
        let (s, _) = call(
            &ctx,
            "POST",
            &format!("{list}/tracks"),
            Some(&admin),
            Some(json!({"track_id": id})),
        )
        .await;
        assert_eq!(s, StatusCode::NO_CONTENT);
    }
    // Eine negative Stelle löscht nichts
    let (s, _) = call(
        &ctx,
        "DELETE",
        &format!("{list}/tracks/-1"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);
    call(
        &ctx,
        "DELETE",
        &format!("{list}/tracks/0"),
        Some(&admin),
        None,
    )
    .await;
    let (_, detail) = call(&ctx, "GET", &list, Some(&admin), None).await;
    assert_eq!(
        (&detail["name"], detail["tracks"].as_array().unwrap().len()),
        (&json!("Autofahrt"), 1)
    );
    let (s, _) = call(
        &ctx,
        "POST",
        "/api/v1/music/playlists",
        Some(&admin),
        Some(json!({"name": " "})),
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST);
    call(
        &ctx,
        "POST",
        "/api/v1/users",
        Some(&admin),
        Some(json!({"username": "gast", "password": "geheim123"})),
    )
    .await;
    let (_, tokens) = login(&ctx, "gast", "geheim123").await;
    let guest = tokens["access_token"].as_str().unwrap();
    // Den Ordner sehen nur Admins
    let (_, mine) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(mine["folder"], "Serien/Akte X (1993)");
    let (_, theirs) = call(&ctx, "GET", &uri, Some(guest), None).await;
    assert!(theirs.get("folder").is_none(), "{theirs}");
    // Cover auf der Titelseite: von Haus aus an, je Bibliothek abschaltbar
    assert_eq!(mine["show_poster"], true);
    let lib = format!("/api/v1/libraries/{shows}");
    let (s, _) = call(
        &ctx,
        "PUT",
        &lib,
        Some(guest),
        Some(json!({"show_poster": false})),
    )
    .await;
    assert_eq!(s, StatusCode::FORBIDDEN);
    let (s, _) = call(
        &ctx,
        "PUT",
        &lib,
        Some(&admin),
        Some(json!({"show_poster": false})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, mine) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(mine["show_poster"], false);
    let (_, libraries) = call(&ctx, "GET", "/api/v1/libraries", Some(&admin), None).await;
    assert!(
        libraries
            .as_array()
            .unwrap()
            .iter()
            .any(|l| l["id"] == shows && l["show_poster"] == false)
    );
    let (s, _) = call(&ctx, "GET", &list, Some(guest), None).await;
    assert_eq!(s, StatusCode::NOT_FOUND, "fremde Playlist");
    let (_, theirs) = call(&ctx, "GET", "/api/v1/music/playlists", Some(guest), None).await;
    assert_eq!(theirs, json!([]));
    let (_, titles) = call(&ctx, "GET", "/api/v1/titles", Some(guest), None).await;
    assert!(favorite(&titles).is_empty());
    let (s, _) = call(&ctx, "DELETE", &list, Some(&admin), None).await;
    assert_eq!(s, StatusCode::NO_CONTENT);

    // Suche über alles
    let (s, v) = call(&ctx, "GET", "/api/v1/search?q=akte", Some(&admin), None).await;
    assert_eq!(s, StatusCode::OK, "{v}");
    // Die zweite Serie trägt dieselbe NFO und damit denselben Namen
    assert!(
        v["titles"]
            .as_array()
            .unwrap()
            .iter()
            .any(|t| t["id"] == show)
    );
    let (_, v) = call(&ctx, "GET", "/api/v1/search?q=leben", Some(&admin), None).await;
    assert_eq!(
        (&v["episodes"][0]["show"], &v["episodes"][0]["season"]),
        (&t["title"], &json!(11))
    );
    let (_, v) = call(&ctx, "GET", "/api/v1/search?q=anderson", Some(&admin), None).await;
    assert_eq!(
        (
            &v["people"][0]["name"],
            &v["people"][0]["titles"],
            &v["people"][0]["title_id"]
        ),
        (&json!("Gillian Anderson"), &json!(1), &json!(show))
    );
    let (_, v) = call(&ctx, "GET", "/api/v1/search?q=spiegel", Some(&admin), None).await;
    assert_eq!(
        (&v["tracks"][0]["title"], &v["tracks"][0]["album"]),
        // Der Name kommt seit dem Abgleich oben von MusicBrainz
        (&json!("Spiegelsee (Remaster)"), &json!("Blaue Stunde"))
    );
    let (_, v) = call(&ctx, "GET", "/api/v1/search?q=vektor", Some(&admin), None).await;
    assert_eq!(v["albums"][0]["name"], "Blaue Stunde");
    // Platzhalter des Nutzers sind Text, kein Muster
    let (_, v) = call(&ctx, "GET", "/api/v1/search?q=%25", Some(&admin), None).await;
    assert_eq!(v["titles"], json!([]));
    let (s, _) = call(&ctx, "GET", "/api/v1/search?q=x", None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn loose_search_name_before_title_and_ratings_round() {
    let seen = Seen::default();
    let base = sources(seen.clone()).await;
    let dir = tempfile::tempdir().unwrap();
    let media = dir.path().join("media");
    let kevin_dir = "Filme/Kevin allein zuhaus (1990)";
    put(&media, &format!("{kevin_dir}/Kevin.mkv"), VIDEO);
    put(
        &media,
        "Filme/Jean Paul Belmondo - Der Profi (1981)/Der Profi.mkv",
        VIDEO,
    );
    put(
        &media,
        "Filme/Hans Wurst - Der Profi (1981)/Der Profi.mkv",
        VIDEO,
    );
    let ctx = ctx_with(dir, &base).await;
    let admin = admin_token(&ctx).await;
    library(&ctx, &admin, "Filme", "movies").await;
    idle(&ctx, &admin, "auto_match").await;
    let kevin = title_id(&ctx, &admin, "Kevin allein zuhaus").await;
    // So steht der Titel nach einer alten NFO in der Datenbank: mit dem Jahr dahinter
    sqlx::query("UPDATE titles SET title = 'Kevin allein zuhaus (1990)' WHERE id = ?")
        .bind(kevin)
        .execute(&ctx.state.db)
        .await
        .unwrap();
    keys(
        &ctx,
        &admin,
        json!({"tmdb_key": "tmdb-ok", "omdb_key": "omdb-ok"}),
    )
    .await;
    let searched = |seen: &Seen| -> Vec<String> {
        let mut list = seen.lock().unwrap();
        let found = list
            .iter()
            .filter_map(|s| s.strip_prefix("tmdb-suche ").map(str::to_owned))
            .collect();
        list.retain(|s| !s.starts_with("tmdb-suche "));
        found
    };

    // Suche von Hand: Das Jahr geht getrennt mit, weitere Schreibweisen folgen von selbst
    let uri = format!("/api/v1/titles/{kevin}");
    let (_, v) = call(&ctx, "GET", &format!("{uri}/match"), Some(&admin), None).await;
    assert_eq!(v["query"], "Kevin allein zuhaus", "{v}");
    assert_eq!(v["candidates"][0]["id"], "771", "{v}");
    assert_eq!(
        searched(&seen),
        [
            "Kevin allein zuhaus|1990",
            "Kevin allein zuhaus|",
            "Kevin allein|"
        ]
    );
    // Getippt mit „(Jahr)“: abgetrennt, und es gilt vor dem Jahr, das die App mitschickt.
    // Eine Zahl ohne Klammern bleibt Titel.
    let (_, v) = call(
        &ctx,
        "GET",
        &format!("{uri}/match?q=Kevin%20allein%20(1990)&year=1985"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(v["candidates"][0]["id"], "771", "{v}");
    assert_eq!(searched(&seen), ["Kevin allein|1990"]);
    let (_, v) = call(
        &ctx,
        "GET",
        &format!("{uri}/match?q=Blade%20Runner%202049&year=2017"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(v["candidates"], json!([]));
    assert_eq!(
        searched(&seen),
        [
            "Blade Runner 2049|2017",
            "Blade Runner 2049|",
            "Blade Runner|"
        ]
    );

    // Bildauswahl vor dem Übernehmen: Die Nummer des gewählten Treffers zählt
    let images = format!("{uri}/images?kind=poster");
    let (s, v) = call(&ctx, "GET", &images, Some(&admin), None).await;
    assert_eq!((s, &v["pictures"]), (StatusCode::OK, &json!([])), "{v}");
    let (_, v) = call(
        &ctx,
        "GET",
        &format!("{images}&tmdb_id=771"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(v["pictures"].as_array().unwrap().len(), 1, "{v}");
    assert!(
        v["pictures"][0]["url"]
            .as_str()
            .unwrap()
            .ends_with("/kevin.png")
    );
    let (_, v) = call(
        &ctx,
        "GET",
        &format!("{images}&tmdb_id=771%2F..%2F603"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(v["pictures"], json!([]), "keine Nummer: {v}");

    // Automatisch: Kevin über die kürzere Schreibweise, der Profi über den Teil nach dem
    // Strich. Belmondo spielt mit, Hans Wurst nicht: Der bleibt ein Vorschlag.
    let done = wait_task(&ctx, &admin, "auto_match").await;
    assert_eq!(
        (&done["error"], &done["done"], &done["skipped"]),
        (&Value::Null, &json!(3), &json!(1)),
        "{done}"
    );
    let (_, t) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(t["plot"], "Kevin bleibt allein zurück.", "{t}");
    assert_eq!(t["ratings"], json!({"tmdb": 7.4}), "ohne OMDb: {t}");
    let profi = title_id(&ctx, &admin, "Jean Paul Belmondo - Der Profi").await;
    let (_, t) = call(
        &ctx,
        "GET",
        &format!("/api/v1/titles/{profi}"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(t["plot"], "Ein Agent kehrt zurück.", "{t}");
    let (_, review) = call(
        &ctx,
        "GET",
        "/api/v1/auto-match/review?tab=unsure",
        Some(&admin),
        None,
    )
    .await;
    let review = review["items"].as_array().unwrap();
    assert_eq!(review.len(), 1, "{review:?}");
    assert_eq!(
        (
            &review[0]["title"],
            &review[0]["reason"],
            &review[0]["best"]["id"]
        ),
        (
            &json!("Hans Wurst - Der Profi"),
            &json!("part"),
            &json!("772")
        ),
        "{review:?}"
    );

    // Bewertungen: Der Profi geht durch, bei Kevin meldet OMDb das Tageslimit. Die Runde
    // hält an und bleibt offen.
    assert_eq!(wait_task(&ctx, &admin, "files").await["error"], Value::Null);
    let open = || async {
        sqlx::query_scalar::<_, i64>("SELECT COUNT(*) FROM settings WHERE key = 'ratings_round'")
            .fetch_one(&ctx.state.db)
            .await
            .unwrap()
    };
    let paused = wait_task(&ctx, &admin, "ratings").await;
    assert_eq!(
        (&paused["error"], &paused["done"], &paused["total"]),
        (&json!("omdb_limit"), &json!(1), &json!(2)),
        "{paused}"
    );
    assert_eq!(open().await, 1);
    // Nach einem Neustart zeigt die Liste denselben Stand: pausiert, nicht „nie gelaufen“
    ctx.state.tasks.lock().unwrap().remove("ratings");
    couchowl::routes::tasks::restore(&ctx.state).await;
    let back = ctx
        .state
        .tasks
        .lock()
        .unwrap()
        .get("ratings")
        .cloned()
        .unwrap();
    assert_eq!(
        (back.error.as_deref(), back.done, back.total, back.running),
        (Some("omdb_limit"), 1, 2, false)
    );
    assert!(back.finished.is_some());
    // Am nächsten Tag geht sie dort weiter und schreibt auch die Metadaten-Datei
    note(&seen, OMDB_OPEN);
    let done = wait_task(&ctx, &admin, "ratings").await;
    assert_eq!(
        (&done["error"], &done["done"], &done["total"]),
        (&Value::Null, &json!(2), &json!(2)),
        "{done}"
    );
    assert_eq!(open().await, 0);
    let (_, t) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(
        t["ratings"],
        json!({"imdb": 7.7, "metacritic": 63.0, "rt": 66.0, "tmdb": 7.4}),
        "{t}"
    );
    let file = std::fs::read_to_string(media.join(kevin_dir).join("couchowl.json")).unwrap();
    assert!(file.contains("\"imdb\""), "{file}");
}

#[tokio::test]
async fn years_come_from_the_source_unless_locked() {
    let seen = Seen::default();
    let base = sources(seen.clone()).await;
    let dir = tempfile::tempdir().unwrap();
    let media = dir.path().join("media");
    // Das Jahr im Ordnernamen stimmt nicht
    put(&media, "Filme/Kevin allein zuhaus (1988)/Kevin.mkv", VIDEO);
    put(&media, "Filme/Der Profi (1985)/Der Profi.mkv", VIDEO);
    let ctx = ctx_with(dir, &base).await;
    let admin = admin_token(&ctx).await;
    library(&ctx, &admin, "Filme", "movies").await;
    idle(&ctx, &admin, "auto_match").await;
    keys(&ctx, &admin, json!({"tmdb_key": "tmdb-ok"})).await;
    let kevin = title_id(&ctx, &admin, "Kevin allein zuhaus").await;
    let profi = title_id(&ctx, &admin, "Der Profi").await;
    // So stehen früher abgeglichene Titel da: Nummer ja, Jahr aus dem Ordner, nie nachgesehen.
    // Beim Profi hat der Verwalter das Jahr gesperrt.
    sqlx::query(
        "UPDATE titles SET matched_at = 1, year_checked = NULL,
            tmdb_id = CASE id WHEN ? THEN '771' ELSE '772' END,
            locked = CASE id WHEN ? THEN '[\"year\"]' ELSE '[]' END",
    )
    .bind(kevin)
    .bind(profi)
    .execute(&ctx.state.db)
    .await
    .unwrap();
    assert!(couchowl::meta::years::pending(&ctx.state.db).await.unwrap());
    let task = wait_task(&ctx, &admin, "years").await;
    assert_eq!(
        (&task["error"], &task["done"], &task["total"]),
        (&Value::Null, &json!(2), &json!(2)),
        "{task}"
    );
    let years: Vec<(i64, Option<i64>, bool)> =
        sqlx::query_as("SELECT id, year, year_checked IS NOT NULL FROM titles ORDER BY id")
            .fetch_all(&ctx.state.db)
            .await
            .unwrap();
    let year_of = |id| {
        years
            .iter()
            .find(|y| y.0 == id)
            .map(|y| (y.1, y.2))
            .unwrap()
    };
    assert_eq!(year_of(kevin), (Some(1990), true));
    assert_eq!(year_of(profi), (Some(1985), true));
    assert!(!couchowl::meta::years::pending(&ctx.state.db).await.unwrap());
}

#[tokio::test]
async fn confirmed_matches_and_the_helper_overwrite_and_show_new_pictures() {
    let seen = Seen::default();
    let base = sources(seen.clone()).await;
    let dir = tempfile::tempdir().unwrap();
    let media = dir.path().join("media");
    // Beide Ordner haben ein eigenes Bild, das beim Anzeigen sonst Vorrang hätte
    put(&media, "Filme/Kevin allein zuhaus (1990)/Kevin.mkv", VIDEO);
    std::fs::write(
        media.join("Filme/Kevin allein zuhaus (1990)/folder.jpg"),
        png(),
    )
    .unwrap();
    put(&media, "Filme/Der Profi (1981)/Der Profi.mkv", VIDEO);
    std::fs::write(media.join("Filme/Der Profi (1981)/folder.jpg"), png()).unwrap();
    let ctx = ctx_with(dir, &base).await;
    let admin = admin_token(&ctx).await;
    library(&ctx, &admin, "Filme", "movies").await;
    idle(&ctx, &admin, "auto_match").await;
    keys(&ctx, &admin, json!({"tmdb_key": "tmdb-ok"})).await;
    let kevin = title_id(&ctx, &admin, "Kevin allein zuhaus").await;
    let profi = title_id(&ctx, &admin, "Der Profi").await;
    let row = async |id: i64| -> (String, Option<String>, Option<String>, String) {
        sqlx::query_as("SELECT title, plot, poster_dl, locked FROM titles WHERE id = ?")
            .bind(id)
            .fetch_one(&ctx.state.db)
            .await
            .unwrap()
    };

    // „Passt“: Titel und Cover werden überschrieben, auch wenn das Feld „Titel“ in den
    // Einstellungen aus ist; das neue Cover gilt als gewählt, sonst gewänne folder.jpg
    sqlx::query("UPDATE titles SET title = 'hp7', matched_at = NULL WHERE id = ?")
        .bind(kevin)
        .execute(&ctx.state.db)
        .await
        .unwrap();
    let best = json!({"source": "tmdb", "id": "603", "title": "Matrix",
        "year": 1999, "image": null, "score": 80});
    sqlx::query(
        "INSERT INTO auto_review (title_id, reason, best, created_at) VALUES (?, 'close', ?, 0)",
    )
    .bind(kevin)
    .bind(best.to_string())
    .execute(&ctx.state.db)
    .await
    .unwrap();
    let (s, v) = call(
        &ctx,
        "POST",
        &format!("/api/v1/auto-match/review/{kevin}/accept"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT, "{v}");
    let (title, plot, poster_dl, locked) = row(kevin).await;
    assert_eq!(title, "Matrix");
    assert_eq!(
        plot.as_deref(),
        Some("Ein Hacker erfährt, dass seine Welt eine Simulation ist.")
    );
    assert!(poster_dl.is_some());
    assert_eq!(locked, r#"["cover"]"#);

    // Helfer „Alles neu laden“: überschreibt alles, auch Gesperrtes; die Schlösser bleiben
    sqlx::query(
        "UPDATE titles SET title = 'hp8', plot = 'alt', poster_dl = NULL, matched_at = 1,
            tmdb_id = '772', locked = '[\"title\",\"plot\"]' WHERE id = ?",
    )
    .bind(profi)
    .execute(&ctx.state.db)
    .await
    .unwrap();
    let task = wait_task(&ctx, &admin, "refresh").await;
    assert_eq!(
        (&task["error"], &task["done"], &task["total"]),
        (&Value::Null, &json!(2), &json!(2)),
        "{task}"
    );
    let (title, plot, _, locked) = row(profi).await;
    assert_eq!(title, "Der Profi");
    assert_eq!(plot.as_deref(), Some("Ein Agent kehrt zurück."));
    assert_eq!(locked, r#"["title","plot"]"#);
    // Der andere bekommt dieselben Angaben noch einmal; sein Cover bleibt gewählt
    let (title, _, poster_dl, locked) = row(kevin).await;
    assert_eq!(title, "Matrix");
    assert!(poster_dl.is_some());
    assert!(locked.contains("cover"), "{locked}");
}

#[tokio::test]
async fn own_copies_of_the_image_store_give_way_without_a_lock() {
    let seen = Seen::default();
    let base = sources(seen.clone()).await;
    let dir = tempfile::tempdir().unwrap();
    let media = dir.path().join("media");
    // Die Kopie, die „Bilder in den Medienordnern speichern“ selbst geschrieben hätte
    let folder = "Filme/Kevin allein zuhaus (1990)";
    put(&media, &format!("{folder}/Kevin.mkv"), VIDEO);
    // Anders als das Bild der Quelle (gleiches PNG, angehängte Bytes stören es nicht)
    let old = [png(), b"alt".to_vec()].concat();
    std::fs::write(media.join(folder).join("poster.jpg"), &old).unwrap();
    let ctx = ctx_with(dir, &base).await;
    let admin = admin_token(&ctx).await;
    library(&ctx, &admin, "Filme", "movies").await;
    idle(&ctx, &admin, "auto_match").await;
    keys(&ctx, &admin, json!({"tmdb_key": "tmdb-ok"})).await;
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/settings/media-images",
        Some(&admin),
        Some(json!({"enabled": true})),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    idle(&ctx, &admin, "media_images").await;
    let kevin = title_id(&ctx, &admin, "Kevin allein zuhaus").await;
    sqlx::query("UPDATE titles SET matched_at = NULL WHERE id = ?")
        .bind(kevin)
        .execute(&ctx.state.db)
        .await
        .unwrap();
    let best = json!({"source": "tmdb", "id": "603", "title": "Matrix",
        "year": 1999, "image": null, "score": 80});
    sqlx::query(
        "INSERT INTO auto_review (title_id, reason, best, created_at) VALUES (?, 'close', ?, 0)",
    )
    .bind(kevin)
    .bind(best.to_string())
    .execute(&ctx.state.db)
    .await
    .unwrap();
    let (s, v) = call(
        &ctx,
        "POST",
        &format!("/api/v1/auto-match/review/{kevin}/accept"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT, "{v}");
    let (poster, poster_dl, locked): (Option<String>, Option<String>, String) =
        sqlx::query_as("SELECT poster, poster_dl, locked FROM titles WHERE id = ?")
            .bind(kevin)
            .fetch_one(&ctx.state.db)
            .await
            .unwrap();
    // Kein Schloss; die Ablage hat das neue Bild an die Stelle der alten Kopie geschrieben
    assert!(!locked.contains("cover"), "{locked}");
    // Pfad ab dem Ordner der Bibliothek; die Endung folgt dem geladenen Bild
    let shown = poster.unwrap();
    assert!(
        shown.starts_with("Kevin allein zuhaus (1990)/poster."),
        "{shown}"
    );
    let stored = couchowl::meta::images::dir(&ctx.state).join(poster_dl.unwrap());
    let written = std::fs::read(media.join("Filme").join(&shown)).unwrap();
    assert_eq!(written, std::fs::read(stored).unwrap());
    assert_ne!(written, old);
}
