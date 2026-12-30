//! Durchläuft die API wie die App: Einrichtung, Anmeldung, Benutzer, Einstellungen.

mod common;

use axum::http::StatusCode;
use common::*;
use serde_json::json;

#[tokio::test]
async fn setup_only_once_and_login_rules() {
    let ctx = setup_ctx().await;
    let (_, v) = call(&ctx, "GET", "/api/v1/system", None, None).await;
    // Die Nummer des Servers bleibt immer dieselbe
    let (_, again) = call(&ctx, "GET", "/api/v1/system", None, None).await;
    assert!(v["id"].as_str().unwrap().len() > 20);
    assert_eq!(v["id"], again["id"]);
    assert_eq!(v["name"], "CouchOwl");
    assert_eq!(v["setup_required"], true);
    // Eine Grafikeinheit gibt es nur, wenn umgewandelt wird
    assert!(v["transcode_hardware"].is_boolean());
    assert!(v["transcode"] == true || v["transcode_hardware"] == false);

    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/system/setup",
        None,
        Some(json!({"username": "peter", "password": "kurz"})),
    )
    .await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::BAD_REQUEST, Some("password_too_short"))
    );

    admin_token(&ctx).await;
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/system/setup",
        None,
        Some(json!({"username": "boese", "password": "geheim123"})),
    )
    .await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::CONFLICT, Some("already_set_up"))
    );

    let (s, _) = call(&ctx, "GET", "/api/v1/me", None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
    let (s, _) = call(&ctx, "GET", "/api/v1/me", Some("gefaelscht"), None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn login_lockout_and_token_rotation() {
    let ctx = setup_ctx().await;
    admin_token(&ctx).await;

    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(json!({"username": "Peter", "password": "geheim123"})),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let refresh = v["refresh_token"].as_str().unwrap().to_string();

    // Geht die Antwort unterwegs verloren, klappt derselbe Versuch noch einmal
    let renew = async || {
        call(
            &ctx,
            "POST",
            "/api/v1/auth/refresh",
            None,
            Some(json!({"refresh_token": refresh})),
        )
        .await
    };
    let (s, lost) = renew().await;
    assert_eq!(s, StatusCode::OK);
    let (s, _) = renew().await;
    assert_eq!(s, StatusCode::OK, "Antwort verloren, neuer Versuch");
    let (s, v2) = renew().await;
    assert_eq!(s, StatusCode::OK);
    let unused = lost["access_token"].as_str().unwrap();
    let (s, _) = call(&ctx, "GET", "/api/v1/me", Some(unused), None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);

    // Sobald die neuen Tokens in Gebrauch sind, ist das alte wertlos
    let access = v2["access_token"].as_str().unwrap();
    let (s, _) = call(&ctx, "GET", "/api/v1/me", Some(access), None).await;
    assert_eq!(s, StatusCode::OK);
    let (s, _) = call(
        &ctx,
        "POST",
        "/api/v1/auth/refresh",
        None,
        Some(json!({"refresh_token": refresh})),
    )
    .await;
    assert_eq!(
        s,
        StatusCode::UNAUTHORIZED,
        "altes Erneuerungstoken muss ungültig sein"
    );

    let access = v2["access_token"].as_str().unwrap();
    let (s, _) = call(&ctx, "POST", "/api/v1/auth/logout", Some(access), None).await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (s, _) = call(&ctx, "GET", "/api/v1/me", Some(access), None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);

    // 10 Fehlversuche vom selben Absender, dann ist er 15 Minuten gesperrt
    for _ in 0..10 {
        let (s, _) = call(
            &ctx,
            "POST",
            "/api/v1/auth/login",
            None,
            Some(json!({"username": "peter", "password": "falsch!!"})),
        )
        .await;
        assert_eq!(s, StatusCode::UNAUTHORIZED);
    }
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(json!({"username": "peter", "password": "geheim123"})),
    )
    .await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::TOO_MANY_REQUESTS, Some("too_many_attempts"))
    );
}

