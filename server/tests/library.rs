//! Bibliotheken anlegen und einlesen, wie es auf der NAS aussieht: Ordner anderer Anbieter mit NFO,
//! Bildern und den Zusatzordnern der Synology.

mod common;

use axum::http::{StatusCode, header};
use common::*;
use serde_json::{Value, json};
use std::path::Path;

const HOME: Option<&str> = Some("192.168.178.20");

fn testdata(name: &str) -> String {
    format!("{}/../testdata/{name}", env!("CARGO_MANIFEST_DIR"))
}

/// Legt ein einfarbiges Bild an, damit der Server eine Farbe findet.
fn picture(root: &Path, path: &str, rgb: [u8; 3]) {
    let file = root.join(path);
    std::fs::create_dir_all(file.parent().unwrap()).unwrap();
    image::RgbImage::from_pixel(20, 30, image::Rgb(rgb))
        .save(file)
        .unwrap();
}

fn put(root: &Path, path: &str, from: Option<&str>) {
    let file = root.join(path);
    std::fs::create_dir_all(file.parent().unwrap()).unwrap();
    match from {
        Some(source) => std::fs::copy(testdata(source), file).map(|_| ()),
        None => std::fs::write(file, b"bild"),
    }
    .unwrap();
}

fn media(ctx: &Ctx) -> std::path::PathBuf {
    let root = ctx.dir.path().join("media");
    const VIDEO: Option<&str> = Some("media/sample.mkv");
    let slave = "Filme/12 Years a Slave (2013)";
    put(
        &root,
        &format!("{slave}/12 Years a Slave (2013).mkv"),
        VIDEO,
    );
    put(&root, &format!("{slave}/movie.nfo"), Some("nfo/movie.nfo"));
    put(&root, &format!("{slave}/folder.jpg"), None);
    put(&root, &format!("{slave}/backdrop.jpg"), None);
    // Vorschaubilder der Synology sind kein Film
    put(&root, &format!("{slave}/@eaDir/vorschau.mkv"), VIDEO);
    put(
        &root,
        "Filme/Rostrot (2022) [tmdbid-999]/Rostrot.mkv",
        VIDEO,
    );
    put(
        &root,
        "Filme/Rostrot (2022) [tmdbid-999]/Rostrot-trailer.mkv",
        VIDEO,
    );
    put(&root, "Filme/Lose Datei (2020).mp4", VIDEO);
    // Untertitel als eigene Dateien: Text neben dem Film, VobSub in „Subs“
    let red = root.join("Filme/Rostrot (2022) [tmdbid-999]");
    std::fs::create_dir_all(red.join("Subs")).unwrap();
    std::fs::write(
        red.join("Rostrot.de.srt"),
        "1\n00:00:01,000 --> 00:00:02,000\nHallo\n",
    )
    .unwrap();
    std::fs::write(
        red.join("Subs/rr.idx"),
        "size: 720x576\nid: en, index: 0\ntimestamp: 00:00:01:000, filepos: 000000000\n",
    )
    .unwrap();
    std::fs::write(red.join("Subs/rr.sub"), b"vobsub").unwrap();
    picture(
        &root,
        "Filme/Rostrot (2022) [tmdbid-999]/backdrop.png",
        [214, 92, 52],
    );
    put(&root, "Filme/Leerer Ordner/notiz.txt", None);

    let akte = "Serien/Akte X (1993)";
    put(&root, &format!("{akte}/tvshow.nfo"), Some("nfo/tvshow.nfo"));
    put(&root, &format!("{akte}/folder.jpg"), None);
    put(&root, &format!("{akte}/season01-poster.jpg"), None);
    put(&root, &format!("{akte}/Staffel 11/poster.jpg"), None);
    put(
        &root,
        &format!("{akte}/Staffel 11/Akte X S11E02.mkv"),
        VIDEO,
    );
    put(
        &root,
        &format!("{akte}/Staffel 11/Akte X S11E02.nfo"),
        Some("nfo/episode.nfo"),
    );
    put(
        &root,
        &format!("{akte}/Staffel 11/Akte X S11E02-thumb.jpg"),
        None,
    );
    put(&root, &format!("{akte}/Staffel 11/Folge 3.mkv"), VIDEO);
    put(&root, &format!("{akte}/Season 01/Akte X 1x01.avi"), VIDEO);
    put(&root, &format!("{akte}/Staffel 11/ohne nummer.mkv"), VIDEO);
    root
}

async fn add(ctx: &Ctx, admin: &str, name: &str, kind: &str, path: &str) -> (StatusCode, Value) {
    call(
        ctx,
        "POST",
        "/api/v1/libraries",
        Some(admin),
        Some(json!({"name": name, "kind": kind, "path": path})),
    )
    .await
}

