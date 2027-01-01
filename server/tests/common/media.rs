//! Testhilfen für Medienordner: Dateien anlegen, Bibliotheken einlesen, Aufgaben abwarten,
//! Pfade der Datenbank und der Platte vergleichen.

use super::*;
use axum::http::StatusCode;
use serde_json::{Value, json};
use std::collections::BTreeMap;
use std::path::Path;

pub fn put(root: &Path, path: &str) {
    let file = root.join(path);
    std::fs::create_dir_all(file.parent().unwrap()).unwrap();
    std::fs::write(file, b"x").unwrap();
}

pub fn video(root: &Path, path: &str) {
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

pub async fn wait(ctx: &Ctx, token: &str, check: impl Fn(&Value) -> bool, uri: &str) -> Value {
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
pub async fn renamed(ctx: &Ctx, token: &str) -> Value {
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

pub async fn library(ctx: &Ctx, admin: &str, name: &str, kind: &str) -> i64 {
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

pub async fn scan_done(ctx: &Ctx, admin: &str, id: i64) {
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

pub async fn rescan(ctx: &Ctx, admin: &str, id: i64) {
    let uri = format!("/api/v1/libraries/{id}/scan");
    let (s, _) = call(ctx, "POST", &uri, Some(admin), None).await;
    assert_eq!(s, StatusCode::ACCEPTED);
    scan_done(ctx, admin, id).await;
}

/// Alle Pfade der Datenbank mit ihrer Zeile: Titel, Dateien, Zusatzmaterial
pub async fn rows(ctx: &Ctx) -> BTreeMap<String, String> {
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
pub fn tree(root: &Path) -> Vec<String> {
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
