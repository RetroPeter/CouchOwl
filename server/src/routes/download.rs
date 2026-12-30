//! Herunterladen auf das Gerät. Die App lädt im Hintergrund über die Download-Dienste des
//! Systems, oft über Stunden, auch nach einem Neustart des Servers weiter. Ein Zugriffstoken
//! gilt dafür zu kurz; deshalb gibt es einen signierten Link: Konto, Datei und Ablauf,
//! unterschrieben mit einem geheimen Schlüssel des Servers (HMAC-SHA256). Bei jedem Abruf
//! prüft der Server erneut, ob das Konto die Datei sehen und herunterladen darf.

use super::playback::{Target, sees};
use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use crate::now;
use crate::state::AppState;
use axum::Json;
use axum::extract::{Path, Query, Request, State};
use axum::http::StatusCode;
use axum::response::Response;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

/// So lange gilt ein Link
const LINK_TTL: i64 = 7 * 86_400;
const SECRET_KEY: &str = "download_secret";

/// HMAC-SHA256 nach RFC 2104, hexadezimal
fn hmac(key: &[u8], message: &str) -> String {
    let mut block = [0u8; 64];
    if key.len() > 64 {
        block[..32].copy_from_slice(&Sha256::digest(key));
    } else {
        block[..key.len()].copy_from_slice(key);
    }
    let pad = |byte: u8| block.iter().map(|b| b ^ byte).collect::<Vec<u8>>();
    let inner = Sha256::new()
        .chain_update(pad(0x36))
        .chain_update(message.as_bytes())
        .finalize();
    let outer = Sha256::new()
        .chain_update(pad(0x5c))
        .chain_update(inner)
        .finalize();
    outer.iter().map(|b| format!("{b:02x}")).collect()
}

/// Vergleich in gleicher Zeit, damit die Antwortzeit nichts über die Unterschrift verrät
fn same(a: &str, b: &str) -> bool {
    a.len() == b.len()
        && a.bytes()
            .zip(b.bytes())
            .fold(0, |acc, (x, y)| acc | (x ^ y))
            == 0
}

async fn secret(state: &AppState) -> ApiResult<String> {
    if let Some(s) = super::system::setting(&state.db, SECRET_KEY).await? {
        return Ok(s);
    }
    // Zwei erste Anfragen zugleich: Der zuerst gespeicherte Schlüssel gilt
    sqlx::query("INSERT OR IGNORE INTO settings (key, value) VALUES (?, ?)")
        .bind(SECRET_KEY)
        .bind(crate::auth::random_token())
        .execute(&state.db)
        .await?;
    super::system::setting(&state.db, SECRET_KEY)
        .await?
        .ok_or(ApiError::INTERNAL)
}

fn message(user: i64, file: i64, expires: i64) -> String {
    format!("download:{user}:{file}:{expires}")
}

/// Darf das Konto herunterladen und die Datei sehen?
async fn allowed(state: &AppState, user: &CurrentUser, file: i64) -> ApiResult<()> {
    let may: bool = sqlx::query_scalar("SELECT is_admin OR can_download FROM users WHERE id = ?")
        .bind(user.id)
        .fetch_one(&state.db)
        .await?;
    if !may {
        return Err(ApiError::new(StatusCode::FORBIDDEN, "download_not_allowed"));
    }
    if !sees(state, user, Target::File(file)).await? {
        return Err(ApiError::not_found("not_found"));
    }
    Ok(())
}

#[derive(Serialize)]
pub struct Link {
    /// Pfad ab der Server-Adresse
    url: String,
    expires_in: i64,
}

/// Signierter Link zum Herunterladen einer Datei
pub async fn link(
    State(state): State<AppState>,
    user: CurrentUser,
    Path(file): Path<i64>,
) -> ApiResult<Json<Link>> {
    allowed(&state, &user, file).await?;
    let expires = now() + LINK_TTL;
    let sig = hmac(
        secret(&state).await?.as_bytes(),
        &message(user.id, file, expires),
    );
    Ok(Json(Link {
        url: format!(
            "/api/v1/files/{file}/download?u={}&e={expires}&s={sig}",
            user.id
        ),
        expires_in: LINK_TTL,
    }))
}

#[derive(Deserialize)]
pub struct Signed {
    u: i64,
    e: i64,
    s: String,
}

/// Die Datei selbst, mit Bereichen zum Fortsetzen. Nur mit gültigem signiertem Link.
pub async fn file(
    State(state): State<AppState>,
    Path(id): Path<i64>,
    Query(q): Query<Signed>,
    req: Request,
) -> ApiResult<Response> {
    let denied = || ApiError::new(StatusCode::FORBIDDEN, "invalid_link");
    if q.e < now() {
        return Err(denied());
    }
    let expected = hmac(secret(&state).await?.as_bytes(), &message(q.u, id, q.e));
    if !same(&expected, &q.s) {
        return Err(denied());
    }
    // Das Konto von damals, mit seinen heutigen Rechten
    let user: CurrentUser = sqlx::query_as(
        "SELECT u.id, u.is_admin, u.max_age, u.hide_unrated,
                COALESCE((SELECT group_concat(library_id) FROM user_blocked_libraries b
                          WHERE b.user_id = u.id), '') AS blocked
         FROM users u WHERE u.id = ?",
    )
    .bind(q.u)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(denied)?;
    allowed(&state, &user, id).await?;
    let found = sqlx::query_as(
        "SELECT l.path, f.path FROM files f JOIN libraries l ON l.id = f.library_id
         WHERE f.id = ?",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?;
    super::titles::serve(&state, found, req, "no-store").await
}

#[cfg(test)]
mod tests {
    #[test]
    fn hmac_matches_rfc_4231() {
        // Testfall 2 aus RFC 4231
        assert_eq!(
            super::hmac(b"Jefe", "what do ya want for nothing?"),
            "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
        );
        assert!(super::same("abc", "abc") && !super::same("abc", "abd") && !super::same("a", "ab"));
    }
}