/// Wartet, bis das Einlesen im Hintergrund fertig ist, und liefert die Bibliothek.
async fn scanned(ctx: &Ctx, token: &str, id: i64) -> Value {
    for _ in 0..200 {
        let (_, all) = call(ctx, "GET", "/api/v1/libraries", Some(token), None).await;
        let library = all
            .as_array()
            .unwrap()
            .iter()
            .find(|l| l["id"] == id)
            .unwrap()
            .clone();
        if library["scan"]["running"] == false {
            return library;
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }
    panic!("Einlesen wird nicht fertig");
}

async fn rescan(ctx: &Ctx, admin: &str, id: i64) -> Value {
    let (s, _) = call(
        ctx,
        "POST",
        &format!("/api/v1/libraries/{id}/scan"),
        Some(admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::ACCEPTED);
    scanned(ctx, admin, id).await
}

async fn titles(ctx: &Ctx, token: &str) -> Vec<Value> {
    let (s, v) = call(ctx, "GET", "/api/v1/titles", Some(token), None).await;
    assert_eq!(s, StatusCode::OK);
    v.as_array().unwrap().clone()
}

#[tokio::test]
async fn movies_shows_images_and_files() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    let root = media(&ctx);

    // Nur Ordner unterhalb des Medienordners; nur der Verwalter
    for path in [
        "",
        "/",
        "../data",
        "Filme/../../data",
        "Gibt es nicht",
        "Filme/Lose Datei (2020).mp4",
    ] {
        let (s, v) = add(&ctx, &admin, "Böse", "movies", path).await;
        assert_eq!(
            (s, v["code"].as_str()),
            (StatusCode::BAD_REQUEST, Some("invalid_path")),
            "{path}"
        );
    }
    let (s, _) = add(&ctx, &admin, "Filme", "musik", "Filme").await;
    assert_eq!(s, StatusCode::BAD_REQUEST);
    let (s, v) = call(&ctx, "GET", "/api/v1/libraries/folders", Some(&admin), None).await;
    assert_eq!(
        (s, &v["folders"]),
        (StatusCode::OK, &json!(["Filme", "Serien"]))
    );

    let (s, v) = add(&ctx, &admin, "Filme", "movies", "/Filme/").await;
    assert_eq!(
        (s, v["path"].as_str()),
        (StatusCode::CREATED, Some("Filme"))
    );
    let movies = v["id"].as_i64().unwrap();
    let (s, v) = add(&ctx, &admin, "Nochmal", "movies", "Filme").await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::CONFLICT, Some("already_exists"))
    );
    let (_, v) = add(&ctx, &admin, "Serien", "shows", "Serien").await;
    let shows = v["id"].as_i64().unwrap();

    let library = scanned(&ctx, &admin, movies).await;
    assert_eq!(library["scan"]["error"], Value::Null);
    assert_eq!(
        (&library["titles"], &library["scan"]["files"]),
        (&json!(3), &json!(3))
    );
    // Beide gleich nacheinander angelegt: Sie lesen der Reihe nach ein, keine bricht ab
    let library = scanned(&ctx, &admin, shows).await;
    assert_eq!(library["scan"]["error"], Value::Null);
    assert_eq!(
        (&library["titles"], &library["scan"]["files"]),
        (&json!(1), &json!(3))
    );
    assert_eq!(library["scan"]["unrecognized"], json!(1));
    let (s, v) = call(
        &ctx,
        "GET",
        &format!("/api/v1/libraries/{shows}/skipped"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        (s, v),
        (
            StatusCode::OK,
            json!([{"path": "Akte X (1993)/Staffel 11/ohne nummer.mkv", "reason": "no_episode"}])
        )
    );

    // Ein gewöhnliches Konto sieht die Titel, darf aber nichts verwalten
    call(
        &ctx,
        "POST",
        "/api/v1/users",
        Some(&admin),
        Some(json!({"username": "mara", "password": "geheim123"})),
    )
    .await;
    let (_, mara) = login(&ctx, "mara", "geheim123").await;
    let mara = mara["access_token"].as_str().unwrap();
    let (s, _) = add(&ctx, mara, "Meins", "movies", "Serien").await;
    assert_eq!(s, StatusCode::FORBIDDEN);
    let (s, _) = call(&ctx, "GET", "/api/v1/titles", None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);

    let all = titles(&ctx, mara).await;
    let names: Vec<&str> = all.iter().map(|t| t["title"].as_str().unwrap()).collect();
    assert_eq!(
        names,
        [
            "12 Years a Slave",
            "Akte X - Die unheimlichen Fälle des FBI",
            "Lose Datei",
            "Rostrot"
        ]
    );
    let id = |name: &str| {
        all.iter().find(|t| t["title"] == name).unwrap()["id"]
            .as_i64()
            .unwrap()
    };

    // Film mit NFO: Angaben aus der NFO, Bilder vom Ordner
    let uri = format!("/api/v1/titles/{}", id("12 Years a Slave"));
    let (_, film) = call(&ctx, "GET", &uri, Some(mara), None).await;
    assert_eq!(
        (
            &film["year"],
            &film["age"],
            &film["runtime_min"],
            &film["tmdb_id"]
        ),
        (&json!(2013), &json!(12), &json!(134), &json!("76203"))
    );
    assert_eq!(film["genres"], json!(["Drama", "Historie"]));
    assert_eq!(
        (&film["has_poster"], &film["has_backdrop"]),
        (&json!(true), &json!(true))
    );
    assert_eq!(film["has_plot"], true);
    // „bild“ ist kein lesbares Bild: keine Farbe, aber auch kein Fehler
    assert_eq!(film["color"], Value::Null);
    if library["scan"]["ffprobe"] == true {
        // Größtes Bild unter den Dateien, für die Marken „4K“ und „HD“
        assert_eq!(
            (&film["video_width"], &film["video_height"]),
            (&json!(320), &json!(180))
        );
    }
    let files = film["files"].as_array().unwrap();
    assert_eq!(files.len(), 1);
    assert_eq!(files[0]["name"], "12 Years a Slave (2013).mkv");
    if library["scan"]["ffprobe"] == true {
        let media = &files[0]["media"];
        assert_eq!(
            (&media["video"]["width"], &media["audio"][0]["language"]),
            (&json!(320), &json!("ger"))
        );
    }

    // Ohne NFO: Name, Jahr und ID aus dem Ordnernamen; der Trailer ist keine Fassung
    let (_, film) = call(
        &ctx,
        "GET",
        &format!("/api/v1/titles/{}", id("Rostrot")),
        Some(mara),
        None,
    )
    .await;
    assert_eq!(
        (&film["year"], &film["tmdb_id"], &film["age"]),
        (&json!(2022), &json!("999"), &Value::Null)
    );
    assert_eq!(film["files"].as_array().unwrap().len(), 1);
    assert_eq!(
        (&film["has_poster"], &film["has_plot"]),
        (&json!(false), &json!(false))
    );
    // Ohne Plakat kommt die Farbe vom Hintergrundbild
    assert_eq!(film["color"], "#D65C34");
    if library["scan"]["ffprobe"] == true {
        // Die eigenen Untertitel-Dateien stehen hinter den Spuren der Datei
        let file = &film["files"][0];
        let subs = file["media"]["subtitles"].as_array().unwrap();
        // Nach Pfad: „Rostrot.de.srt“ vor „Subs/rr.idx“
        let (text, first) = (subs.len() - 2, subs.len() - 1);
        assert_eq!(
            subs[text..],
            [
                json!({"codec": "subrip", "language": "ger", "title": null,
                       "forced": false, "external": true}),
                json!({"codec": "dvd_subtitle", "language": "eng", "title": null,
                       "forced": false, "external": true}),
            ]
        );
        let base = format!("/api/v1/files/{}/subtitles", file["id"]);
        let (s, _, idx) = fetch(
            &ctx,
            None,
            &format!("{base}/{first}/sub.idx"),
            Some(mara),
            None,
        )
        .await;
        assert_eq!(s, StatusCode::OK);
        assert!(String::from_utf8(idx).unwrap().contains("id: en"));
        let (s, _, sub) = fetch(
            &ctx,
            None,
            &format!("{base}/{first}/sub.sub"),
            Some(mara),
            None,
        )
        .await;
        assert_eq!((s, sub.as_slice()), (StatusCode::OK, b"vobsub".as_slice()));
        // Ein Textuntertitel ist keine VobSub-Datei, und VobSub kein WebVTT
        let (s, _, _) = fetch(
            &ctx,
            None,
            &format!("{base}/{text}/sub.idx"),
            Some(mara),
            None,
        )
        .await;
        assert_eq!(s, StatusCode::BAD_REQUEST);
        let (s, _, _) = fetch(&ctx, None, &format!("{base}/{first}"), Some(mara), None).await;
        assert_eq!(s, StatusCode::BAD_REQUEST);
        let (s, _, vtt) = fetch(&ctx, None, &format!("{base}/{text}"), Some(mara), None).await;
        if s != StatusCode::SERVICE_UNAVAILABLE {
            assert_eq!(s, StatusCode::OK);
            let vtt = String::from_utf8(vtt).unwrap();
            assert!(vtt.starts_with("WEBVTT") && vtt.contains("Hallo"), "{vtt}");
        }
        let (s, _, _) = fetch(
            &ctx,
            None,
            &format!("{base}/{}", first + 1),
            Some(mara),
            None,
        )
        .await;
        assert_eq!(s, StatusCode::NOT_FOUND);
    }

    // Trailer-Schalter: von Haus aus beide aus, nur der Verwalter ändert sie
    assert_eq!(
        (&film["youtube_trailers"], &film["local_trailers"]),
        (&json!(false), &json!(false))
    );
    const TRAILERS: &str = "/api/v1/settings/trailers";
    let on = json!({"youtube": true, "local": true});
    let (s, _) = call(&ctx, "PUT", TRAILERS, Some(mara), Some(on.clone())).await;
    assert_eq!(s, StatusCode::FORBIDDEN);
    let (s, v) = call(&ctx, "PUT", TRAILERS, Some(&admin), Some(on.clone())).await;
    assert_eq!((s, &v), (StatusCode::OK, &on));
    let (s, _) = call(
        &ctx,
        "PUT",
        TRAILERS,
        Some(&admin),
        Some(json!({"youtube": true, "vimeo": true})),
    )
    .await;
    assert_eq!(s, StatusCode::UNPROCESSABLE_ENTITY);
    let (_, v) = call(&ctx, "GET", TRAILERS, Some(&admin), None).await;
    assert_eq!(v, on);
    let (_, film) = call(
        &ctx,
        "GET",
        &format!("/api/v1/titles/{}", id("Rostrot")),
        Some(mara),
        None,
    )
    .await;
    assert_eq!(
        (&film["youtube_trailers"], &film["local_trailers"]),
        (&json!(true), &json!(true))
    );

    // Serie: Staffeln in Reihenfolge, Folge aus dem Dateinamen oder aus Ordner und „Folge 3“
    let uri = format!(
        "/api/v1/titles/{}",
        id("Akte X - Die unheimlichen Fälle des FBI")
    );
    let (_, show) = call(&ctx, "GET", &uri, Some(mara), None).await;
    assert_eq!(
        (&show["kind"], &show["age"], &show["tvdb_id"]),
        (&json!("show"), &json!(16), &json!("77398"))
    );
    assert_eq!(show["files"], json!([]));
    let seasons = show["seasons"].as_array().unwrap();
    assert_eq!(
        (&seasons[0]["season"], &seasons[1]["season"]),
        (&json!(1), &json!(11))
    );
    let eleven = seasons[1]["episodes"].as_array().unwrap();
    assert_eq!(
        (&eleven[0]["episode"], &eleven[1]["episode"]),
        (&json!(2), &json!(3))
    );
    assert_eq!(eleven[0]["name"], "Dieses Leben, jenes Leben");
    assert_eq!(
        (&eleven[0]["aired"], &eleven[0]["has_thumb"]),
        (&json!("2018-01-09"), &json!(true))
    );
    assert_eq!(
        (&eleven[1]["name"], &eleven[1]["has_thumb"]),
        (&Value::Null, &json!(false))
    );
    let episode = eleven[0]["id"].as_i64().unwrap();
    let file = eleven[0]["files"][0]["id"].as_i64().unwrap();

    // Bilder: nur angemeldet, richtige Art, fehlendes Bild ist 404
    let poster = format!("/api/v1/titles/{}/poster", id("12 Years a Slave"));
    let (s, _, _) = fetch(&ctx, None, &poster, None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
    let (s, headers, body) = fetch(&ctx, None, &poster, Some(mara), None).await;
    assert_eq!((s, body.as_slice()), (StatusCode::OK, &b"bild"[..]));
    assert_eq!(headers[header::CONTENT_TYPE], "image/jpeg");
    assert_eq!(headers[header::CACHE_CONTROL], "private, no-cache");
    // Fragt der Browser nach, ob er sein Bild behalten darf, ist „unverändert“ kein Fehler
    let check = axum::http::Request::get(&poster)
        .header(header::AUTHORIZATION, format!("Bearer {mara}"))
        .header(header::IF_NONE_MATCH, headers[header::ETAG].clone())
        .body(axum::body::Body::empty())
        .unwrap();
    let res = tower::ServiceExt::oneshot(couchowl::app(ctx.state.clone()), check)
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::NOT_MODIFIED);
    // Kein lesbares Bild: Auch mit Breite kommt das Original
    let (s, _, body) = fetch(&ctx, None, &format!("{poster}?w=300"), Some(mara), None).await;
    assert_eq!((s, body.as_slice()), (StatusCode::OK, &b"bild"[..]));
    let (s, _, _) = fetch(
        &ctx,
        None,
        &format!("/api/v1/titles/{}/poster", id("Rostrot")),
        Some(mara),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);
    // Verkleinert wird in den Datenordner, nie größer als das Original (20 × 30)
    let backdrop = format!("/api/v1/titles/{}/backdrop?w=300", id("Rostrot"));
    let (s, headers, body) = fetch(&ctx, None, &backdrop, Some(mara), None).await;
    assert_eq!(
        (s, &headers[header::CONTENT_TYPE]),
        (StatusCode::OK, &"image/jpeg".parse().unwrap())
    );
    assert_eq!(image::load_from_memory(&body).unwrap().width(), 20);
    let stored = std::fs::read_dir(ctx.dir.path().join("data/thumbs/backdrop")).unwrap();
    assert_eq!(stored.count(), 1);
    let (s, _, _) = fetch(
        &ctx,
        None,
        &format!("/api/v1/episodes/{episode}/thumb"),
        Some(mara),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);

    // Die Datei selbst, auch in Teilen (Spulen)
    let stream = format!("/api/v1/files/{file}/stream");
    let (s, _, _) = fetch(&ctx, None, &stream, None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
    let (s, headers, body) = fetch(&ctx, None, &stream, Some(mara), Some("bytes=0-3")).await;
    assert_eq!((s, body.len()), (StatusCode::PARTIAL_CONTENT, 4));
    assert!(
        headers[header::CONTENT_RANGE]
            .to_str()
            .unwrap()
            .starts_with("bytes 0-3/")
    );
    let (s, _, _) = fetch(&ctx, None, "/api/v1/files/99999/stream", Some(mara), None).await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Karte für den Player: öffnet ohne Anmeldung genau diese Datei
    let (s, _) = call(
        &ctx,
        "POST",
        &format!("/api/v1/files/{file}/ticket"),
        None,
        None,
    )
    .await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
    let (s, card) = call(
        &ctx,
        "POST",
        &format!("/api/v1/files/{file}/ticket"),
        Some(mara),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let card = card["ticket"].as_str().unwrap();
    let (s, _, body) = fetch(
        &ctx,
        None,
        &format!("{stream}?ticket={card}"),
        None,
        Some("bytes=0-3"),
    )
    .await;
    assert_eq!((s, body.len()), (StatusCode::PARTIAL_CONTENT, 4));
    let (s, _, _) = fetch(&ctx, None, &format!("{stream}?ticket=falsch"), None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
    let other = seasons[0]["episodes"][0]["files"][0]["id"]
        .as_i64()
        .unwrap();
    assert_ne!(other, file);
    let (s, _, _) = fetch(
        &ctx,
        None,
        &format!("/api/v1/files/{other}/stream?ticket={card}"),
        None,
        None,
    )
    .await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);

    // Umgewandelt: dieselbe Karte, andere Verpackung. Ohne Anmeldung und Karte geht nichts.
    let transcode = format!("/api/v1/files/{file}/transcode");
    let (s, _, _) = fetch(&ctx, None, &transcode, None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
    let (s, _, _) = fetch(
        &ctx,
        None,
        &format!("{transcode}?ticket={card}&audio=9"),
        None,
        None,
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST);
    for (plan, mime, magic) in [
        // Ton neu, Bild unverändert, als MP4 in Stücken
        ("acodec=aac", "video/mp4", &b"ftyp"[..]),
        // Bild neu und kleiner, für die Apps als Matroska
        (
            "video=h264&height=144&container=mkv&start=0.5",
            "video/x-matroska",
            &[0x1A, 0x45, 0xDF, 0xA3][..],
        ),
    ] {
        let (s, headers, body) = fetch(
            &ctx,
            None,
            &format!("{transcode}?ticket={card}&{plan}"),
            None,
            None,
        )
        .await;
        assert_eq!(s, StatusCode::OK, "{plan}");
        assert_eq!(headers[header::CONTENT_TYPE], mime);
        let at = if mime == "video/mp4" { 4 } else { 0 };
        assert_eq!(&body[at..at + 4], magic, "{plan}");
        assert!(body.len() > 1000, "{plan}: {} Bytes", body.len());
    }

    // Textuntertitel für den Browser: dieselbe Karte; die Testdatei hat keinen Untertitel
    let subtitle = format!("/api/v1/files/{file}/subtitles/0");
    let (s, _, _) = fetch(&ctx, None, &subtitle, None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
    // Weder eine Spur noch eine eigene Datei mit dieser Nummer
    let (s, _, _) = fetch(&ctx, None, &format!("{subtitle}?ticket={card}"), None, None).await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Eigenes Cover: nur der Verwalter, nur echte Bilder. Danach gilt es vor dem Bild im
    // Ordner, und der Titel ist für den Abgleich gesperrt.
    let slave = id("12 Years a Slave");
    let upload = |token: &str, bytes: Vec<u8>| {
        let req =
            axum::http::Request::post(format!("/api/v1/titles/{slave}/images/upload?kind=poster"))
                .header(header::AUTHORIZATION, format!("Bearer {token}"))
                .body(axum::body::Body::from(bytes))
                .unwrap();
        let app = couchowl::app(ctx.state.clone());
        async move { tower::ServiceExt::oneshot(app, req).await.unwrap().status() }
    };
    let mut png = Vec::new();
    image::RgbImage::from_pixel(40, 60, image::Rgb([20, 120, 200]))
        .write_to(&mut std::io::Cursor::new(&mut png), image::ImageFormat::Png)
        .unwrap();
    assert_eq!(upload(mara, png.clone()).await, StatusCode::FORBIDDEN);
    assert_eq!(
        upload(&admin, b"kein Bild".to_vec()).await,
        StatusCode::BAD_REQUEST
    );
    assert_eq!(upload(&admin, png.clone()).await, StatusCode::NO_CONTENT);
    let (s, _, body) = fetch(
        &ctx,
        None,
        &format!("/api/v1/titles/{slave}/poster"),
        Some(mara),
        None,
    )
    .await;
    assert_eq!((s, body == png), (StatusCode::OK, true));
    let (_, film) = call(
        &ctx,
        "GET",
        &format!("/api/v1/titles/{slave}"),
        Some(mara),
        None,
    )
    .await;
    assert!(film["locked"].as_array().unwrap().contains(&json!("cover")));
    // Eine fremde Adresse lädt der Server nicht
    let (s, v) = call(
        &ctx,
        "POST",
        &format!("/api/v1/titles/{slave}/images"),
        Some(&admin),
        Some(json!({"kind": "backdrop", "url": "https://example.org/bild.jpg"})),
    )
    .await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::BAD_REQUEST, Some("image_not_loaded"))
    );

    // Cover einer Staffel: eigenes Bild, danach meldet die Serie es bei ihrer Staffel
    let akte = id("Akte X - Die unheimlichen Fälle des FBI");
    let season_upload = |season: &'static str| {
        let req = axum::http::Request::post(format!(
            "/api/v1/titles/{akte}/images/upload?kind=season{season}"
        ))
        .header(header::AUTHORIZATION, format!("Bearer {admin}"))
        .body(axum::body::Body::from(png.clone()))
        .unwrap();
        let app = couchowl::app(ctx.state.clone());
        async move { tower::ServiceExt::oneshot(app, req).await.unwrap().status() }
    };
    // Vor der Wahl gilt das Bild im Ordner der Staffel
    let (_, before) = call(
        &ctx,
        "GET",
        &format!("/api/v1/titles/{akte}"),
        Some(mara),
        None,
    )
    .await;
    assert_eq!(before["seasons"][0]["cover_file"], "season01-poster.jpg");
    assert_eq!(before["seasons"][1]["cover_file"], "poster.jpg");
    assert_eq!(season_upload("").await, StatusCode::BAD_REQUEST);
    assert_eq!(season_upload("&season=11").await, StatusCode::NO_CONTENT);
    let (s, _, body) = fetch(
        &ctx,
        None,
        &format!("/api/v1/titles/{akte}/seasons/11/cover"),
        Some(mara),
        None,
    )
    .await;
    assert_eq!((s, body == png), (StatusCode::OK, true));
    let (_, show) = call(
        &ctx,
        "GET",
        &format!("/api/v1/titles/{akte}"),
        Some(mara),
        None,
    )
    .await;
    let covers: Vec<_> = show["seasons"]
        .as_array()
        .unwrap()
        .iter()
        .map(|s| (s["season"].as_i64().unwrap(), s["has_cover"] == true))
        .collect();
    assert_eq!(covers, [(1, true), (11, true)]);
    // Das gewählte gilt vor dem im Ordner
    assert_eq!(show["seasons"][1]["cover_file"], json!(null));
    let (s, _, _) = fetch(
        &ctx,
        None,
        &format!("/api/v1/titles/{akte}/seasons/1/cover"),
        Some(mara),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    // Das Bild im Ordner nennt die Antwort beim Namen, ein gewähltes nicht
    assert_eq!(film["poster_file"], json!(null));
    assert_eq!(film["backdrop_file"], "backdrop.jpg");
    assert_eq!(show["poster_file"], "folder.jpg");

    // Wo jemand aus der Besetzung sonst noch vorkommt (die Besetzung kommt vom Abgleich)
    sqlx::query(
        "INSERT INTO people (title_id, kind, ord, name, role, episodes)
         VALUES (?, 'actor', 0, ?, ?, 12)",
    )
    .bind(slave)
    .bind("Anthony Katagas")
    .bind("Solomon")
    .execute(&ctx.state.db)
    .await
    .unwrap();
    let (s, person) = call(
        &ctx,
        "GET",
        "/api/v1/people?name=anthony%20katagas",
        Some(mara),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    assert_eq!(person["titles"][0]["id"], slave);
    assert_eq!(person["titles"][0]["role"], "Solomon");
    assert_eq!(person["titles"][0]["episodes"], 12);
    assert_eq!(person["albums"], json!([]));

    // Stand merken: erscheint unter „Weiterschauen“, nur beim eigenen Konto
    let show_id = id("Akte X - Die unheimlichen Fälle des FBI");
    let progress = format!("/api/v1/files/{file}/progress");
    let put = |body: Value| call(&ctx, "PUT", &progress, Some(mara), Some(body));
    for bad in [json!({"position_s": -1.0}), json!({"position_s": 1e99})] {
        assert_eq!(put(bad).await.0, StatusCode::BAD_REQUEST);
    }
    let (s, _) = put(json!({"position_s": 300.5, "duration_s": 2600.0})).await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, resume) = call(&ctx, "GET", "/api/v1/continue", Some(mara), None).await;
    assert_eq!(resume.as_array().unwrap().len(), 1);
    assert_eq!(
        (
            &resume[0]["file_id"],
            &resume[0]["title_id"],
            &resume[0]["position_s"],
            &resume[0]["season"]
        ),
        (&json!(file), &json!(show_id), &json!(300.5), &json!(11))
    );
    let (_, resume) = call(&ctx, "GET", "/api/v1/continue", Some(&admin), None).await;
    assert_eq!(resume, json!([]));
    // Herausnehmen: nur beim eigenen Konto, die Stelle beginnt von vorn, nicht gesehen
    let remove = format!("/api/v1/continue/{show_id}");
    let (s, _) = call(&ctx, "DELETE", &remove, Some(&admin), None).await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, resume) = call(&ctx, "GET", "/api/v1/continue", Some(mara), None).await;
    assert_eq!(resume.as_array().unwrap().len(), 1);
    let (s, _) = call(&ctx, "DELETE", &remove, Some(mara), None).await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, resume) = call(&ctx, "GET", "/api/v1/continue", Some(mara), None).await;
    assert_eq!(resume, json!([]));
    put(json!({"position_s": 300.5, "duration_s": 2600.0})).await;
    let (_, show) = call(&ctx, "GET", &uri, Some(mara), None).await;
    let of_file = |show: &Value| {
        show["seasons"]
            .as_array()
            .unwrap()
            .iter()
            .flat_map(|s| s["episodes"].as_array().unwrap().clone())
            .flat_map(|e| e["files"].as_array().unwrap().clone())
            .find(|f| f["id"] == file)
            .unwrap()
    };
    assert_eq!(of_file(&show)["position_s"], 300.5);
    assert_eq!(
        (&show["seen"], &of_file(&show)["seen"]),
        (&json!(false), &json!(false))
    );

    // Kurz vor dem Ende: gesehen, beginnt von vorn und steht nicht mehr unter „Weiterschauen“
    put(json!({"position_s": 2500.0, "duration_s": 2600.0})).await;
    let (_, show) = call(&ctx, "GET", &uri, Some(mara), None).await;
    assert_eq!(
        (&of_file(&show)["seen"], &of_file(&show)["position_s"]),
        (&json!(true), &json!(0.0))
    );
    // Eine Folge von mehreren: Die Serie gilt noch nicht als gesehen
    assert_eq!(show["seen"], false);
    let (_, resume) = call(&ctx, "GET", "/api/v1/continue", Some(mara), None).await;
    assert_eq!(resume, json!([]));
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/files/99999/progress",
        Some(mara),
        Some(json!({"position_s": 1.0})),
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Ganze Serie als gesehen, eine Staffel wieder zurück
    let seen = format!("/api/v1/titles/{show_id}/seen");
    let (s, _) = call(&ctx, "PUT", &seen, Some(mara), Some(json!({"seen": true}))).await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, show) = call(&ctx, "GET", &uri, Some(mara), None).await;
    assert_eq!(show["seen"], true);
    call(
        &ctx,
        "PUT",
        &seen,
        Some(mara),
        Some(json!({"seen": false, "season": 11})),
    )
    .await;
    let (_, show) = call(&ctx, "GET", &uri, Some(mara), None).await;
    assert_eq!(
        (&show["seen"], &of_file(&show)["seen"]),
        (&json!(false), &json!(false))
    );
    let (_, show) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(show["seen"], false);
    // Eine einzelne Folge; eine fremde Datei ändert nichts
    let (s, _) = call(
        &ctx,
        "PUT",
        &seen,
        Some(mara),
        Some(json!({"seen": true, "file": file})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, show) = call(&ctx, "GET", &uri, Some(mara), None).await;
    assert_eq!(of_file(&show)["seen"], true);
    let (s, _) = call(
        &ctx,
        "PUT",
        &seen,
        Some(mara),
        Some(json!({"seen": true, "file": 99999})),
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Merkliste, je Konto
    let watch = format!("/api/v1/titles/{show_id}/watchlist");
    for _ in 0..2 {
        let (s, _) = call(&ctx, "PUT", &watch, Some(mara), Some(json!({"on": true}))).await;
        assert_eq!(s, StatusCode::NO_CONTENT);
    }
    let on_list = |all: Vec<Value>| {
        all.iter()
            .filter(|t| t["watchlist"] == true)
            .map(|t| t["id"].as_i64().unwrap())
            .collect::<Vec<_>>()
    };
    assert_eq!(on_list(titles(&ctx, mara).await), [show_id]);
    assert!(on_list(titles(&ctx, &admin).await).is_empty());
    call(&ctx, "PUT", &watch, Some(mara), Some(json!({"on": false}))).await;
    assert!(on_list(titles(&ctx, mara).await).is_empty());
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/titles/99999/watchlist",
        Some(mara),
        Some(json!({"on": true})),
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Plakatwand: nur Titel mit Hintergrundbild und passender Freigabe, nur zu Hause
    const PAGE: &str = "/api/v1/system/login-page";
    let (_, page) = call_from(&ctx, HOME, &[], "GET", PAGE, None, None).await;
    assert_eq!(page["wall"], json!([]), "unter 20 Titeln keine Wand");
    let settings = |age: u8| json!({"wall_max_age": age, "wall_min_titles": 1});
    call(
        &ctx,
        "PUT",
        "/api/v1/settings/login-page",
        Some(&admin),
        Some(settings(12)),
    )
    .await;
    let (_, page) = call_from(&ctx, HOME, &[], "GET", PAGE, None, None).await;
    assert_eq!(page["wall"], json!(["/api/v1/system/login-page/wall/0"]));
    let (s, headers, body) =
        fetch(&ctx, HOME, "/api/v1/system/login-page/wall/0", None, None).await;
    assert_eq!((s, body.as_slice()), (StatusCode::OK, &b"bild"[..]));
    assert_eq!(headers[header::CONTENT_TYPE], "image/jpeg");
    for (peer, uri) in [
        (Some("203.0.113.7"), "/api/v1/system/login-page/wall/0"),
        (HOME, "/api/v1/system/login-page/wall/1"),
    ] {
        let (s, _, _) = fetch(&ctx, peer, uri, None, None).await;
        assert_eq!(s, StatusCode::NOT_FOUND, "{peer:?} {uri}");
    }
    // Strengere Grenze: der Film ab 12 fällt heraus
    call(
        &ctx,
        "PUT",
        "/api/v1/settings/login-page",
        Some(&admin),
        Some(settings(6)),
    )
    .await;
    let (_, page) = call_from(&ctx, HOME, &[], "GET", PAGE, None, None).await;
    assert_eq!(page["wall"], json!([]));

    // Geänderte NFO wird übernommen, gelöschte Datei verschwindet, der Titel bleibt vorerst
    let nfo = root.join("Filme/12 Years a Slave (2013)/movie.nfo");
    let text = std::fs::read_to_string(&nfo)
        .unwrap()
        .replace("FSK-12", "FSK-16");
    std::fs::write(&nfo, text).unwrap();
    let later = std::time::SystemTime::now() + std::time::Duration::from_secs(5);
    std::fs::File::options()
        .write(true)
        .open(&nfo)
        .unwrap()
        .set_modified(later)
        .unwrap();
    std::fs::remove_dir_all(root.join("Filme/Rostrot (2022) [tmdbid-999]")).unwrap();
    let library = rescan(&ctx, &admin, movies).await;
    assert_eq!(library["titles"], 2);
    let all = titles(&ctx, mara).await;
    assert!(all.iter().all(|t| t["title"] != "Rostrot"));
    let twelve = all
        .iter()
        .find(|t| t["title"] == "12 Years a Slave")
        .unwrap();
    assert_eq!(twelve["age"], 16);
    let kept: i64 =
        sqlx::query_scalar("SELECT COUNT(*) FROM titles WHERE missing_since IS NOT NULL")
            .fetch_one(&ctx.state.db)
            .await
            .unwrap();
    assert_eq!(kept, 1, "verschwundener Titel wartet auf die Löschfrist");

    // Laufwerk nicht eingehängt (leerer Ordner): nichts geht verloren
    std::fs::rename(root.join("Filme"), root.join("Filme-weg")).unwrap();
    std::fs::create_dir(root.join("Filme")).unwrap();
    let library = rescan(&ctx, &admin, movies).await;
    assert_eq!(
        (&library["scan"]["error"], &library["titles"]),
        (&json!("library_empty"), &json!(2))
    );
    std::fs::remove_dir(root.join("Filme")).unwrap();
    let library = rescan(&ctx, &admin, movies).await;
    assert_eq!(
        (&library["scan"]["error"], &library["titles"]),
        (&json!("library_not_found"), &json!(2))
    );

    // Bibliothek entfernen: Titel weg, Dateien bleiben
    let (s, _) = call(
        &ctx,
        "DELETE",
        &format!("/api/v1/libraries/{shows}"),
        Some(mara),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::FORBIDDEN);
    let (s, _) = call(
        &ctx,
        "DELETE",
        &format!("/api/v1/libraries/{shows}"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    assert!(
        titles(&ctx, mara)
            .await
            .iter()
            .all(|t| t["kind"] == "movie")
    );
    assert!(root.join("Serien/Akte X (1993)/tvshow.nfo").exists());
}

#[tokio::test]
async fn parental_controls_hide_titles_everywhere() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    media(&ctx);
    let (_, movies) = add(&ctx, &admin, "Filme", "movies", "Filme").await;
    let (_, shows) = add(&ctx, &admin, "Serien", "shows", "Serien").await;
    let (movies, shows) = (
        movies["id"].as_i64().unwrap(),
        shows["id"].as_i64().unwrap(),
    );
    scanned(&ctx, &admin, movies).await;
    scanned(&ctx, &admin, shows).await;
    for (title, age) in [
        ("12 Years a Slave", Some(12)),
        ("Rostrot", Some(16)),
        ("Lose Datei", None),
    ] {
        sqlx::query("UPDATE titles SET age = ? WHERE title = ?")
            .bind(age)
            .bind(title)
            .execute(&ctx.state.db)
            .await
            .unwrap();
    }
    let id_of = |all: &[Value], name: &str| {
        all.iter()
            .find(|t| t["title"] == name)
            .map(|t| t["id"].as_i64().unwrap())
    };
    let all = titles(&ctx, &admin).await;
    let rostrot = id_of(&all, "Rostrot").unwrap();

    // Ungültige Grenze, dann Kinderkonto bis FSK 12 ohne Serien
    let mut body = json!({"username": "kind", "password": "kinderpass1", "max_age": 15});
    let (s, _) = call(
        &ctx,
        "POST",
        "/api/v1/users",
        Some(&admin),
        Some(body.clone()),
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST);
    body["max_age"] = json!(12);
    body["blocked_libraries"] = json!([shows, 9999]);
    let (s, user) = call(&ctx, "POST", "/api/v1/users", Some(&admin), Some(body)).await;
    assert_eq!(s, StatusCode::CREATED);
    assert_eq!(
        (&user["max_age"], &user["blocked_libraries"]),
        (&json!(12), &json!([shows]))
    );
    let (_, v) = login(&ctx, "kind", "kinderpass1").await;
    let kid = v["access_token"].as_str().unwrap().to_owned();

    let mut seen: Vec<String> = titles(&ctx, &kid)
        .await
        .iter()
        .map(|t| t["title"].as_str().unwrap().to_owned())
        .collect();
    seen.sort();
    assert_eq!(seen, ["12 Years a Slave", "Lose Datei"]);
    let (_, libs) = call(&ctx, "GET", "/api/v1/libraries", Some(&kid), None).await;
    assert_eq!(libs.as_array().unwrap().len(), 1);
    for path in [
        format!("/api/v1/titles/{rostrot}"),
        format!("/api/v1/titles/{rostrot}/backdrop"),
    ] {
        let (s, _) = call(&ctx, "GET", &path, Some(&kid), None).await;
        assert_eq!(s, StatusCode::NOT_FOUND, "{path}");
    }
    let (_, detail) = call(
        &ctx,
        "GET",
        &format!("/api/v1/titles/{rostrot}"),
        Some(&admin),
        None,
    )
    .await;
    let file = detail["files"][0]["id"].as_i64().unwrap();
    let (s, _) = call(
        &ctx,
        "POST",
        &format!("/api/v1/files/{file}/ticket"),
        Some(&kid),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);
    let (s, _) = call(
        &ctx,
        "GET",
        &format!("/api/v1/files/{file}/stream"),
        Some(&kid),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);
    let (_, found) = call(&ctx, "GET", "/api/v1/search?q=Rostrot", Some(&kid), None).await;
    assert!(found["titles"].as_array().unwrap().is_empty());
    let (_, found) = call(&ctx, "GET", "/api/v1/search?q=Akte", Some(&kid), None).await;
    assert!(found["titles"].as_array().unwrap().is_empty());

    // Titel ohne Freigabe ausblenden; ohne Grenze sieht das Konto wieder alles
    let uid = user["id"].as_i64().unwrap();
    let (s, _) = call(
        &ctx,
        "PATCH",
        &format!("/api/v1/users/{uid}"),
        Some(&admin),
        Some(json!({"hide_unrated": true})),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    assert_eq!(id_of(&titles(&ctx, &kid).await, "Lose Datei"), None);
    let (_, user) = call(
        &ctx,
        "PATCH",
        &format!("/api/v1/users/{uid}"),
        Some(&admin),
        Some(json!({"max_age": null, "blocked_libraries": []})),
    )
    .await;
    assert_eq!(
        (&user["max_age"], user["hide_unrated"].as_bool()),
        (&Value::Null, Some(true))
    );
    assert_eq!(titles(&ctx, &kid).await.len(), all.len());

    // Empfehlungen: nach dem ersten angefangenen Titel kommen ähnliche, nie er selbst
    sqlx::query("UPDATE titles SET genres = '[\"Drama\"]'")
        .execute(&ctx.state.db)
        .await
        .unwrap();
    let (_, v) = call(&ctx, "GET", "/api/v1/recommendations", Some(&kid), None).await;
    assert_eq!(v["because"], Value::Null);
    let (s, _) = call(
        &ctx,
        "PUT",
        &format!("/api/v1/files/{file}/progress"),
        Some(&kid),
        Some(json!({"position_s": 30.0, "duration_s": 600.0})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, v) = call(&ctx, "GET", "/api/v1/recommendations", Some(&kid), None).await;
    assert_eq!(v["because"]["title_id"], rostrot);
    assert!(!v["because"]["titles"].as_array().unwrap().is_empty());
    assert!(
        !v["because"]["titles"]
            .as_array()
            .unwrap()
            .contains(&json!(rostrot))
    );
}

#[tokio::test]
async fn segment_task_runs_and_schedule_is_stored() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    media(&ctx);
    let (_, shows) = add(&ctx, &admin, "Serien", "shows", "Serien").await;
    scanned(&ctx, &admin, shows["id"].as_i64().unwrap()).await;
    let (s, _) = call(&ctx, "POST", "/api/v1/tasks/segments", Some(&admin), None).await;
    assert_eq!(s, StatusCode::ACCEPTED);
    let mut task = Value::Null;
    for _ in 0..200 {
        let (_, all) = call(&ctx, "GET", "/api/v1/tasks", Some(&admin), None).await;
        task = all
            .as_array()
            .unwrap()
            .iter()
            .find(|t| t["id"] == "segments")
            .unwrap()
            .clone();
        if task["running"] == false {
            break;
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }
    assert_eq!(
        (&task["running"], &task["error"]),
        (&json!(false), &Value::Null)
    );
    // Die kurzen Beispieldateien haben weder Kapitel noch genug Ton: nichts gefunden, aber geprüft
    let checked: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM segment_checks")
        .fetch_one(&ctx.state.db)
        .await
        .unwrap();
    assert!(checked > 0);
    // Ein zweiter Lauf hat nichts Neues: Die Anzeige steht gleich bei „alle erledigt“,
    // statt bei 0 von 0 neu zu beginnen
    let (s, _) = call(&ctx, "POST", "/api/v1/tasks/segments", Some(&admin), None).await;
    assert_eq!(s, StatusCode::ACCEPTED);
    for _ in 0..200 {
        let (_, all) = call(&ctx, "GET", "/api/v1/tasks", Some(&admin), None).await;
        task = all
            .as_array()
            .unwrap()
            .iter()
            .find(|t| t["id"] == "segments")
            .unwrap()
            .clone();
        if task["running"] == false {
            break;
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }
    assert!(task["total"].as_i64().unwrap() > 0, "{task}");
    assert_eq!(task["done"], task["total"], "{task}");

    let (_, v) = call(&ctx, "GET", "/api/v1/settings/segments", Some(&admin), None).await;
    assert_eq!(v["hour"], 3);
    for (body, status) in [
        (json!({"hour": 24}), StatusCode::BAD_REQUEST),
        (json!({"hour": null}), StatusCode::OK),
    ] {
        let (s, _) = call(
            &ctx,
            "PUT",
            "/api/v1/settings/segments",
            Some(&admin),
            Some(body),
        )
        .await;
        assert_eq!(s, status);
    }
    let (_, v) = call(&ctx, "GET", "/api/v1/settings/segments", Some(&admin), None).await;
    assert_eq!(v["hour"], Value::Null);

    // „Als Nächstes“: nach der ersten gesehenen Folge die nächste mit Datei
    let akte = titles(&ctx, &admin).await[0]["id"].as_i64().unwrap();
    let (_, show) = call(
        &ctx,
        "GET",
        &format!("/api/v1/titles/{akte}"),
        Some(&admin),
        None,
    )
    .await;
    let mut episodes: Vec<(i64, i64, i64)> = show["seasons"]
        .as_array()
        .unwrap()
        .iter()
        .filter(|s| s["season"].as_i64() > Some(0))
        .flat_map(|s| {
            s["episodes"]
                .as_array()
                .unwrap()
                .iter()
                .filter_map(move |e| {
                    Some((
                        s["season"].as_i64()?,
                        e["episode"].as_i64()?,
                        e["files"][0]["id"].as_i64()?,
                    ))
                })
        })
        .collect();
    episodes.sort();
    assert!(episodes.len() >= 2, "{episodes:?}");
    let (s, _) = call(
        &ctx,
        "PUT",
        &format!("/api/v1/files/{}/progress", episodes[0].2),
        Some(&admin),
        Some(json!({"position_s": 590.0, "duration_s": 600.0})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, v) = call(&ctx, "GET", "/api/v1/recommendations", Some(&admin), None).await;
    assert_eq!(v["up_next"][0]["file_id"], episodes[1].2);
    // Eigene Grenze: bei 80 % gesehen statt erst bei 90 %
    let (_, _) = call(
        &ctx,
        "PUT",
        &format!("/api/v1/files/{}/progress", episodes[1].2),
        Some(&admin),
        Some(json!({"position_s": 500.0, "duration_s": 600.0, "seen_at": 0.8})),
    )
    .await;
    let (_, v) = call(&ctx, "GET", "/api/v1/recommendations", Some(&admin), None).await;
    assert_ne!(v["up_next"][0]["file_id"], episodes[1].2);
}

async fn send(ctx: &Ctx, method: &str, uri: &str, token: &str, bytes: Vec<u8>) -> StatusCode {
    let req = axum::http::Request::builder()
        .method(method)
        .uri(uri)
        .header(header::AUTHORIZATION, format!("Bearer {token}"))
        .body(axum::body::Body::from(bytes))
        .unwrap();
    let app = couchowl::app(ctx.state.clone());
    tower::ServiceExt::oneshot(app, req).await.unwrap().status()
}

#[tokio::test]
async fn own_images_login_page_defaults_and_download_right() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    media(&ctx);
    let (_, movies) = add(&ctx, &admin, "Filme", "movies", "Filme").await;
    scanned(&ctx, &admin, movies["id"].as_i64().unwrap()).await;
    let mut png = Vec::new();
    image::RgbImage::from_pixel(900, 600, image::Rgb([20, 120, 200]))
        .write_to(&mut std::io::Cursor::new(&mut png), image::ImageFormat::Png)
        .unwrap();

    // Vorgaben: neue Konten ohne Download-Recht, bis FSK 12, Ton Deutsch
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/settings/user-defaults",
        Some(&admin),
        Some(json!({"max_age": 7})),
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST);
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/settings/user-defaults",
        Some(&admin),
        Some(json!({"max_age": 12, "can_download": false, "audio_language": "de"})),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let (_, user) = call(
        &ctx,
        "POST",
        "/api/v1/users",
        Some(&admin),
        Some(json!({"username": "gast", "password": "gastpasswort"})),
    )
    .await;
    assert_eq!(
        (&user["max_age"], &user["can_download"], &user["avatar"]),
        (&json!(12), &json!(false), &Value::Null)
    );
    let (_, v) = login(&ctx, "gast", "gastpasswort").await;
    let guest = v["access_token"].as_str().unwrap().to_owned();
    let (_, prefs) = call(&ctx, "GET", "/api/v1/me/preferences", Some(&guest), None).await;
    assert_eq!(prefs, json!({"audio_language": "de"}));

    // Herunterladen nur mit Recht
    let all = titles(&ctx, &admin).await;
    let id = all.iter().find(|t| t["title"] == "Lose Datei").unwrap()["id"]
        .as_i64()
        .unwrap();
    let (_, detail) = call(
        &ctx,
        "GET",
        &format!("/api/v1/titles/{id}"),
        Some(&admin),
        None,
    )
    .await;
    let file = detail["files"][0]["id"].as_i64().unwrap();
    let link = format!("/api/v1/files/{file}/download-link");
    let (s, _) = call(&ctx, "POST", &link, Some(&guest), None).await;
    assert_eq!(s, StatusCode::FORBIDDEN);
    let (s, v) = call(&ctx, "POST", &link, Some(&admin), None).await;
    assert_eq!(s, StatusCode::OK);
    // Der Link gilt ohne Anmeldung und mit Bereichen zum Fortsetzen
    let url = v["url"].as_str().unwrap().to_owned();
    let (s, _, body) = fetch(&ctx, None, &url, None, Some("bytes=0-9")).await;
    assert_eq!((s, body.len()), (StatusCode::PARTIAL_CONTENT, 10));
    // Verfälscht oder ohne Unterschrift: abgelehnt
    let (s, _, _) = fetch(&ctx, None, &url.replace("&s=", "&s=0"), None, None).await;
    assert_eq!(s, StatusCode::FORBIDDEN);
    let (s, _, _) = fetch(
        &ctx,
        None,
        &format!("/api/v1/files/{file}/download"),
        Some(&admin),
        None,
    )
    .await;
    assert!(s.is_client_error());
    // Recht entzogen: Der alte Link hilft nicht mehr
    let aid = call(&ctx, "GET", "/api/v1/me", Some(&admin), None).await.1["id"]
        .as_i64()
        .unwrap();
    sqlx::query("UPDATE users SET is_admin = 0, can_download = 0 WHERE id = ?")
        .bind(aid)
        .execute(&ctx.state.db)
        .await
        .unwrap();
    let (s, _, _) = fetch(&ctx, None, &url, None, None).await;
    assert_eq!(s, StatusCode::FORBIDDEN);
    sqlx::query("UPDATE users SET is_admin = 1, can_download = 1 WHERE id = ?")
        .bind(aid)
        .execute(&ctx.state.db)
        .await
        .unwrap();

    // Kontobild: Foto wird quadratisch, Auswahl ersetzt es, unbekannte Auswahl nicht
    assert_eq!(
        send(
            &ctx,
            "PUT",
            "/api/v1/me/avatar",
            &guest,
            b"kein Bild".to_vec()
        )
        .await,
        StatusCode::BAD_REQUEST
    );
    assert_eq!(
        send(&ctx, "PUT", "/api/v1/me/avatar", &guest, png.clone()).await,
        StatusCode::NO_CONTENT
    );
    let gid = user["id"].as_i64().unwrap();
    let (s, _, body) = fetch(
        &ctx,
        None,
        &format!("/api/v1/users/{gid}/avatar"),
        Some(&admin),
        None,
    )
    .await;
    let img = image::load_from_memory(&body).unwrap();
    assert_eq!((s, img.width(), img.height()), (StatusCode::OK, 512, 512));
    let (_, page) = call_from(
        &ctx,
        HOME,
        &[],
        "GET",
        "/api/v1/system/login-page",
        None,
        None,
    )
    .await;
    let gast = page["accounts"]
        .as_array()
        .unwrap()
        .iter()
        .find(|a| a["username"] == "gast")
        .unwrap()
        .clone();
    assert_eq!(gast["avatar"], "file");
    let (s, _, _) = fetch(
        &ctx,
        HOME,
        "/api/v1/system/login-page/avatars/gast",
        None,
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/me/avatar/preset",
        Some(&guest),
        Some(json!({"preset": "drache"})),
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST);
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/me/avatar/preset",
        Some(&guest),
        Some(json!({"preset": "owl"})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (s, _, _) = fetch(
        &ctx,
        None,
        &format!("/api/v1/users/{gid}/avatar"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Hintergrund der Startseite je Konto
    assert_eq!(
        send(&ctx, "PUT", "/api/v1/me/background", &guest, png.clone()).await,
        StatusCode::NO_CONTENT
    );
    let (s, _, _) = fetch(&ctx, None, "/api/v1/me/background", Some(&guest), None).await;
    assert_eq!(s, StatusCode::OK);
    let (s, _, _) = fetch(&ctx, None, "/api/v1/me/background", Some(&admin), None).await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Anmeldeseite: Servername, Begrüßung, eigenes Bild statt Wand
    let (_, mut settings) = call(
        &ctx,
        "GET",
        "/api/v1/settings/login-page",
        Some(&admin),
        None,
    )
    .await;
    settings["server_name"] = json!("  CouchOwl Wohnzimmer ");
    settings["greeting"] = json!("Willkommen im Kino");
    settings["custom_background"] = json!(true);
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/settings/login-page",
        Some(&admin),
        Some(settings.clone()),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let (_, page) = call_from(
        &ctx,
        HOME,
        &[],
        "GET",
        "/api/v1/system/login-page",
        None,
        None,
    )
    .await;
    // Ohne hochgeladenes Bild bleibt es bei der Wand
    assert_eq!(page["background"], Value::Null);
    assert_eq!(
        send(
            &ctx,
            "PUT",
            "/api/v1/settings/login-page/background",
            &guest,
            png.clone()
        )
        .await,
        StatusCode::FORBIDDEN
    );
    assert_eq!(
        send(
            &ctx,
            "PUT",
            "/api/v1/settings/login-page/background",
            &admin,
            png
        )
        .await,
        StatusCode::NO_CONTENT
    );
    let (_, page) = call_from(
        &ctx,
        HOME,
        &[],
        "GET",
        "/api/v1/system/login-page",
        None,
        None,
    )
    .await;
    assert_eq!(
        (&page["background"], &page["greeting"], &page["wall"]),
        (
            &json!("/api/v1/system/login-page/background"),
            &json!("Willkommen im Kino"),
            &json!([])
        )
    );
    let (_, info) = call(&ctx, "GET", "/api/v1/system", None, None).await;
    assert_eq!(info["server_name"], "CouchOwl Wohnzimmer");
    settings["greeting"] = json!("a\u{7}b");
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/settings/login-page",
        Some(&admin),
        Some(settings),
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn movies_with_several_files_are_listed() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    let root = ctx.dir.path().join("media");
    const VIDEO: Option<&str> = Some("media/sample.mkv");
    put(&root, "Filme/Apache (1954)/Apache (1954) - 720p.mkv", VIDEO);
    put(
        &root,
        "Filme/Apache (1954)/Apache (1954) - 1080p.mkv",
        VIDEO,
    );
    put(&root, "Filme/Rostrot (2022)/Rostrot (2022).mkv", VIDEO);
    // Einstellungen gleich beim Anlegen: Vorgaben holen, abändern, mitschicken
    let (s, mut auto) = call(
        &ctx,
        "GET",
        "/api/v1/auto-match/defaults",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!((s, &auto["enabled"]), (StatusCode::OK, &json!(true)));
    auto["min_score"] = json!(10);
    let new = |auto: &Value| {
        json!({"name": "Filme", "kind": "movies", "path": "Filme",
               "show_poster": false, "auto_match": auto})
    };
    let (s, _) = call(
        &ctx,
        "POST",
        "/api/v1/libraries",
        Some(&admin),
        Some(new(&auto)),
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST);
    auto["min_score"] = json!(80);
    auto["enabled"] = json!(false);
    // Liest gerade eine andere Bibliothek ein, wartet die neue und sagt auf wen
    let turn = ctx.state.scans.lock().await;
    let other = tokio::spawn(std::future::pending::<()>());
    *ctx.state.scanning.lock().unwrap() = Some(couchowl::state::Scanning {
        library: 999,
        name: "Musik".into(),
        abort: other.abort_handle(),
    });
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/libraries",
        Some(&admin),
        Some(new(&auto)),
    )
    .await;
    assert_eq!((s, &v["show_poster"]), (StatusCode::CREATED, &json!(false)));
    assert_eq!(
        (
            &v["scan"]["running"],
            &v["scan"]["waiting"],
            &v["waiting_for"]
        ),
        (&json!(true), &json!(true), &json!("Musik"))
    );
    // Wird die einlesende Bibliothek gelöscht, bricht ihr Einlesen ab und die Reihe wird frei
    couchowl::library::stop(&ctx.state, 999);
    assert!(other.await.unwrap_err().is_cancelled());
    *ctx.state.scanning.lock().unwrap() = None;
    drop(turn);
    let id = v["id"].as_i64().unwrap();
    let (_, stored) = call(
        &ctx,
        "GET",
        &format!("/api/v1/libraries/{id}/auto-match"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(stored, auto);
    let library = scanned(&ctx, &admin, id).await;
    assert_eq!(library["scan"]["waiting"], json!(false));
    // Zwei Titel, drei Dateien: Die Zahl erklärt den Unterschied
    assert_eq!(
        (
            &library["titles"],
            &library["scan"]["files"],
            &library["multi_file"]
        ),
        (&json!(2), &json!(3), &json!(1))
    );
    let uri = format!("/api/v1/libraries/{id}/multi-file");
    let (s, list) = call(&ctx, "GET", &uri, Some(&admin), None).await;
    assert_eq!(s, StatusCode::OK);
    assert_eq!(
        (&list[0]["title"], &list[0]["year"], &list[0]["files"]),
        (
            &json!("Apache"),
            &json!(1954),
            &json!(["Apache (1954) - 1080p.mkv", "Apache (1954) - 720p.mkv"])
        )
    );
    assert_eq!(list.as_array().unwrap().len(), 1);

    // Löschen bricht ein laufendes Einlesen dieser Bibliothek ab
    let work = tokio::spawn(std::future::pending::<()>());
    *ctx.state.scanning.lock().unwrap() = Some(couchowl::state::Scanning {
        library: id,
        name: "Filme".into(),
        abort: work.abort_handle(),
    });
    let uri = format!("/api/v1/libraries/{id}");
    let (s, _) = call(&ctx, "DELETE", &uri, Some(&admin), None).await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    assert!(work.await.unwrap_err().is_cancelled());
}

#[tokio::test]
async fn nfo_titles_lose_the_year_in_brackets() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    let root = ctx.dir.path().join("media");
    put(&root, "Filme/Happy Fish/Film.mkv", Some("media/sample.mkv"));
    put(
        &root,
        "Filme/Blade Runner 2049/Film.mkv",
        Some("media/sample.mkv"),
    );
    // So schreiben manche Programme den Titel: mit dem Jahr dahinter, ohne eigenes Feld
    let nfo = |folder: &str, title: &str| {
        std::fs::write(
            root.join(folder).join("movie.nfo"),
            format!("<movie><title>{title}</title></movie>"),
        )
        .unwrap();
    };
    nfo(
        "Filme/Happy Fish",
        "Happy Fish - Hai Alarm und große Fische (2006)",
    );
    nfo("Filme/Blade Runner 2049", "Blade Runner 2049");
    let (s, v) = add(&ctx, &admin, "Filme", "movies", "Filme").await;
    assert_eq!(s, StatusCode::CREATED, "{v}");
    scanned(&ctx, &admin, v["id"].as_i64().unwrap()).await;
    let mut found: Vec<(String, Value)> = titles(&ctx, &admin)
        .await
        .iter()
        .map(|t| (t["title"].as_str().unwrap().to_owned(), t["year"].clone()))
        .collect();
    found.sort_by(|a, b| a.0.cmp(&b.0));
    assert_eq!(
        found,
        [
            ("Blade Runner 2049".to_owned(), Value::Null),
            (
                "Happy Fish - Hai Alarm und große Fische".to_owned(),
                json!(2006)
            ),
        ]
    );
}
