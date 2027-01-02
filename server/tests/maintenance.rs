//! Bilder in den Medienordnern speichern und „Bibliothek aufräumen“.

mod common;

use axum::http::StatusCode;
use common::*;
use serde_json::{Value, json};
use std::path::Path;

fn put(root: &Path, path: &str, bytes: &[u8]) {
    let file = root.join(path);
    std::fs::create_dir_all(file.parent().unwrap()).unwrap();
    std::fs::write(file, bytes).unwrap();
}

fn video(root: &Path, path: &str) {
    let file = root.join(path);
    std::fs::create_dir_all(file.parent().unwrap()).unwrap();
    std::fs::copy(
        format!(
            "{}/../testdata/media/sample.mkv",
            env!("CARGO_MANIFEST_DIR")
        ),
        file,
    )
    .unwrap();
}

fn png(root: &Path, path: &str) {
    let file = root.join(path);
    std::fs::create_dir_all(file.parent().unwrap()).unwrap();
    image::RgbImage::from_pixel(20, 30, image::Rgb([40, 80, 160]))
        .save(file)
        .unwrap();
}

async fn wait(ctx: &Ctx, token: &str, check: impl Fn(&Value) -> bool, uri: &str) -> Value {
    for _ in 0..200 {
        let (_, v) = call(ctx, "GET", uri, Some(token), None).await;
        if check(&v) {
            return v;
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }
    panic!("{uri} wird nicht fertig");
}

fn task<'a>(list: &'a Value, id: &str) -> &'a Value {
    list.as_array()
        .unwrap()
        .iter()
        .find(|t| t["id"] == id)
        .unwrap()
}

