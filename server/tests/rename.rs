//! „Ordner und Dateien umbenennen“: Vorschau, Lauf, erneutes Einlesen und Zurücknehmen.
//! Die Zeilen der Datenbank müssen dieselben bleiben, sonst gingen Gesehen-Stand und
//! Downloads verloren.

mod common;

use axum::http::StatusCode;
use common::*;
use serde_json::{Value, json};
use std::collections::BTreeMap;
use std::path::Path;

fn put(root: &Path, path: &str) {
    let file = root.join(path);
    std::fs::create_dir_all(file.parent().unwrap()).unwrap();
    std::fs::write(file, b"x").unwrap();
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

async fn wait(ctx: &Ctx, token: &str, check: impl Fn(&Value) -> bool, uri: &str) -> Value {
    for _ in 0..400 {
        let (_, v) = call(ctx, "GET", uri, Some(token), None).await;
        if check(&v) {
            return v;
        }
        tokio::time::sleep(std::time::Duration::from_millis(50)).await;
    }
    panic!("{uri} wird nicht fertig");
}

/// Wartet auf die Aufgabe `rename` und liefert ihren Stand
async fn renamed(ctx: &Ctx, token: &str) -> Value {
    let list = wait(
        ctx,
        token,
        |v| {
            v.as_array()
                .unwrap()
                .iter()
                .any(|t| t["id"] == "rename" && t["running"] == false && !t["finished"].is_null())
        },
        "/api/v1/tasks",
    )
    .await;
    list.as_array()
        .unwrap()
        .iter()
        .find(|t| t["id"] == "rename")
        .unwrap()
        .clone()
}

async fn library(ctx: &Ctx, admin: &str, name: &str, kind: &str) -> i64 {
    let (s, v) = call(
        ctx,
        "POST",
        "/api/v1/libraries",
        Some(admin),
        Some(json!({"name": name, "kind": kind, "path": name})),
    )
    .await;
    assert_eq!(s, StatusCode::CREATED, "{v}");
    let id = v["id"].as_i64().unwrap();
    scan_done(ctx, admin, id).await;
    id
}

async fn scan_done(ctx: &Ctx, admin: &str, id: i64) {
    wait(
        ctx,
        admin,
        |v| {
            v.as_array()
                .unwrap()
                .iter()
                .any(|l| l["id"] == id && l["scan"]["running"] == false)
        },
        "/api/v1/libraries",
    )
    .await;
}

async fn rescan(ctx: &Ctx, admin: &str, id: i64) {
    let uri = format!("/api/v1/libraries/{id}/scan");
    let (s, _) = call(ctx, "POST", &uri, Some(admin), None).await;
    assert_eq!(s, StatusCode::ACCEPTED);
    scan_done(ctx, admin, id).await;
}

/// Alle Pfade der Datenbank mit ihrer Zeile: Titel, Dateien, Zusatzmaterial
async fn rows(ctx: &Ctx) -> BTreeMap<String, String> {
    let mut out = BTreeMap::new();
    for (kind, sql) in [
        (
            "titel",
            "SELECT id, folder FROM titles WHERE missing_since IS NULL",
        ),
        ("datei", "SELECT id, path FROM files"),
        ("extra", "SELECT id, path FROM extras"),
    ] {
        let found: Vec<(i64, String)> = sqlx::query_as(sql).fetch_all(&ctx.state.db).await.unwrap();
        for (id, path) in found {
            out.insert(format!("{kind} {id}"), path);
        }
    }
    out
}

/// Alle Dateien und leeren Ordner unter `root`, sortiert
fn tree(root: &Path) -> Vec<String> {
    fn walk(root: &Path, dir: &Path, out: &mut Vec<String>) {
        let mut empty = true;
        for entry in std::fs::read_dir(dir).unwrap().flatten() {
            empty = false;
            if entry.path().is_dir() {
                walk(root, &entry.path(), out);
            } else {
                out.push(
                    entry
                        .path()
                        .strip_prefix(root)
                        .unwrap()
                        .to_string_lossy()
                        .into_owned(),
                );
            }
        }
        if empty {
            out.push(format!(
                "{}/",
                dir.strip_prefix(root).unwrap().to_string_lossy()
            ));
        }
    }
    let mut out = Vec::new();
    walk(root, root, &mut out);
    out.sort();
    out
}

#[tokio::test]
async fn rename_keeps_rows_survives_a_rescan_and_can_be_undone() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    let root = ctx.dir.path().join("media");

    let kevin = "Filme/Kevin allein zuhaus (1990)";
    video(
        &root,
        &format!("{kevin}/Kevin.allein.zuhaus.1990.German.1080p.mkv"),
    );
    put(
        &root,
        &format!("{kevin}/Kevin.allein.zuhaus.1990.German.1080p.de.srt"),
    );
    video(&root, &format!("{kevin}/Kevin allein zuhaus-trailer.mkv"));
    video(
        &root,
        &format!("{kevin}/Trailer/Kevin allein zuhaus (1990) - Trailer.mkv"),
    );
    put(&root, &format!("{kevin}/poster.jpg"));
    put(&root, &format!("{kevin}/notiz.txt"));
    // Zwei Fassungen: Der Zusatz bleibt. Hier nimmt der Verwalter den Haken weg.
    video(&root, "Filme/Avatar (2009)/Avatar (2009).mkv");
    video(&root, "Filme/Avatar (2009)/Avatar (2009) - 4K.mkv");
    // Film ohne eigenen Ordner, in einem Sammelordner
    video(&root, "Filme/Sammlung/Der Profi.mkv");
    video(&root, "Filme/Sammlung/Der Profi-trailer.mkv");
    put(&root, "Filme/Sammlung/Der Profi-poster.jpg");
    put(&root, "Filme/Sammlung/Der Profi.de.srt");
    put(&root, "Filme/Sammlung/Der Profi.couchowl.json.bak");
    video(&root, "Filme/Sammlung/Der Profi 2.mkv");
    put(&root, "Filme/Sammlung/Der Profi 2.de.srt");
    // Zwei Titel, die gleich hießen, und einer ohne Abgleich
    video(&root, "Filme/Doppelt A (2000)/a.mkv");
    video(&root, "Filme/Doppelt B (2000)/b.mkv");
    video(&root, "Filme/Ohne Abgleich (2001)/x.mkv");
    let show = "Serien/Die Nachbarn";
    video(&root, &format!("{show}/die.nachbarn.s01e01.mkv"));
    video(&root, &format!("{show}/Season 1/die.nachbarn.s01e02.mkv"));
    put(
        &root,
        &format!("{show}/Season 1/die.nachbarn.s01e02.de.srt"),
    );
    put(
        &root,
        &format!("{show}/Season 1/die.nachbarn.s01e02-thumb.jpg"),
    );
    put(
        &root,
        &format!("{show}/Season 1/Subs/die.nachbarn.s01e02/eng.srt"),
    );
    video(&root, &format!("{show}/Season 1/die.nachbarn.s01e03.mkv"));
    video(&root, &format!("{show}/s02e01e02.mkv"));
    put(&root, &format!("{show}/folder.jpg"));
    let before = tree(&root);

    let films = library(&ctx, &admin, "Filme", "movies").await;
    let shows = library(&ctx, &admin, "Serien", "shows").await;
    // Abgleich, wie er in der Datenbank steht
    for sql in [
        "UPDATE titles SET matched_at = 1 WHERE folder NOT LIKE 'Ohne%'",
        "UPDATE titles SET title = 'Kevin: Allein zu Haus?' WHERE folder LIKE 'Kevin%'",
        "UPDATE titles SET title = 'Avatar - Aufbruch nach Pandora' WHERE folder LIKE 'Avatar%'",
        "UPDATE titles SET year = 1981 WHERE folder = 'Sammlung/Der Profi.mkv'",
        "UPDATE titles SET matched_at = NULL WHERE folder = 'Sammlung/Der Profi 2.mkv'",
        "UPDATE titles SET title = 'Doppelt' WHERE folder LIKE 'Doppelt%'",
        "UPDATE titles SET year = 2005, ended = 0, end_checked = 9999999999 WHERE kind = 'show'",
        "UPDATE episodes SET name = 'Der Einzug' WHERE season = 1 AND episode = 1",
        "UPDATE episodes SET name = 'Der Umzug' WHERE season = 1 AND episode = 2",
        "UPDATE episodes SET name = NULL WHERE NOT (season = 1 AND episode < 3)",
    ] {
        sqlx::query(sql).execute(&ctx.state.db).await.unwrap();
    }
    let rows_before = rows(&ctx).await;
    let id_of = |folder: &str| {
        let key = rows_before
            .iter()
            .find(|(key, path)| key.starts_with("titel") && path.as_str() == folder)
            .unwrap_or_else(|| panic!("{folder} fehlt: {rows_before:?}"))
            .0;
        key[6..].parse::<i64>().unwrap()
    };
    let (kevin_id, avatar_id) = (id_of("Kevin allein zuhaus (1990)"), id_of("Avatar (2009)"));

    // Vorschau
    let (s, _) = call(&ctx, "POST", "/api/v1/rename/scan", Some(&admin), None).await;
    assert_eq!(s, StatusCode::ACCEPTED);
    let seen = wait(
        &ctx,
        &admin,
        |v| v["scan"]["running"] == false && !v["plan"].is_null(),
        "/api/v1/rename",
    )
    .await;
    let plan = &seen["plan"];
    assert_eq!(
        (&plan["titles"], &plan["unmatched"]),
        (&json!(4), &json!(2)),
        "{plan}"
    );
    let names: Vec<(&str, &str, &str)> = plan["items"]
        .as_array()
        .unwrap()
        .iter()
        .map(|i| {
            (
                i["parent"].as_str().unwrap(),
                i["old"].as_str().unwrap(),
                i["new"].as_str().unwrap(),
            )
        })
        .collect();
    assert_eq!(
        names,
        [
            ("", "Avatar (2009)", "Avatar - Aufbruch nach Pandora (2009)"),
            (
                "",
                "Kevin allein zuhaus (1990)",
                "Kevin - Allein zu Haus (1990)"
            ),
            ("Sammlung", "Der Profi.mkv", "Der Profi (1981)"),
            ("", "Die Nachbarn", "Die Nachbarn (2005 - )"),
        ]
    );
    let skipped: Vec<(&str, &str, &str)> = plan["skipped"]
        .as_array()
        .unwrap()
        .iter()
        .map(|s| {
            (
                s["reason"].as_str().unwrap(),
                s["title"].as_str().unwrap(),
                s["path"].as_str().unwrap(),
            )
        })
        .collect();
    assert_eq!(
        skipped,
        [
            ("same_name", "Doppelt A (2000)", "Filme/Doppelt (2000)"),
            ("same_name", "Doppelt B (2000)", "Filme/Doppelt (2000)"),
        ]
    );
    let (_, detail) = call(
        &ctx,
        "GET",
        &format!("/api/v1/rename/titles/{kevin_id}"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        detail,
        json!({
            "rows": [
                {"old": "Filme/Kevin allein zuhaus (1990)",
                 "new": "Filme/Kevin - Allein zu Haus (1990)"},
                {"old": "Kevin.allein.zuhaus.1990.German.1080p.mkv",
                 "new": "Kevin - Allein zu Haus (1990).mkv"},
                {"old": "Kevin.allein.zuhaus.1990.German.1080p.de.srt",
                 "new": "Kevin - Allein zu Haus (1990).de.srt"},
                {"old": "Kevin allein zuhaus-trailer.mkv",
                 "new": "Kevin - Allein zu Haus (1990)-trailer.mkv"},
                {"old": "Trailer/Kevin allein zuhaus (1990) - Trailer.mkv",
                 "new": "Trailer/Kevin - Allein zu Haus (1990) - Trailer.mkv"},
            ],
            "stay": ["poster.jpg"],
        })
    );

    // Eine veraltete Vorschau startet nichts; von „Laufende Aufgaben“ aus geht es auch nicht
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/rename/run",
        Some(&admin),
        Some(json!({"plan": "alt"})),
    )
    .await;
    assert_eq!(
        (s, &v["code"]),
        (StatusCode::CONFLICT, &json!("plan_outdated"))
    );
    let (s, _) = call(&ctx, "POST", "/api/v1/tasks/rename", Some(&admin), None).await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Lauf ohne Avatar
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/rename/run",
        Some(&admin),
        Some(json!({"plan": plan["id"], "except": [avatar_id]})),
    )
    .await;
    assert_eq!(s, StatusCode::ACCEPTED, "{v}");
    let task = renamed(&ctx, &admin).await;
    assert_eq!(
        (
            &task["error"],
            &task["done"],
            &task["total"],
            &task["skipped"]
        ),
        (&Value::Null, &json!(3), &json!(3), &json!(0)),
        "{task}"
    );
    let after = tree(&root);
    let new_kevin = "Filme/Kevin - Allein zu Haus (1990)";
    let new_show = "Serien/Die Nachbarn (2005 - )";
    let expected: Vec<String> = [
        "Filme/Avatar (2009)/Avatar (2009) - 4K.mkv".to_owned(),
        "Filme/Avatar (2009)/Avatar (2009).mkv".to_owned(),
        "Filme/Doppelt A (2000)/a.mkv".to_owned(),
        "Filme/Doppelt B (2000)/b.mkv".to_owned(),
        format!("{new_kevin}/Kevin - Allein zu Haus (1990)-trailer.mkv"),
        format!("{new_kevin}/Kevin - Allein zu Haus (1990).de.srt"),
        format!("{new_kevin}/Kevin - Allein zu Haus (1990).mkv"),
        format!("{new_kevin}/Trailer/Kevin - Allein zu Haus (1990) - Trailer.mkv"),
        format!("{new_kevin}/notiz.txt"),
        format!("{new_kevin}/poster.jpg"),
        "Filme/Ohne Abgleich (2001)/x.mkv".to_owned(),
        // Der zweite Film daneben und seine Untertitel bleiben, wo sie sind
        "Filme/Sammlung/Der Profi (1981)/Der Profi (1981)-trailer.mkv".to_owned(),
        "Filme/Sammlung/Der Profi (1981)/Der Profi (1981).de.srt".to_owned(),
        "Filme/Sammlung/Der Profi (1981)/Der Profi (1981).mkv".to_owned(),
        "Filme/Sammlung/Der Profi (1981)/poster.jpg".to_owned(),
        "Filme/Sammlung/Der Profi 2.de.srt".to_owned(),
        "Filme/Sammlung/Der Profi 2.mkv".to_owned(),
        "Filme/Sammlung/Der Profi.couchowl.json.bak".to_owned(),
        format!("{new_show}/Staffel 01/S01E01 - Der Einzug.mkv"),
        format!("{new_show}/Staffel 01/S01E02 - Der Umzug-thumb.jpg"),
        format!("{new_show}/Staffel 01/S01E02 - Der Umzug.de.srt"),
        format!("{new_show}/Staffel 01/S01E02 - Der Umzug.mkv"),
        format!("{new_show}/Staffel 01/S01E03.mkv"),
        format!("{new_show}/Staffel 01/Subs/S01E02 - Der Umzug/eng.srt"),
        format!("{new_show}/Staffel 02/S02E01E02.mkv"),
        format!("{new_show}/folder.jpg"),
    ]
    .into();
    let mut expected = expected;
    expected.sort();
    assert_eq!(after, expected);

    // Dieselben Zeilen, neue Pfade; jede Datei der Datenbank liegt auf der Platte
    let rows_after = rows(&ctx).await;
    assert_eq!(
        rows_after.keys().collect::<Vec<_>>(),
        rows_before.keys().collect::<Vec<_>>()
    );
    assert_eq!(
        rows_after[&format!("titel {kevin_id}")],
        "Kevin - Allein zu Haus (1990)"
    );
    assert_eq!(
        rows_after[&format!("titel {}", id_of("Sammlung/Der Profi.mkv"))],
        "Sammlung/Der Profi (1981)"
    );
    let on_disk = |rows: &BTreeMap<String, String>| {
        for (key, path) in rows.iter().filter(|(key, _)| !key.starts_with("titel")) {
            let found = ["Filme", "Serien"]
                .iter()
                .any(|library| root.join(library).join(path).is_file());
            assert!(found, "{key}: {path} fehlt auf der Platte");
        }
    };
    on_disk(&rows_after);
    let poster: Vec<Option<String>> =
        sqlx::query_scalar("SELECT poster FROM titles WHERE id IN (?, ?) ORDER BY id")
            .bind(kevin_id)
            .bind(id_of("Sammlung/Der Profi.mkv"))
            .fetch_all(&ctx.state.db)
            .await
            .unwrap();
    let mut poster: Vec<String> = poster.into_iter().flatten().collect();
    poster.sort();
    assert_eq!(
        poster,
        [
            "Kevin - Allein zu Haus (1990)/poster.jpg",
            "Sammlung/Der Profi (1981)/poster.jpg"
        ]
    );
    // Untertitel hängen weiter an ihrem Video
    let subs = |path: &str| couchowl::subs::find(&root.join(path)).len();
    assert_eq!(
        subs(&format!("{new_kevin}/Kevin - Allein zu Haus (1990).mkv")),
        1
    );
    assert_eq!(
        subs(&format!("{new_show}/Staffel 01/S01E02 - Der Umzug.mkv")),
        2
    );
    assert_eq!(
        subs("Filme/Sammlung/Der Profi (1981)/Der Profi (1981).mkv"),
        1
    );

    // Erneutes Einlesen erkennt alles wieder: keine neuen Titel, keine vermissten, dieselben
    // Dateien, und der Titel aus dem Abgleich bleibt
    rescan(&ctx, &admin, films).await;
    rescan(&ctx, &admin, shows).await;
    assert_eq!(rows(&ctx).await, rows_after);
    let (missing, title): (i64, String) = sqlx::query_as(
        "SELECT (SELECT COUNT(*) FROM titles WHERE missing_since IS NOT NULL), title
         FROM titles WHERE id = ?",
    )
    .bind(kevin_id)
    .fetch_one(&ctx.state.db)
    .await
    .unwrap();
    assert_eq!((missing, title.as_str()), (0, "Kevin: Allein zu Haus?"));
    let episodes: Vec<(i64, i64, String)> = sqlx::query_as(
        "SELECT e.season, e.episode, f.path FROM episodes e JOIN files f ON f.episode_id = e.id
         ORDER BY 1, 2",
    )
    .fetch_all(&ctx.state.db)
    .await
    .unwrap();
    assert_eq!(
        episodes,
        [
            (
                1,
                1,
                "Die Nachbarn (2005 - )/Staffel 01/S01E01 - Der Einzug.mkv".to_owned()
            ),
            (
                1,
                2,
                "Die Nachbarn (2005 - )/Staffel 01/S01E02 - Der Umzug.mkv".to_owned()
            ),
            (
                1,
                3,
                "Die Nachbarn (2005 - )/Staffel 01/S01E03.mkv".to_owned()
            ),
            (
                2,
                1,
                "Die Nachbarn (2005 - )/Staffel 02/S02E01E02.mkv".to_owned()
            ),
        ]
    );

    // Eine zweite Vorschau findet nur noch Avatar
    let (s, _) = call(&ctx, "POST", "/api/v1/rename/scan", Some(&admin), None).await;
    assert_eq!(s, StatusCode::ACCEPTED);
    let again = wait(
        &ctx,
        &admin,
        |v| v["scan"]["running"] == false && !v["plan"].is_null(),
        "/api/v1/rename",
    )
    .await;
    assert_eq!(again["plan"]["titles"], 1, "{again}");
    assert_eq!(again["plan"]["items"][0]["old"], "Avatar (2009)");

    // Protokoll: wer, wie viel, und die Textdatei mit jedem Schritt
    let (_, runs) = call(&ctx, "GET", "/api/v1/rename/runs", Some(&admin), None).await;
    let run = &runs[0];
    assert_eq!(
        (
            &run["titles"],
            &run["files"],
            &run["skipped"],
            &run["open"],
            &run["undone_at"]
        ),
        (&json!(3), &json!(14), &json!(2), &json!(3), &Value::Null),
        "{run}"
    );
    assert!(run["user"].as_str().is_some_and(|u| !u.is_empty()));
    assert_eq!(
        run["rows"][0],
        json!({"old": "Filme/Kevin allein zuhaus (1990)",
               "new": "Filme/Kevin - Allein zu Haus (1990)"})
    );
    let run_id = run["id"].as_i64().unwrap();
    let (s, _, text) = fetch(
        &ctx,
        None,
        &format!("/api/v1/rename/runs/{run_id}/log"),
        Some(&admin),
        None,
    )
    .await;
    let text = String::from_utf8(text).unwrap();
    assert_eq!(s, StatusCode::OK);
    assert!(
        text.contains("+ Serien/Die Nachbarn/Staffel 02\r\n")
            && text.contains("Serien/Die Nachbarn/Season 1 → Serien/Die Nachbarn/Staffel 01\r\n"),
        "{text}"
    );

    // Zurücknehmen: Einen Ordner hat jemand inzwischen verschoben; er bleibt und wird
    // gemeldet, der Rest heißt wieder wie vorher
    std::fs::rename(
        root.join("Filme/Sammlung/Der Profi (1981)"),
        root.join("Filme/Sammlung/Verschoben"),
    )
    .unwrap();
    let (s, _) = call(
        &ctx,
        "POST",
        &format!("/api/v1/rename/runs/{run_id}/undo"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::ACCEPTED);
    let task = renamed(&ctx, &admin).await;
    assert_eq!(
        (&task["done"], &task["skipped"]),
        (&json!(3), &json!(1)),
        "{task}"
    );
    let (_, seen) = call(&ctx, "GET", "/api/v1/rename", Some(&admin), None).await;
    assert_eq!(
        seen["report"],
        json!({"run": run_id, "undone": 2, "skipped": ["Filme/Sammlung/Der Profi (1981)"]})
    );
    let (_, runs) = call(&ctx, "GET", "/api/v1/rename/runs", Some(&admin), None).await;
    assert_eq!(
        (&runs[0]["open"], &runs[0]["undone_at"]),
        (&json!(1), &Value::Null)
    );
    // Der Ordner liegt wieder richtig: Jetzt geht auch er zurück
    std::fs::rename(
        root.join("Filme/Sammlung/Verschoben"),
        root.join("Filme/Sammlung/Der Profi (1981)"),
    )
    .unwrap();
    let (s, _) = call(
        &ctx,
        "POST",
        &format!("/api/v1/rename/runs/{run_id}/undo"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::ACCEPTED);
    renamed(&ctx, &admin).await;
    assert_eq!(tree(&root), before);
    assert_eq!(rows(&ctx).await, rows_before);
    let (_, runs) = call(&ctx, "GET", "/api/v1/rename/runs", Some(&admin), None).await;
    assert_eq!(runs[0]["open"], 0);
    assert!(runs[0]["undone_at"].is_i64(), "{runs}");
    rescan(&ctx, &admin, films).await;
    rescan(&ctx, &admin, shows).await;
    assert_eq!(rows(&ctx).await, rows_before);
}

#[tokio::test]
async fn a_crash_in_the_middle_is_cleaned_up() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    let root = ctx.dir.path().join("media");
    video(&root, "Filme/Alt (1999)/alt.mkv");
    let films = library(&ctx, &admin, "Filme", "movies").await;
    // So sieht es nach einem Absturz aus: Die Datei ist umbenannt, der Ordner noch nicht,
    // die Datenbank weiß von nichts
    std::fs::rename(
        root.join("Filme/Alt (1999)/alt.mkv"),
        root.join("Filme/Alt (1999)/Neu (1999).mkv"),
    )
    .unwrap();
    sqlx::query("INSERT INTO rename_runs (id, started_at, user_name) VALUES (1, 1, 'Peter')")
        .execute(&ctx.state.db)
        .await
        .unwrap();
    for (kind, old, new) in [
        ("file", "Alt (1999)/alt.mkv", "Alt (1999)/Neu (1999).mkv"),
        ("dir", "Alt (1999)", "Neu (1999)"),
        ("folder", "Alt (1999)", "Neu (1999)"),
    ] {
        sqlx::query(
            "INSERT INTO rename_steps (run_id, library_id, title_id, kind, old, new)
             VALUES (1, ?, 1, ?, ?, ?)",
        )
        .bind(films)
        .bind(kind)
        .bind(old)
        .bind(new)
        .execute(&ctx.state.db)
        .await
        .unwrap();
    }
    couchowl::rename::recover(&ctx.state).await.unwrap();
    assert_eq!(tree(&root), ["Filme/Alt (1999)/alt.mkv"]);
    let left: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM rename_steps")
        .fetch_one(&ctx.state.db)
        .await
        .unwrap();
    assert_eq!(left, 0);
}

