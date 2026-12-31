//! Automatischer Abgleich (Einstellungen, Prüfliste) und „Für dich gemischt“ über die API.

mod common;

use axum::http::StatusCode;
use common::*;
use serde_json::json;

async fn exec(ctx: &Ctx, sql: &'static str) {
    sqlx::query(sql).execute(&ctx.state.db).await.unwrap();
}

#[tokio::test]
async fn settings_review_and_never() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    exec(
        &ctx,
        "INSERT INTO libraries (id, name, kind, path, created_at) VALUES (1, 'Filme', 'movies', 'Filme', 0)",
    )
    .await;
    exec(
        &ctx,
        "INSERT INTO titles (id, library_id, kind, folder, title, year, added_at) VALUES
           (1, 1, 'movie', 'Rostrot (2022)', 'Rostrot', 2022, 0),
           (2, 1, 'movie', 'Urlaub', 'Urlaub', NULL, 0),
           (3, 1, 'movie', 'Dune', 'Dune', NULL, 0)",
    )
    .await;
    let best = json!({"source": "tmdb", "id": "7", "title": "Rostrot", "year": 2022,
        "image": null, "score": 72, "runtime_min": 118, "seasons": null});
    sqlx::query(
        "INSERT INTO auto_review (title_id, reason, best, second, created_at) VALUES
           (1, 'close', ?, NULL, 0), (2, 'none', NULL, NULL, 0)",
    )
    .bind(best.to_string())
    .execute(&ctx.state.db)
    .await
    .unwrap();

    // Vorgaben, Prüfung der Werte, Speichern
    let (s, v) = call(
        &ctx,
        "GET",
        "/api/v1/libraries/1/auto-match",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    assert_eq!(v["min_score"], 80);
    assert_eq!(v["lead"], 15);
    assert!(!v["fields"].as_array().unwrap().contains(&json!("title")));
    let mut bad = v.clone();
    bad["fields"] = json!(["password"]);
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/libraries/1/auto-match",
        Some(&admin),
        Some(bad),
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST);
    let mut new = v.clone();
    new["min_score"] = json!(70);
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/libraries/1/auto-match",
        Some(&admin),
        Some(new),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let (_, v) = call(
        &ctx,
        "GET",
        "/api/v1/libraries/1/auto-match",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(v["min_score"], 70);
    let (s, _) = call(
        &ctx,
        "GET",
        "/api/v1/libraries/9/auto-match",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Die Reiter der Prüfliste
    let (s, v) = call(
        &ctx,
        "GET",
        "/api/v1/auto-match/review?tab=unsure",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    // „Dune“ hat der automatische Abgleich nie versucht, und es hat keine Angaben: auch offen
    assert_eq!(v["counts"], json!({"unsure": 1, "none": 2, "never": 0}));
    assert_eq!(v["open"], json!([3, 1, 2]));
    assert_eq!(v["items"][0]["title"], "Rostrot");
    assert_eq!(v["items"][0]["reason"], "close");
    assert_eq!(v["items"][0]["best"]["score"], 72);
    let (_, v) = call(
        &ctx,
        "GET",
        "/api/v1/auto-match/review?tab=none&library=1",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        (&v["items"][0]["title"], &v["items"][0]["reason"]),
        (&json!("Dune"), &json!("untried"))
    );
    assert_eq!(v["items"][1]["title"], "Urlaub");

    // „Nie abgleichen“ nimmt den Titel aus der Liste, „Wieder abgleichen“ gibt ihn frei
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/titles/2/auto-never",
        Some(&admin),
        Some(json!({"never": true})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, v) = call(
        &ctx,
        "GET",
        "/api/v1/auto-match/review?tab=never",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(v["counts"], json!({"unsure": 1, "none": 1, "never": 1}));
    assert_eq!(v["items"][0]["title"], "Urlaub");
    assert!(v["items"][0]["reason"].is_null());
    let (_, t) = call(&ctx, "GET", "/api/v1/titles/2", Some(&admin), None).await;
    assert_eq!(t["auto_never"], true);
    call(
        &ctx,
        "PUT",
        "/api/v1/titles/2/auto-never",
        Some(&admin),
        Some(json!({"never": false})),
    )
    .await;
    let (_, v) = call(
        &ctx,
        "GET",
        "/api/v1/auto-match/review?tab=never",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(v["counts"]["never"], 0);

    // „Passt“ ohne Schlüssel bei der Quelle: Fehler, nichts geändert
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/auto-match/review/1/accept",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::BAD_REQUEST, "{v}");
    assert_eq!(v["code"], "no_key");
    // Ohne Eintrag in der Prüfliste gibt es nichts zu übernehmen
    let (s, _) = call(
        &ctx,
        "POST",
        "/api/v1/auto-match/review/3/accept",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);

    // Nur für den Verwalter
    let (s, _) = call(
        &ctx,
        "GET",
        "/api/v1/auto-match/review?tab=unsure",
        None,
        None,
    )
    .await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn mixes_follow_what_was_heard() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    exec(
        &ctx,
        "INSERT INTO libraries (id, name, kind, path, created_at) VALUES (1, 'Musik', 'music', 'Musik', 0)",
    )
    .await;
    exec(
        &ctx,
        "INSERT INTO albums (id, library_id, artist, name, added_at) VALUES
           (1, 1, 'Atlantis', 'Bald ist Weihnacht', 0), (2, 1, 'Ida Sand', 'Sommer', 0)",
    )
    .await;
    for i in 1..=24 {
        let (album, genre) = if i <= 12 { (1, "Schlager") } else { (2, "Pop") };
        sqlx::query(
            "INSERT INTO tracks (id, library_id, album_id, path, size, mtime, title, artist, genre)
             VALUES (?, 1, ?, ?, 1, 1, ?, 'X', ?)",
        )
        .bind(i)
        .bind(album)
        .bind(format!("a/{i}.mp3"))
        .bind(format!("Stück {i}"))
        .bind(genre)
        .execute(&ctx.state.db)
        .await
        .unwrap();
    }
    // Ohne Hörverlauf: Genre-Mix (häufigstes Genre) und „Noch nie gehört“
    let (s, v) = call(&ctx, "GET", "/api/v1/music/mixes", Some(&admin), None).await;
    assert_eq!(s, StatusCode::OK);
    let kinds: Vec<&str> = v
        .as_array()
        .unwrap()
        .iter()
        .map(|m| m["kind"].as_str().unwrap())
        .collect();
    assert_eq!(kinds, ["genre", "new"]);
    assert_eq!(v[1]["count"], 24);
    assert_eq!(v[1]["albums"].as_array().unwrap().len(), 2);

    // Gehört: Pop wird Lieblingsgenre, „Oft gehört“ erscheint mit genug Stücken
    for i in 13..=24 {
        let (s, _) = call(
            &ctx,
            "POST",
            &format!("/api/v1/tracks/{i}/played"),
            Some(&admin),
            None,
        )
        .await;
        assert_eq!(s, StatusCode::NO_CONTENT);
    }
    let (s, _) = call(
        &ctx,
        "POST",
        "/api/v1/tracks/999/played",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);
    let (_, v) = call(&ctx, "GET", "/api/v1/music/mixes", Some(&admin), None).await;
    let kinds: Vec<&str> = v
        .as_array()
        .unwrap()
        .iter()
        .map(|m| m["kind"].as_str().unwrap())
        .collect();
    assert_eq!(kinds, ["genre", "often", "new"]);
    assert_eq!(v[0]["genre"], "Pop");
    let (s, list) = call(&ctx, "GET", "/api/v1/music/mixes/new", Some(&admin), None).await;
    assert_eq!(s, StatusCode::OK);
    // Nur das noch nie gehörte Album
    assert!(list.as_array().unwrap().iter().all(|t| t["album_id"] == 1));
    let (s, _) = call(
        &ctx,
        "GET",
        "/api/v1/music/mixes/quatsch",
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NOT_FOUND);
    // Lange nicht gehört: Hörverlauf vor drei Monaten
    exec(
        &ctx,
        "UPDATE track_plays SET played_at = played_at - 90 * 86400",
    )
    .await;
    let (_, v) = call(&ctx, "GET", "/api/v1/music/mixes", Some(&admin), None).await;
    assert!(v.as_array().unwrap().iter().any(|m| m["kind"] == "old"));
}
