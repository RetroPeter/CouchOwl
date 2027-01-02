use couchowl::{config, state::AppState};
use tracing_subscriber::EnvFilter;

/// Für Dockers HEALTHCHECK: fragt den laufenden Server lokal ab. Ohne Shell und ohne curl im Image.
fn healthcheck(bind: &str) -> bool {
    use std::io::{Read, Write};
    let port = bind.rsplit(':').next().unwrap_or("7070");
    let Ok(mut stream) = std::net::TcpStream::connect(format!("127.0.0.1:{port}")) else {
        return false;
    };
    stream
        .set_read_timeout(Some(std::time::Duration::from_secs(3)))
        .ok();
    let mut head = [0u8; 12];
    stream
        .write_all(b"GET /api/v1/system HTTP/1.0\r\nHost: localhost\r\n\r\n")
        .is_ok()
        && stream.read_exact(&mut head).is_ok()
        && head.ends_with(b"200")
}

#[tokio::main]
async fn main() {
    if std::env::args().nth(1).as_deref() == Some("healthcheck") {
        std::process::exit(i32::from(!healthcheck(&config::load().bind)));
    }
    tracing_subscriber::fmt()
        .with_env_filter(
            EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new("info")),
        )
        // Farben nur im Terminal; im Container-Log wären es Steuerzeichen.
        .with_ansi(std::io::IsTerminal::is_terminal(&std::io::stdout()))
        .init();

    let state = match AppState::open(config::load()).await {
        Ok(s) => s,
        Err(e) => {
            tracing::error!("Start fehlgeschlagen: {e}");
            std::process::exit(1);
        }
    };

    // Vor allem anderen: Ein beim Umbenennen abgebrochener Titel geht auf der Platte zurück,
    // bevor ein Einlesen den halben Stand sieht
    if let Err(e) = couchowl::rename::recover(&state).await {
        tracing::error!("Umbenennen: Aufräumen nach Abbruch fehlgeschlagen ({e})");
    }
    // Die Liste der Aufgaben zeigt auch nach dem Neustart, wann was zuletzt lief
    couchowl::routes::tasks::restore(&state).await;
    tokio::spawn(couchowl::routes::backups::daily(state.clone()));
    tokio::spawn(couchowl::segments::nightly(state.clone()));
    tokio::spawn(couchowl::meta::ratings::nightly(state.clone()));
    // Jahre, die noch nicht bei der Quelle nachgesehen wurden (nach dem Update auf 0.2.3)
    if couchowl::meta::years::pending(&state.db)
        .await
        .unwrap_or(false)
    {
        couchowl::routes::tasks::start(&state, couchowl::routes::tasks::YEARS);
    }
    let bind = state.cfg.bind.clone();
    let listener = match tokio::net::TcpListener::bind(&bind).await {
        Ok(l) => l,
        Err(e) => {
            tracing::error!("Adresse {bind} nicht verfügbar: {e}");
            std::process::exit(1);
        }
    };
    tracing::info!(
        "{} {} läuft auf {bind}",
        couchowl::NAME,
        env!("CARGO_PKG_VERSION")
    );
    // Mit Verbindungsdaten, damit das Protokoll den Absender von Fehlversuchen nennt
    axum::serve(
        listener,
        couchowl::app(state).into_make_service_with_connect_info::<std::net::SocketAddr>(),
    )
    .with_graceful_shutdown(async {
        tokio::signal::ctrl_c().await.ok();
    })
    .await
    .ok();
}
