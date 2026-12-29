use crate::config::Config;
use crate::netguard::{NetGuard, parse_list};
use crate::throttle::LoginLimits;
use sqlx::SqlitePool;
use sqlx::sqlite::{SqliteConnectOptions, SqliteJournalMode, SqliteSynchronous};
use std::collections::HashMap;
use std::sync::{Arc, Mutex};
use std::time::Duration;

#[derive(Clone)]
pub struct AppState {
    pub db: SqlitePool,
    pub cfg: Arc<Config>,
    pub limits: Arc<LoginLimits>,
    pub guard: Arc<NetGuard>,
    /// Karten für den Player: Prüfsumme der Karte → Datei und Ablaufzeit
    pub tickets: Arc<Mutex<HashMap<String, (i64, i64)>>>,
}

impl AppState {
    pub async fn open(cfg: Config) -> Result<Self, Box<dyn std::error::Error>> {
        // Falsche Einstellungen sollen auffallen, nicht stillschweigend offen lassen
        let guard = NetGuard {
            trusted_proxies: parse_list(&cfg.trusted_proxies)
                .map_err(|e| format!("COUCHOWL_TRUSTED_PROXIES: {e}"))?,
            lan_only: match cfg.network.trim() {
                "" | "all" => false,
                "lan" => true,
                other => {
                    return Err(format!("COUCHOWL_NETWORK: „{other}“ (erlaubt: lan, all)").into());
                }
            },
        };
        std::fs::create_dir_all(&cfg.data_dir)?;
        // Die Datenbank geht nur den Server etwas an.
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            if let Err(e) =
                std::fs::set_permissions(&cfg.data_dir, std::fs::Permissions::from_mode(0o700))
            {
                tracing::warn!("Rechte des Datenordners nicht einschränkbar: {e}");
            }
        }
        let opts = SqliteConnectOptions::new()
            .filename(cfg.data_dir.join("server.db"))
            .create_if_missing(true)
            .journal_mode(SqliteJournalMode::Wal)
            // Im WAL-Modus sicher und deutlich schneller als FULL
            .synchronous(SqliteSynchronous::Normal)
            .foreign_keys(true)
            // Zwischendaten im Speicher: im Container ist das Dateisystem schreibgeschützt,
            // SQLite fände sonst kein Temp-Verzeichnis
            .pragma("temp_store", "memory")
            .busy_timeout(Duration::from_secs(5));
        let db = SqlitePool::connect_with(opts).await?;
        sqlx::migrate!().run(&db).await?;
        // Ein beim letzten Lauf abgebrochenes Einlesen soll nicht für immer „läuft“ melden
        sqlx::query(
            "UPDATE libraries SET scan = json_set(scan, '$.running', json('false'))
             WHERE json_extract(scan, '$.running')",
        )
        .execute(&db)
        .await?;
        Ok(Self {
            db,
            cfg: Arc::new(cfg),
            limits: Arc::default(),
            guard: Arc::new(guard),
            tickets: Arc::default(),
        })
    }
}
