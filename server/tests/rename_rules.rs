//! Die Regeln beim Umbenennen: Sammelordner auflösen, Fassungen eines Films zusammenlegen,
//! doppelt Abgeglichenes stehen lassen, geteilte Folgen, Folgen mit belegtem Namen und
//! Punkte am Namensanfang. Alles muss sich zurücknehmen lassen.

mod common;

use axum::http::StatusCode;
use common::media::*;
use common::*;
use serde_json::{Value, json};

const HDR: &str = "Filme/Der Herr der Ringe Sammlung";
const EXT: &str = "Der Herr der Ringe (1) - Die Gefährten (2001) (Extended)";
const REGRADE: &str = "Der Herr der Ringe (1) - Die Gefährten (2001) (Extended) (Regrade)";

async fn preview(ctx: &Ctx, admin: &str) -> Value {
    let (s, _) = call(ctx, "POST", "/api/v1/rename/scan", Some(admin), None).await;
    assert_eq!(s, StatusCode::ACCEPTED);
    let seen = wait(
        ctx,
        admin,
        |v| v["scan"]["running"] == false && !v["plan"].is_null(),
        "/api/v1/rename",
    )
    .await;
    seen["plan"].clone()
}

async fn sql(ctx: &Ctx, statements: &[&'static str]) {
    for statement in statements {
        sqlx::query(*statement)
            .execute(&ctx.state.db)
            .await
            .unwrap();
    }
}

#[tokio::test]
async fn collections_dissolve_versions_merge_and_all_comes_back() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    let root = ctx.dir.path().join("media");
    // Zwei Fassungen desselben Films in einem Sammelordner
    video(&root, &format!("{HDR}/{EXT}/{EXT}.mkv"));
    put(&root, &format!("{HDR}/{EXT}/poster.jpg"));
    video(&root, &format!("{HDR}/{REGRADE}/{REGRADE}.mkv"));
    // Derselbe Film zweimal, ohne Angabe einer Fassung
    video(&root, "Filme/Rio Bravo (1959)/Rio Bravo (1959).mkv");
    video(&root, "Filme/Western Sammlung/Rio Bravo/Rio Bravo.mkv");
    // Lose Filme in einem Sammelordner; einer ohne Abgleich bleibt. Allein zurückgelassen
    // hielte das Einlesen den Sammelordner für seinen Ordner: Der Sammelordner bleibt.
    video(&root, "Filme/Sammlung Lose/Kuessen.mkv");
    video(&root, "Filme/Sammlung Lose/Anderer Film.mkv");
    // Geteilte Folgen ohne Staffelordner
    let fisch = "Serien/Der Regenbogenfisch (1999)";
    video(
        &root,
        &format!("{fisch}/S01E01a - Maedchen sind doof [576p].mkv"),
    );
    video(
        &root,
        &format!("{fisch}/S01E01b - Regenbogen und der Puck [576p].mkv"),
    );
    put(
        &root,
        &format!("{fisch}/S01E01b - Regenbogen und der Puck [576p]-thumb.jpg"),
    );
    // Dieselbe Folge in zwei Auflösungen: Eine behält ihren Namen
    let arielle = "Serien/Arielle (1992)/Staffel 1";
    video(&root, &format!("{arielle}/S01E01 - Hilfe [1080p].mkv"));
    video(&root, &format!("{arielle}/S01E01 - Hilfe [480p].mkv"));
    let before = tree(&root);

    let films = library(&ctx, &admin, "Filme", "movies").await;
    let shows = library(&ctx, &admin, "Serien", "shows").await;
    sql(
        &ctx,
        &[
            "UPDATE titles SET matched_at = 1 WHERE folder NOT LIKE '%Anderer Film%'",
            "UPDATE titles SET title = 'Der Herr der Ringe - Die Gefährten', year = 2001,
                tmdb_id = '120' WHERE folder LIKE 'Der Herr der Ringe Sammlung/%'",
            "UPDATE titles SET title = 'Rio Bravo', year = 1959, tmdb_id = '301'
                WHERE folder LIKE '%Rio Bravo%'",
            "UPDATE titles SET title = '... denn zum Küssen sind sie da', year = 1997
                WHERE folder = 'Sammlung Lose/Kuessen.mkv'",
            "UPDATE titles SET title = 'Der Regenbogenfisch', year = 1999, ended = 1,
                end_year = 2000 WHERE folder LIKE 'Der Regenbogenfisch%'",
            "UPDATE titles SET title = 'Arielle die Meerjungfrau', year = 1992, ended = 1,
                end_year = 1994 WHERE folder LIKE 'Arielle%'",
            "UPDATE episodes SET name = 'Mädchen sind doof' WHERE title_id =
                (SELECT id FROM titles WHERE folder LIKE 'Der Regenbogenfisch%')",
            "UPDATE episodes SET name = 'Hilfe für das Walfischbaby' WHERE title_id =
                (SELECT id FROM titles WHERE folder LIKE 'Arielle%')",
        ],
    )
    .await;
    let rows_before = rows(&ctx).await;
    let id_of = |folder: &str| {
        let key = rows_before
            .iter()
            .find(|(key, path)| key.starts_with("titel") && path.as_str() == folder)
            .unwrap_or_else(|| panic!("{folder} fehlt: {rows_before:?}"))
            .0;
        key[6..].parse::<i64>().unwrap()
    };
    let keep = id_of(&format!("Der Herr der Ringe Sammlung/{EXT}"));
    let version = id_of(&format!("Der Herr der Ringe Sammlung/{REGRADE}"));

    // Ohne Einstellung werden Sammelordner aufgelöst
    let (_, options) = call(&ctx, "GET", "/api/v1/rename/options", Some(&admin), None).await;
    assert_eq!(options, json!({"flat": true}));
    let plan = preview(&ctx, &admin).await;
    assert_eq!(plan["flat"], true);
    let items: Vec<(&str, &str, bool, bool, &Value)> = plan["items"]
        .as_array()
        .unwrap()
        .iter()
        .map(|i| {
            (
                i["old"].as_str().unwrap(),
                i["new"].as_str().unwrap(),
                i["leaves"].as_bool().unwrap(),
                i["loose"].as_bool().unwrap(),
                &i["merged"],
            )
        })
        .collect();
    assert_eq!(
        items,
        [
            (
                EXT,
                "Der Herr der Ringe - Die Gefährten (2001)",
                true,
                false,
                &json!([REGRADE])
            ),
            (
                "Kuessen.mkv",
                "denn zum Küssen sind sie da (1997)",
                false,
                true,
                &json!([])
            ),
            (
                "Arielle (1992)",
                "Arielle die Meerjungfrau (1992 - 1994)",
                false,
                false,
                &json!([])
            ),
            (
                "Der Regenbogenfisch (1999)",
                "Der Regenbogenfisch (1999 - 2000)",
                false,
                false,
                &json!([])
            ),
        ],
        "{plan}"
    );
    let mut skipped: Vec<(String, String, Value)> = plan["skipped"]
        .as_array()
        .unwrap()
        .iter()
        .map(|s| {
            (
                s["reason"].as_str().unwrap().to_owned(),
                s["path"].as_str().unwrap().to_owned(),
                s.get("other").cloned().unwrap_or(Value::Null),
            )
        })
        .collect();
    skipped.sort_by(|a, b| a.1.cmp(&b.1));
    assert_eq!(
        skipped,
        [
            (
                "duplicate".to_owned(),
                "Filme/Rio Bravo (1959)".to_owned(),
                json!("Filme/Western Sammlung/Rio Bravo")
            ),
            (
                "duplicate".to_owned(),
                "Filme/Western Sammlung/Rio Bravo".to_owned(),
                json!("Filme/Rio Bravo (1959)")
            ),
            (
                "episode_kept".to_owned(),
                "Serien/Arielle (1992)/Staffel 1/S01E01 - Hilfe [480p].mkv".to_owned(),
                Value::Null
            ),
        ]
    );
    assert_eq!(
        plan["collections"],
        json!([
            {"path": HDR, "titles": 2, "left": [], "left_count": 0},
            {"path": "Filme/Sammlung Lose", "titles": 0, "left": ["Anderer Film.mkv"],
             "left_count": 1},
        ])
    );
    // Die Fassung steht bei dem Titel, zu dem sie kommt
    let (_, detail) = call(
        &ctx,
        "GET",
        &format!("/api/v1/rename/titles/{keep}"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        detail["rows"],
        json!([
            {"old": format!("{HDR}/{EXT}"),
             "new": "Filme/Der Herr der Ringe - Die Gefährten (2001)"},
            {"old": format!("{EXT}.mkv"),
             "new": "Der Herr der Ringe - Die Gefährten (2001) - Extended.mkv"},
            {"old": format!("{REGRADE}/{REGRADE}.mkv"),
             "new": "Der Herr der Ringe - Die Gefährten (2001) - Extended Regrade.mkv"},
        ])
    );

    // Lauf
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/rename/run",
        Some(&admin),
        Some(json!({"plan": plan["id"]})),
    )
    .await;
    assert_eq!(s, StatusCode::ACCEPTED, "{v}");
    let task = renamed(&ctx, &admin).await;
    assert_eq!(
        (&task["error"], &task["done"], &task["skipped"]),
        (&Value::Null, &json!(5), &json!(0)),
        "{task}"
    );
    let lotr = "Filme/Der Herr der Ringe - Die Gefährten (2001)";
    let kiss = "Filme/Sammlung Lose/denn zum Küssen sind sie da (1997)";
    let new_fisch = "Serien/Der Regenbogenfisch (1999 - 2000)/Staffel 01";
    let new_arielle = "Serien/Arielle die Meerjungfrau (1992 - 1994)/Staffel 01";
    let mut expected: Vec<String> = vec![
        format!("{lotr}/Der Herr der Ringe - Die Gefährten (2001) - Extended Regrade.mkv"),
        format!("{lotr}/Der Herr der Ringe - Die Gefährten (2001) - Extended.mkv"),
        format!("{lotr}/poster.jpg"),
        "Filme/Rio Bravo (1959)/Rio Bravo (1959).mkv".into(),
        "Filme/Sammlung Lose/Anderer Film.mkv".into(),
        "Filme/Western Sammlung/Rio Bravo/Rio Bravo.mkv".into(),
        format!("{kiss}/denn zum Küssen sind sie da (1997).mkv"),
        format!("{new_arielle}/S01E01 - Hilfe [480p].mkv"),
        format!("{new_arielle}/S01E01 - Hilfe für das Walfischbaby.mkv"),
        format!("{new_fisch}/S01E01a - Maedchen sind doof.mkv"),
        format!("{new_fisch}/S01E01b - Regenbogen und der Puck-thumb.jpg"),
        format!("{new_fisch}/S01E01b - Regenbogen und der Puck.mkv"),
    ];
    expected.sort();
    assert_eq!(tree(&root), expected);

    // Aus zwei Titeln wurde einer: Die Fassung ist ausgeblendet, ihre Datei gehört dem
    // anderen, und ein neues Einlesen sieht einen Film mit zwei Dateien
    let rows_after = rows(&ctx).await;
    assert!(!rows_after.contains_key(&format!("titel {version}")));
    assert_eq!(
        rows_after[&format!("titel {keep}")],
        "Der Herr der Ringe - Die Gefährten (2001)"
    );
    rescan(&ctx, &admin, films).await;
    rescan(&ctx, &admin, shows).await;
    assert_eq!(rows(&ctx).await, rows_after);
    let owners: Vec<i64> = sqlx::query_scalar(
        "SELECT DISTINCT title_id FROM files WHERE path LIKE 'Der Herr der Ringe - Die%'",
    )
    .fetch_all(&ctx.state.db)
    .await
    .unwrap();
    assert_eq!(owners, [keep]);

    // Zurücknehmen: alles wie vorher, die Fassung ist wieder ein eigener Titel
    let (_, runs) = call(&ctx, "GET", "/api/v1/rename/runs", Some(&admin), None).await;
    let run_id = runs[0]["id"].as_i64().unwrap();
    let (_, _, text) = fetch(
        &ctx,
        None,
        &format!("/api/v1/rename/runs/{run_id}/log"),
        Some(&admin),
        None,
    )
    .await;
    let text = String::from_utf8(text).unwrap();
    assert!(
        text.contains(&format!("- {HDR}\r\n")) && text.contains(&format!("- {HDR}/{REGRADE}\r\n")),
        "{text}"
    );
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
    assert_eq!(task["skipped"], 0, "{task}");
    assert_eq!(tree(&root), before);
    assert_eq!(rows(&ctx).await, rows_before);
    let back: Option<i64> = sqlx::query_scalar("SELECT missing_since FROM titles WHERE id = ?")
        .bind(version)
        .fetch_one(&ctx.state.db)
        .await
        .unwrap();
    assert_eq!(back, None);
    rescan(&ctx, &admin, films).await;
    rescan(&ctx, &admin, shows).await;
    assert_eq!(rows(&ctx).await, rows_before);

    // Ausgeschaltet bleiben Sammelordner, nur die Titel darin bekommen ihre Namen
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/rename/options",
        Some(&admin),
        Some(json!({"flat": false})),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let plan = preview(&ctx, &admin).await;
    assert_eq!(
        (&plan["flat"], &plan["collections"]),
        (&json!(false), &json!([]))
    );
    let (_, detail) = call(
        &ctx,
        "GET",
        &format!("/api/v1/rename/titles/{keep}"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(
        detail["rows"][0],
        json!({"old": format!("{HDR}/{EXT}"),
               "new": format!("{HDR}/Der Herr der Ringe - Die Gefährten (2001)")})
    );
}