#[tokio::test]
async fn images_beside_the_files_and_cleanup() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    let root = ctx.dir.path().join("media");
    let film = "Filme/Film (2020)";
    video(&root, &format!("{film}/Film (2020).mkv"));
    // Bilder anderer Anbieter unter deren Namen, dazu Reste
    png(&root, &format!("{film}/folder.jpg"));
    png(&root, &format!("{film}/backdrop.jpg"));
    png(&root, &format!("{film}/banner.jpg"));
    put(&root, &format!("{film}/Info.txt"), b"text");
    put(&root, &format!("{film}/Thumbs.db"), b"db");
    put(&root, &format!("{film}/@eaDir/x.txt"), b"synology");
    let show = "Serien/Show (2001)";
    video(&root, &format!("{show}/Season 1/Show S01E01.mkv"));
    png(&root, &format!("{show}/Season 1/folder.jpg"));
    png(&root, &format!("{show}/season1-poster.jpg"));
    for (name, kind, path) in [("Filme", "movies", "Filme"), ("Serien", "shows", "Serien")] {
        let (s, v) = call(
            &ctx,
            "POST",
            "/api/v1/libraries",
            Some(&admin),
            Some(json!({"name": name, "kind": kind, "path": path})),
        )
        .await;
        assert_eq!(s, StatusCode::CREATED, "{v}");
    }
    wait(
        &ctx,
        &admin,
        |all| {
            all.as_array().unwrap().len() == 2
                && all
                    .as_array()
                    .unwrap()
                    .iter()
                    .all(|l| l["scan"]["running"] == false && l["titles"] == 1)
        },
        "/api/v1/libraries",
    )
    .await;

    // Aufräumen: nur, was CouchOwl nicht liest; Bilder in Gebrauch und @eaDir bleiben
    let (_, kinds) = call(
        &ctx,
        "GET",
        "/api/v1/maintenance/cleanup",
        Some(&admin),
        None,
    )
    .await;
    let of = |id: &str| {
        kinds
            .as_array()
            .unwrap()
            .iter()
            .find(|k| k["id"] == id)
            .unwrap()
            .clone()
    };
    assert_eq!(of("text")["files"], json!([format!("{film}/Info.txt")]));
    assert_eq!(of("system")["count"], 1);
    // Das Staffelbild im Staffelordner zeigt niemand: Das im Ordner der Serie geht vor
    assert_eq!(
        of("images")["files"],
        json!([
            format!("{film}/banner.jpg"),
            format!("{show}/Season 1/folder.jpg")
        ])
    );
    assert_eq!(of("samples")["count"], 0);
    for body in [
        json!({"kinds": ["text"], "confirm": "ja"}),
        json!({"kinds": [], "confirm": "LÖSCHEN"}),
        json!({"kinds": ["../server.db"], "confirm": "LÖSCHEN"}),
    ] {
        let (s, _) = call(
            &ctx,
            "POST",
            "/api/v1/maintenance/cleanup",
            Some(&admin),
            Some(body),
        )
        .await;
        assert_eq!(s, StatusCode::BAD_REQUEST);
    }
    // Nur über die eigene Seite, nicht über „Starten“
    let (s, _) = call(&ctx, "POST", "/api/v1/tasks/cleanup", Some(&admin), None).await;
    assert_eq!(s, StatusCode::NOT_FOUND);
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/maintenance/cleanup",
        Some(&admin),
        Some(json!({"kinds": ["text", "system"], "confirm": "LÖSCHEN"})),
    )
    .await;
    assert_eq!(s, StatusCode::ACCEPTED, "{v}");
    let tasks = wait(
        &ctx,
        &admin,
        |list| task(list, "cleanup")["finished"].is_number(),
        "/api/v1/tasks",
    )
    .await;
    let run = task(&tasks, "cleanup");
    assert_eq!(
        (&run["done"], &run["total"]),
        (&json!(2), &json!(2)),
        "{run}"
    );
    let (_, done) = call(
        &ctx,
        "GET",
        "/api/v1/maintenance/cleanup/result",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        (&done["deleted"], &done["failed_count"]),
        (&json!(2), &json!(0))
    );
    // Im Protokoll: Start und Ende mit Zahlen, neueste zuerst (andere Aufgaben laufen mit)
    let (_, log) = call(&ctx, "GET", "/api/v1/tasks/log", Some(&admin), None).await;
    let mine: Vec<&Value> = log
        .as_array()
        .unwrap()
        .iter()
        .filter(|e| e["detail"]["task"] == "cleanup")
        .collect();
    assert_eq!(mine[0]["action"], "task_done", "{log}");
    assert_eq!(
        mine[0]["detail"],
        json!({"task": "cleanup", "done": 2, "total": 2, "skipped": 0})
    );
    assert_eq!(mine[1]["action"], "task_started");
    let (_, older) = call(
        &ctx,
        "GET",
        &format!("/api/v1/tasks/log?before={}&limit=1", log[0]["id"]),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(older.as_array().unwrap().len(), 1);
    assert_eq!(older[0]["id"], log[1]["id"]);
    // Abbrechen: nur laufende Aufgaben, nie Umbenennen, unbekannte gibt es nicht
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/tasks/cleanup/cancel",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        (s, &v["code"]),
        (StatusCode::CONFLICT, &json!("not_running"))
    );
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/tasks/rename/cancel",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        (s, &v["code"]),
        (StatusCode::CONFLICT, &json!("not_cancellable"))
    );
    let (s, _) = call(&ctx, "POST", "/api/v1/tasks/nix/cancel", Some(&admin), None).await;
    assert_eq!(s, StatusCode::NOT_FOUND);
    // Ist Abbrechen angefordert, hört die Schleife vor dem nächsten Schritt auf
    ctx.state.tasks.lock().unwrap().insert(
        "thumbs",
        couchowl::routes::tasks::TaskStatus {
            running: true,
            stopping: true,
            ..Default::default()
        },
    );
    let stopped = couchowl::routes::titles::prepare_thumbs(&ctx.state, |_, _| {}).await;
    assert_eq!(stopped.err().map(|e| e.code), Some("cancelled"));
    ctx.state.tasks.lock().unwrap().remove("thumbs");
    // Nach einem Neustart holt der Server den letzten Stand aus dem Protokoll
    ctx.state.tasks.lock().unwrap().clear();
    couchowl::routes::tasks::restore(&ctx.state).await;
    let (_, tasks) = call(&ctx, "GET", "/api/v1/tasks", Some(&admin), None).await;
    let back = task(&tasks, "cleanup");
    assert_eq!(
        (&back["done"], &back["total"]),
        (&json!(2), &json!(2)),
        "{back}"
    );
    assert!(back["finished"].is_number());
    assert!(!root.join(film).join("Info.txt").exists());
    assert!(
        root.join(film).join("banner.jpg").exists(),
        "nicht angehakt"
    );
    assert!(root.join(film).join("@eaDir/x.txt").exists());

    // Bilder in den Medienordnern: Vorschau, dann einschalten
    let (_, v) = call(
        &ctx,
        "GET",
        "/api/v1/settings/media-images",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(v["enabled"], false);
    let (_, counts) = call(
        &ctx,
        "GET",
        "/api/v1/settings/media-images/preview",
        Some(&admin),
        None,
    )
    .await;
    // Film: folder.jpg wird poster.jpg, backdrop.jpg wird fanart.jpg. Serie: Das Cover im
    // Ordner der Serie (season1-poster) gilt und heißt danach season01-poster; das im
    // Staffelordner fällt weg
    assert_eq!(counts, json!({"write": 3, "overwrite": 0, "delete": 1}));
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/settings/media-images",
        Some(&admin),
        Some(json!({"enabled": true})),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let tasks = wait(
        &ctx,
        &admin,
        |list| task(list, "media_images")["finished"].is_number(),
        "/api/v1/tasks",
    )
    .await;
    assert_eq!(task(&tasks, "media_images")["skipped"], 0, "{tasks}");
    for (name, there) in [
        ("poster.jpg", true),
        ("fanart.jpg", true),
        ("folder.jpg", false),
        ("backdrop.jpg", false),
    ] {
        assert_eq!(root.join(film).join(name).exists(), there, "{name}");
    }
    assert!(root.join(show).join("season01-poster.jpg").exists());
    assert!(!root.join(show).join("season1-poster.jpg").exists());
    assert!(!root.join(show).join("Season 1/folder.jpg").exists());
    let local: Option<String> = sqlx::query_scalar("SELECT local FROM season_art")
        .fetch_one(&ctx.state.db)
        .await
        .unwrap();
    assert_eq!(local.as_deref(), Some("Show (2001)/season01-poster.jpg"));
    let (poster, backdrop): (Option<String>, Option<String>) =
        sqlx::query_as("SELECT poster, backdrop FROM titles WHERE kind = 'movie'")
            .fetch_one(&ctx.state.db)
            .await
            .unwrap();
    assert_eq!(
        (poster.as_deref(), backdrop.as_deref()),
        (
            Some("Film (2020)/poster.jpg"),
            Some("Film (2020)/fanart.jpg")
        )
    );
    // Ein fremdes Bild derselben Art, das später dazukommt, fällt beim nächsten Lauf weg
    png(&root, &format!("{film}/cover.jpg"));
    let (_, counts) = call(
        &ctx,
        "GET",
        "/api/v1/settings/media-images/preview",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(counts, json!({"write": 0, "overwrite": 0, "delete": 1}));

    // Nur der Verwalter
    let (_, _) = call(
        &ctx,
        "POST",
        "/api/v1/users",
        Some(&admin),
        Some(json!({"username": "gast", "password": "geheim123"})),
    )
    .await;
    let (_, tokens) = login(&ctx, "gast", "geheim123").await;
    let user = tokens["access_token"].as_str().unwrap();
    for (method, uri) in [
        ("GET", "/api/v1/maintenance/cleanup"),
        ("POST", "/api/v1/maintenance/cleanup"),
        ("GET", "/api/v1/maintenance/cleanup/result"),
        ("GET", "/api/v1/tasks/log"),
        ("GET", "/api/v1/settings/media-images"),
        ("PUT", "/api/v1/settings/media-images"),
        ("GET", "/api/v1/settings/media-images/preview"),
    ] {
        let (s, _) = call(&ctx, method, uri, Some(user), None).await;
        assert_eq!(s, StatusCode::FORBIDDEN, "{method} {uri}");
    }
}
