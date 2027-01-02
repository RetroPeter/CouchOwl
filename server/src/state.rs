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
    pub tickets: Arc<Mutex<HashMap<String, (crate::routes::playback::Target, i64)>>>,
    /// Für die Metadaten-Quellen und ihre Bilder
    pub http: reqwest::Client,
    /// Anmeldung bei TheTVDB: Prüfsumme von Schlüssel und PIN, dazu das Token
    pub tvdb_token: Arc<tokio::sync::Mutex<Option<(String, String)>>>,
    /// Stand der Aufgaben des Verwalters
    pub tasks: Arc<Mutex<HashMap<&'static str, crate::routes::tasks::TaskStatus>>>,
    /// Umwandeln beim Abspielen
    pub transcoder: Arc<crate::transcode::Transcoder>,
    /// Es liest immer nur eine Bibliothek ein; die anderen warten. Gleichzeitig hielte die
    /// große Schreibrunde der einen die Datenbank so lange, dass die andere abbräche.
    pub scans: Arc<tokio::sync::Mutex<()>>,
    /// Die Bibliothek, die gerade einliest: für „wartet auf …“ und zum Abbrechen beim Löschen
    pub scanning: Arc<Mutex<Option<Scanning>>>,
    /// Letzte Anfrage an MusicBrainz: Dort ist nur eine je Sekunde erlaubt
    pub musicbrainz_gate: Arc<tokio::sync::Mutex<Option<tokio::time::Instant>>>,
    /// Dasselbe für TheAudioDB (freier Schlüssel: 30 Anfragen je Minute)
    pub audiodb_gate: Arc<tokio::sync::Mutex<Option<tokio::time::Instant>>>,
    /// „Ordner und Dateien umbenennen“: Vorschau und was als Nächstes läuft
    pub rename: Arc<Mutex<crate::rename::Shared>>,
    /// „Bibliothek aufräumen“: die gewählten Arten und das letzte Ergebnis
    pub cleanup: Arc<Mutex<crate::cleanup::Job>>,
}

pub struct Scanning {
    pub library: i64,
    pub name: String,
    pub abort: tokio::task::AbortHandle,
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
        crate::routes::backups::take_restore(&cfg.data_dir)?;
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
            // Großzügig: Eine große Schreibrunde beim Einlesen hält die Datenbank auf der NAS
            // auch mal länger; Abgleich und Weiterschauen sollen dann warten statt scheitern
            .busy_timeout(Duration::from_secs(30));
        let db = SqlitePool::connect_with(opts).await?;
        sqlx::migrate!().run(&db).await?;
        // Ein beim letzten Lauf abgebrochenes Einlesen soll nicht für immer „läuft“ melden
        sqlx::query(
            "UPDATE libraries SET scan = json_set(scan, '$.running', json('false'),
                                             '$.waiting', json('false'))
             WHERE json_extract(scan, '$.running')",
        )
        .execute(&db)
        .await?;
        let http = reqwest::Client::builder()
            .timeout(Duration::from_secs(20))
            .connect_timeout(Duration::from_secs(8))
            // Keine Weiterleitungen: Geladen wird nur von den Rechnern der Quellen selbst
            .redirect(reqwest::redirect::Policy::none())
            .user_agent(concat!("CouchOwl/", env!("CARGO_PKG_VERSION")))
            .build()?;
        let transcoder = Arc::new(crate::transcode::Transcoder::detect(&cfg).await);
        Ok(Self {
            db,
            transcoder,
            http,
            tvdb_token: Arc::default(),
            tasks: Arc::default(),
            cfg: Arc::new(cfg),
            limits: Arc::default(),
            guard: Arc::new(guard),
            tickets: Arc::default(),
            scans: Arc::default(),
            scanning: Arc::default(),
            musicbrainz_gate: Arc::default(),
            audiodb_gate: Arc::default(),
            rename: Arc::default(),
            cleanup: Arc::default(),
        })
    }
}
