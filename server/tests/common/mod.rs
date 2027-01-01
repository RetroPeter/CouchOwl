//! Gemeinsame Testhilfen: Aufrufe der API und Anmeldung.
#![allow(dead_code)]

pub mod media;

use axum::body::Body;
use axum::http::{Request, StatusCode, header};
use couchowl::{app, config::Config, state::AppState};
use http_body_util::BodyExt;
use serde_json::{Value, json};
use tower::ServiceExt;

/// Eine Adresse, unter der nichts antwortet
pub const OFFLINE: &str = "http://127.0.0.1:9";

pub struct Ctx {
    pub state: AppState,
    pub dir: tempfile::TempDir,
}

pub async fn setup_ctx() -> Ctx {
    let dir = tempfile::tempdir().unwrap();
    let cfg = Config {
        data_dir: dir.path().join("data"),
        // Medienordner der Tests: `<dir>/media`
        media_dir: dir.path().join("media"),
        // Tests fragen keine Quelle im Netz: Nach dem Einlesen von Musik liefe sonst der
        // Abgleich bei MusicBrainz an
        musicbrainz_url: OFFLINE.into(),
        audiodb_url: OFFLINE.into(),
        lrclib_url: OFFLINE.into(),
        fanart_url: OFFLINE.into(),
        ..Config::default()
    };
    let state = AppState::open(cfg).await.unwrap();
    Ctx { state, dir }
}

pub async fn call(
    ctx: &Ctx,
    method: &str,
    uri: &str,
    token: Option<&str>,
    body: Option<Value>,
) -> (StatusCode, Value) {
    call_from(ctx, None, &[], method, uri, token, body).await
}

/// Wie `call`, mit der Adresse der Verbindung und weiteren Kopfzeilen (Proxy).
pub async fn call_from(
    ctx: &Ctx,
    peer: Option<&str>,
    headers: &[(&str, &str)],
    method: &str,
    uri: &str,
    token: Option<&str>,
    body: Option<Value>,
) -> (StatusCode, Value) {
    let mut req = Request::builder().method(method).uri(uri);
    for (name, value) in headers {
        req = req.header(*name, *value);
    }
    if let Some(t) = token {
        req = req.header(header::AUTHORIZATION, format!("Bearer {t}"));
    }
    let req = match body {
        Some(b) => req
            .header(header::CONTENT_TYPE, "application/json")
            .body(Body::from(b.to_string())),
        None => req.body(Body::empty()),
    }
    .unwrap();
    let mut req = req;
    if let Some(peer) = peer {
        req.extensions_mut().insert(axum::extract::ConnectInfo(
            format!("{peer}:5000")
                .parse::<std::net::SocketAddr>()
                .unwrap(),
        ));
    }
    let res = app(ctx.state.clone()).oneshot(req).await.unwrap();
    let status = res.status();
    let bytes = res.into_body().collect().await.unwrap().to_bytes();
    (
        status,
        serde_json::from_slice(&bytes).unwrap_or(Value::Null),
    )
}

pub async fn admin_token(ctx: &Ctx) -> String {
    let (s, v) = call(
        ctx,
        "POST",
        "/api/v1/system/setup",
        None,
        Some(json!({"username": "peter", "password": "geheim123"})),
    )
    .await;
    assert_eq!(s, StatusCode::OK, "{v}");
    v["access_token"].as_str().unwrap().to_string()
}

pub async fn login(ctx: &Ctx, username: &str, password: &str) -> (StatusCode, Value) {
    call(
        ctx,
        "POST",
        "/api/v1/auth/login",
        None,
        Some(json!({"username": username, "password": password})),
    )
    .await
}

/// Wie `call`, liefert aber Status, Kopfzeilen und den rohen Inhalt (Bilder, Dateien).
pub async fn fetch(
    ctx: &Ctx,
    peer: Option<&str>,
    uri: &str,
    token: Option<&str>,
    range: Option<&str>,
) -> (StatusCode, axum::http::HeaderMap, Vec<u8>) {
    let mut req = Request::get(uri);
    if let Some(t) = token {
        req = req.header(header::AUTHORIZATION, format!("Bearer {t}"));
    }
    if let Some(r) = range {
        req = req.header(header::RANGE, r);
    }
    let mut req = req.body(Body::empty()).unwrap();
    if let Some(peer) = peer {
        req.extensions_mut().insert(axum::extract::ConnectInfo(
            format!("{peer}:5000")
                .parse::<std::net::SocketAddr>()
                .unwrap(),
        ));
    }
    let res = app(ctx.state.clone()).oneshot(req).await.unwrap();
    let (status, headers) = (res.status(), res.headers().clone());
    let bytes = res.into_body().collect().await.unwrap().to_bytes();
    (status, headers, bytes.to_vec())
}