#[tokio::test]
async fn broken_json_gets_app_error_and_utf8() {
    use axum::body::Body;
    use axum::http::{Request, header};
    use http_body_util::BodyExt;
    use tower::ServiceExt;
    let ctx = setup_ctx().await;
    let req = Request::post("/api/v1/auth/login")
        .header(header::CONTENT_TYPE, "application/json")
        .body(Body::from(b"{\"username\":\"B\xfccher\"}".to_vec()))
        .unwrap();
    let res = couchowl::app(ctx.state.clone()).oneshot(req).await.unwrap();
    assert_eq!(res.status(), StatusCode::BAD_REQUEST);
    assert_eq!(
        res.headers()[header::CONTENT_TYPE],
        "application/json; charset=utf-8"
    );
    let body = res.into_body().collect().await.unwrap().to_bytes();
    assert_eq!(
        serde_json::from_slice::<serde_json::Value>(&body).unwrap(),
        json!({"code": "invalid_request"})
    );
}

#[tokio::test]
async fn users_roles_and_passwords() {
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;

    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/users",
        Some(&admin),
        Some(json!({"username": "gast", "password": "willkommen1", "can_change_password": false})),
    )
    .await;
    assert_eq!(s, StatusCode::CREATED, "{v}");
    let gast_id = v["id"].as_i64().unwrap();
    assert_eq!(v["display_name"], "gast");
    assert!(
        v.get("password_hash").is_none(),
        "Hash darf nie hinausgehen"
    );

    // Derselbe Name in anderer Schreibweise gilt als vergeben
    let (s, v) = call(
        &ctx,
        "POST",
        "/api/v1/users",
        Some(&admin),
        Some(json!({"username": "GAST", "password": "willkommen1"})),
    )
    .await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::CONFLICT, Some("already_exists"))
    );

    let (s, v) = login(&ctx, "gast", "willkommen1").await;
    assert_eq!(s, StatusCode::OK, "{v}");
    let gast = v["access_token"].as_str().unwrap().to_string();

    // Ohne Verwalter-Recht: keine Benutzerliste, kein Anlegen, kein Ändern
    for (method, uri) in [
        ("GET", "/api/v1/users".to_string()),
        ("POST", "/api/v1/users".to_string()),
        ("PATCH", format!("/api/v1/users/{gast_id}")),
        ("DELETE", "/api/v1/users/1".to_string()),
    ] {
        let body = (method != "GET" && method != "DELETE").then(|| json!({"is_admin": true}));
        let (s, _) = call(&ctx, method, &uri, Some(&gast), body).await;
        assert_eq!(s, StatusCode::FORBIDDEN, "{method} {uri}");
    }

    // Dieses Konto darf sein Passwort nicht selbst ändern
    let change = json!({"current_password": "willkommen1", "new_password": "ganzneu123"});
    let (s, v) = call(
        &ctx,
        "PUT",
        "/api/v1/me/password",
        Some(&gast),
        Some(change.clone()),
    )
    .await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::FORBIDDEN, Some("password_change_disabled"))
    );

    let (s, _) = call(
        &ctx,
        "PATCH",
        &format!("/api/v1/users/{gast_id}"),
        Some(&admin),
        Some(json!({"can_change_password": true})),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let wrong = json!({"current_password": "falsch123", "new_password": "ganzneu123"});
    let (s, v) = call(&ctx, "PUT", "/api/v1/me/password", Some(&gast), Some(wrong)).await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::FORBIDDEN, Some("wrong_password"))
    );

    // Nach dem Wechsel gilt nur noch die Anmeldung, die ihn ausgelöst hat
    let (_, v) = login(&ctx, "gast", "willkommen1").await;
    let other = v["access_token"].as_str().unwrap().to_string();
    let (s, _) = call(
        &ctx,
        "PUT",
        "/api/v1/me/password",
        Some(&gast),
        Some(change),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (s, _) = call(&ctx, "GET", "/api/v1/me", Some(&gast), None).await;
    assert_eq!(s, StatusCode::OK);
    let (s, _) = call(&ctx, "GET", "/api/v1/me", Some(&other), None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
    let (s, _) = login(&ctx, "gast", "willkommen1").await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);

    // Setzt der Verwalter ein Passwort, sind alle Anmeldungen dieses Benutzers beendet
    let (s, _) = call(
        &ctx,
        "PATCH",
        &format!("/api/v1/users/{gast_id}"),
        Some(&admin),
        Some(json!({"password": "vomverwalter1"})),
    )
    .await;
    assert_eq!(s, StatusCode::OK);
    let (s, _) = call(&ctx, "GET", "/api/v1/me", Some(&gast), None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);

    // Es bleibt immer ein Verwalter übrig
    let (s, v) = call(
        &ctx,
        "PATCH",
        "/api/v1/users/1",
        Some(&admin),
        Some(json!({"is_admin": false})),
    )
    .await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::BAD_REQUEST, Some("cannot_demote_self"))
    );
    let (s, v) = call(&ctx, "DELETE", "/api/v1/users/1", Some(&admin), None).await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::BAD_REQUEST, Some("cannot_delete_self"))
    );

    let (s, _) = call(
        &ctx,
        "DELETE",
        &format!("/api/v1/users/{gast_id}"),
        Some(&admin),
        None,
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (s, _) = login(&ctx, "gast", "vomverwalter1").await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn preferences_merge_per_key() {
    let ctx = setup_ctx().await;
    let token = admin_token(&ctx).await;
    let uri = "/api/v1/me/preferences";
    let (s, v) = call(&ctx, "GET", uri, Some(&token), None).await;
    assert_eq!((s, v), (StatusCode::OK, json!({})));

    let (s, _) = call(
        &ctx,
        "PATCH",
        uri,
        Some(&token),
        Some(json!({"appearance": "oled"})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    // Ein zweites Gerät ändert etwas anderes und überschreibt das erste nicht
    let (s, _) = call(
        &ctx,
        "PATCH",
        uri,
        Some(&token),
        Some(json!({"locale": "en"})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, v) = call(&ctx, "GET", uri, Some(&token), None).await;
    assert_eq!(v, json!({"appearance": "oled", "locale": "en"}));

    let (s, _) = call(
        &ctx,
        "PATCH",
        uri,
        Some(&token),
        Some(json!({"locale": null})),
    )
    .await;
    assert_eq!(s, StatusCode::NO_CONTENT);
    let (_, v) = call(&ctx, "GET", uri, Some(&token), None).await;
    assert_eq!(v, json!({"appearance": "oled"}));

    let (s, v) = call(
        &ctx,
        "PUT",
        uri,
        Some(&token),
        Some(json!(["keine", "Liste"])),
    )
    .await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::BAD_REQUEST, Some("invalid_preferences"))
    );
    let (s, _) = call(&ctx, "GET", uri, None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
}

#[tokio::test]
async fn home_network_only() {
    use axum::body::Body;
    use axum::extract::ConnectInfo;
    use axum::http::Request;
    use tower::ServiceExt;
    let dir = tempfile::tempdir().unwrap();
    let cfg = couchowl::config::Config {
        data_dir: dir.path().join("data"),
        network: "lan".into(),
        ..Default::default()
    };
    let state = couchowl::state::AppState::open(cfg).await.unwrap();
    for (peer, expected) in [
        ("192.168.178.20:5000", StatusCode::OK),
        ("203.0.113.7:5000", StatusCode::FORBIDDEN),
    ] {
        let mut req = Request::get("/api/v1/system").body(Body::empty()).unwrap();
        req.extensions_mut()
            .insert(ConnectInfo(peer.parse::<std::net::SocketAddr>().unwrap()));
        let res = couchowl::app(state.clone()).oneshot(req).await.unwrap();
        assert_eq!(res.status(), expected, "{peer}");
    }

    // Tippfehler in der Einstellung dürfen den Server nicht stillschweigend offen lassen
    let cfg = couchowl::config::Config {
        data_dir: dir.path().join("data2"),
        network: "heimnetz".into(),
        ..Default::default()
    };
    assert!(couchowl::state::AppState::open(cfg).await.is_err());
}

#[tokio::test]
async fn unknown_api_path_is_an_error_not_the_web_app() {
    let ctx = setup_ctx().await;
    let (s, v) = call(&ctx, "GET", "/api/v1/gibt-es-nicht", None, None).await;
    assert_eq!(
        (s, v["code"].as_str()),
        (StatusCode::NOT_FOUND, Some("not_found"))
    );
}

#[tokio::test]
async fn login_page_shows_accounts_only_at_home() {
    const HOME: Option<&str> = Some("192.168.178.20");
    const PAGE: &str = "/api/v1/system/login-page";
    const SETTINGS: &str = "/api/v1/settings/login-page";
    let ctx = setup_ctx().await;
    let admin = admin_token(&ctx).await;
    let (s, _) = call(
        &ctx,
        "POST",
        "/api/v1/users",
        Some(&admin),
        Some(json!({"username": "mara", "password": "geheim123", "display_name": "Mara"})),
    )
    .await;
    assert_eq!(s, StatusCode::CREATED);

    // Zu Hause: beide Konten, sortiert nach Anzeigename; nur Name, Anzeigename und Kontobild
    let (s, v) = call_from(&ctx, HOME, &[], "GET", PAGE, None, None).await;
    assert_eq!(s, StatusCode::OK);
    assert_eq!(
        v["accounts"],
        json!([
            {"username": "mara", "display_name": "Mara", "avatar": null},
            {"username": "peter", "display_name": "peter", "avatar": null}
        ])
    );
    // Noch keine Bibliothek, also keine Wand
    assert_eq!(v["wall"], json!([]));

    // Von außen, ohne bekannte Adresse und über einen unbekannten Proxy: nichts
    for (peer, headers) in [
        (Some("203.0.113.7"), &[][..]),
        (None, &[][..]),
        (
            Some("192.168.178.2"),
            &[("x-forwarded-for", "192.168.178.20")][..],
        ),
    ] {
        let (s, v) = call_from(&ctx, peer, headers, "GET", PAGE, None, None).await;
        assert_eq!(s, StatusCode::OK);
        assert_eq!(
            v,
            json!({"accounts": [], "wall": [], "background": null, "dim": 0, "greeting": ""}),
            "{peer:?}"
        );
    }

    // Einstellungen: nur der Verwalter, Vorgaben wie im Plan
    let (s, _) = call(&ctx, "GET", SETTINGS, None, None).await;
    assert_eq!(s, StatusCode::UNAUTHORIZED);
    let (_, mara) = login(&ctx, "mara", "geheim123").await;
    let mara = mara["access_token"].as_str().unwrap();
    let (s, _) = call(&ctx, "GET", SETTINGS, Some(mara), None).await;
    assert_eq!(s, StatusCode::FORBIDDEN);
    let (s, v) = call(&ctx, "GET", SETTINGS, Some(&admin), None).await;
    assert_eq!(s, StatusCode::OK);
    assert_eq!(
        v,
        json!({"show_accounts": true, "show_wall": true, "wall_max_age": 12, "wall_min_titles": 20,
            "custom_background": false, "dim": 50, "greeting": "", "server_name": ""})
    );

    // Unsinnige Werte und unbekannte Felder werden abgelehnt, gespeichert wird nichts davon
    for bad in [
        json!({"wall_max_age": 13}),
        json!({"wall_min_titles": 0}),
        json!({"wall_min_titles": 501}),
        json!({"zeige_alles": true}),
        json!({"dim": 95}),
        json!({"server_name": "x".repeat(61)}),
    ] {
        let (s, _) = call(&ctx, "PUT", SETTINGS, Some(&admin), Some(bad.clone())).await;
        assert!(s.is_client_error(), "{bad}");
    }
    let (s, _) = call(
        &ctx,
        "PUT",
        SETTINGS,
        Some(mara),
        Some(json!({"show_accounts": false})),
    )
    .await;
    assert_eq!(s, StatusCode::FORBIDDEN);

    // Konten ausgeschaltet: auch zu Hause keine Namen mehr; die Einstellung bleibt gespeichert
    let (s, v) = call(
        &ctx,
        "PUT",
        SETTINGS,
        Some(&admin),
        Some(json!({"show_accounts": false, "wall_max_age": 16, "wall_min_titles": 5})),
    )
    .await;
    assert_eq!(s, StatusCode::OK, "{v}");
    assert_eq!(
        v,
        json!({"show_accounts": false, "show_wall": true, "wall_max_age": 16, "wall_min_titles": 5,
            "custom_background": false, "dim": 50, "greeting": "", "server_name": ""})
    );
    let (_, v) = call(&ctx, "GET", SETTINGS, Some(&admin), None).await;
    assert_eq!(v["wall_max_age"], 16);
    let (_, v) = call_from(&ctx, HOME, &[], "GET", PAGE, None, None).await;
    assert_eq!(
        v,
        json!({"accounts": [], "wall": [], "background": null, "dim": 50, "greeting": ""})
    );
}
