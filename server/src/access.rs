//! Jugendschutz: was ein Konto sehen darf. Alle Abfragen auf Titel, Alben und Dateien
//! hängen dieselbe Bedingung an, damit gesperrte Titel nirgends auftauchen: nicht in
//! Listen, Suche, Weiterschauen, Personen und auch nicht beim direkten Aufruf.

use crate::auth::CurrentUser;
use crate::error::{ApiError, ApiResult};
use axum::http::StatusCode;
use sqlx::SqlitePool;

/// Wählbare Altersgrenzen (FSK); `None` heißt ohne Grenze
pub const AGES: [i64; 5] = [0, 6, 12, 16, 18];

impl CurrentUser {
    /// Gesperrte Bibliotheken als Zahlen. Sie kommen aus der eigenen Datenbank; nur Ziffern
    /// überleben, damit nie etwas anderes in eine Abfrage gerät.
    fn blocked_ids(&self) -> Vec<i64> {
        self.blocked
            .split(',')
            .filter_map(|id| id.trim().parse().ok())
            .collect()
    }

    /// SQL-Bedingung: Die Bibliothek in `library` (z. B. `t.library_id`) ist nicht gesperrt.
    pub fn sees_library(&self, library: &str) -> String {
        match self.blocked_ids().as_slice() {
            _ if self.is_admin => "1".into(),
            [] => "1".into(),
            ids => {
                let list: Vec<String> = ids.iter().map(i64::to_string).collect();
                format!("{library} NOT IN ({})", list.join(","))
            }
        }
    }

    /// SQL-Bedingung für einen Titel unter dem Kürzel `t`: Bibliothek frei und Altersgrenze
    /// eingehalten. Ohne Grenze zählt „ohne Freigabe ausblenden“ nicht.
    pub fn sees_title(&self, t: &str) -> String {
        if self.is_admin {
            return "1".into();
        }
        let age = match self.max_age {
            None => "1".into(),
            Some(max) if self.hide_unrated => format!("{t}.age IS NOT NULL AND {t}.age <= {max}"),
            Some(max) => format!("({t}.age IS NULL OR {t}.age <= {max})"),
        };
        format!(
            "({} AND {age})",
            self.sees_library(&format!("{t}.library_id"))
        )
    }
}

/// Ein gesperrter Titel antwortet wie ein nicht vorhandener, damit nichts verrät, dass es
/// ihn gibt.
pub async fn title_visible(db: &SqlitePool, user: &CurrentUser, id: i64) -> ApiResult<()> {
    sqlx::query_scalar::<_, i64>(sqlx::AssertSqlSafe(format!(
        "SELECT 1 FROM titles t WHERE t.id = ? AND {}",
        user.sees_title("t")
    )))
    .bind(id)
    .fetch_optional(db)
    .await?
    .map(|_| ())
    .ok_or(ApiError::new(StatusCode::NOT_FOUND, "not_found"))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn user(admin: bool, max_age: Option<i64>, hide_unrated: bool, blocked: &str) -> CurrentUser {
        CurrentUser {
            id: 2,
            is_admin: admin,
            max_age,
            hide_unrated,
            blocked: blocked.into(),
        }
    }

    #[test]
    fn conditions() {
        assert_eq!(user(true, Some(6), true, "1,2").sees_title("t"), "1");
        assert_eq!(user(false, None, true, "").sees_title("t"), "(1 AND 1)");
        assert_eq!(
            user(false, Some(12), false, "3, 4").sees_title("t"),
            "(t.library_id NOT IN (3,4) AND (t.age IS NULL OR t.age <= 12))"
        );
        assert_eq!(
            user(false, Some(12), true, "x").sees_title("x"),
            "(1 AND x.age IS NOT NULL AND x.age <= 12)"
        );
    }
}