#[tokio::test]
async fn skipped_titles_say_why() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    let root = ctx.dir.path().join("media");
    video(&root, "Filme/Ohne Jahr/a.mkv");
    video(&root, "Filme/Raute (2020)/b.mkv");
    video(&root, "Filme/Gerade an (2010)/c.mkv");
    video(&root, "Filme/Belegt (2011)/d.mkv");
    video(&root, "Filme/Ziel (2011)/e.mkv");
    video(&root, "Filme/Passt schon (2012)/Passt schon (2012).mkv");
    video(&root, "Serien/Ende offen (2001)/S01E01.mkv");
    library(&ctx, &admin, "Filme", "movies").await;
    library(&ctx, &admin, "Serien", "shows").await;
    for sql in [
        "UPDATE titles SET matched_at = 1 WHERE folder != 'Ziel (2011)'",
        // Das Einlesen übergeht Namen, die mit „#“ beginnen
        "UPDATE titles SET title = '#Raute' WHERE folder LIKE 'Raute%'",
        "UPDATE titles SET title = 'Ziel' WHERE folder LIKE 'Belegt%'",
        "INSERT INTO progress (user_id, file_id, updated_at)
         SELECT 1, f.id, unixepoch() FROM files f WHERE f.path LIKE 'Gerade an%'",
        // Später im Ordner gelandet, noch nicht eingelesen
        "UPDATE files SET path = 'Ohne Jahr/weg.mkv' WHERE path = 'Ohne Jahr/a.mkv'",
        "UPDATE titles SET year = 1999 WHERE folder = 'Ohne Jahr'",
    ] {
        sqlx::query(sql).execute(&ctx.state.db).await.unwrap();
    }
    video(&root, "Filme/Kein Jahr/f.mkv");
    let (s, _) = call(&ctx, "POST", "/api/v1/rename/scan", Some(&admin), None).await;
    assert_eq!(s, StatusCode::ACCEPTED);
    // Solange die Vorschau läuft, startet keine zweite
    let seen = wait(
        &ctx,
        &admin,
        |v| v["scan"]["running"] == false && !v["plan"].is_null(),
        "/api/v1/rename",
    )
    .await;
    let plan = &seen["plan"];
    assert_eq!(
        (&plan["titles"], &plan["unmatched"]),
        (&json!(0), &json!(1)),
        "{plan}"
    );
    let mut skipped: Vec<(&str, &str)> = plan["skipped"]
        .as_array()
        .unwrap()
        .iter()
        .map(|s| (s["reason"].as_str().unwrap(), s["path"].as_str().unwrap()))
        .collect();
    skipped.sort_unstable();
    assert_eq!(
        skipped,
        [
            ("bad_name", "Filme/Raute (2020)"),
            ("no_end", "Serien/Ende offen (2001)"),
            ("playing", "Filme/Gerade an (2010)"),
            ("same_name", "Filme/Ziel (2011)"),
            ("stale", "Filme/Ohne Jahr"),
        ]
    );
    // Ohne Titel, die sich ändern, gibt es nichts zu starten außer einem leeren Lauf
    let (s, _) = call(
        &ctx,
        "POST",
        "/api/v1/rename/runs/99/undo",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);
    // Nur der Verwalter
    let (s, _) = call(&ctx, "GET", "/api/v1/rename", None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
}
