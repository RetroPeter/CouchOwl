use serde::Deserialize;
use std::path::PathBuf;

#[derive(Debug, Clone, Deserialize)]
#[serde(default)]
pub struct Config {
    /// Adresse und Port, z. B. "0.0.0.0:7070"
    pub bind: String,
    /// Ordner für Datenbank und Einstellungen
    #[serde(skip)]
    pub data_dir: PathBuf,
    /// Ordner mit der Weboberfläche (Web-Build der App); fehlt er, gibt es nur die Schnittstelle.
    pub web_dir: PathBuf,
    /// Eigene Reverse-Proxys, z. B. „private“ oder „172.16.0.0/12“ (siehe netguard)
    pub trusted_proxies: String,
    /// „lan“: nur Absender aus privaten Netzen; leer: alle
    pub network: String,
    /// Hier liegen die Medienordner; Bibliotheken gibt es nur darunter.
    pub media_dir: PathBuf,
    /// Adressen der Metadaten-Quellen; nur für Tests und eigene Zwischenspeicher zu ändern
    pub tmdb_url: String,
    pub tmdb_image_url: String,
    pub tvdb_url: String,
    pub omdb_url: String,
    pub musicbrainz_url: String,
    pub caa_url: String,
    pub audiodb_url: String,
    pub fanart_url: String,
    pub lrclib_url: String,
    /// Grafikeinheit für das Neukodieren: „vaapi“ (Intel, AMD), „nvenc“ (Nvidia) oder leer
    pub hwaccel: String,
    /// Gerät für VAAPI im Container
    pub vaapi_device: String,
    /// So viele Bilder kodiert der Server höchstens zugleich neu
    pub transcodes: usize,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            bind: "0.0.0.0:7070".into(),
            data_dir: PathBuf::from("data"),
            web_dir: PathBuf::from("web"),
            trusted_proxies: String::new(),
            network: String::new(),
            media_dir: PathBuf::from("/media"),
            tmdb_url: "https://api.themoviedb.org/3".into(),
            tmdb_image_url: "https://image.tmdb.org/t/p".into(),
            tvdb_url: "https://api4.thetvdb.com/v4".into(),
            omdb_url: "https://www.omdbapi.com".into(),
            musicbrainz_url: "https://musicbrainz.org/ws/2".into(),
            caa_url: "https://coverartarchive.org".into(),
            audiodb_url: "https://www.theaudiodb.com/api/v1/json".into(),
            fanart_url: "https://webservice.fanart.tv/v3".into(),
            lrclib_url: "https://lrclib.net/api".into(),
            hwaccel: String::new(),
            vaapi_device: "/dev/dri/renderD128".into(),
            transcodes: 2,
        }
    }
}

/// Liest `<Datenordner>/config.toml`, falls vorhanden. Umgebungsvariablen gewinnen.
pub fn load() -> Config {
    let data_dir =
        std::env::var_os("COUCHOWL_DATA").map_or_else(|| PathBuf::from("data"), PathBuf::from);
    let mut cfg = match std::fs::read_to_string(data_dir.join("config.toml")) {
        Ok(text) => toml::from_str(&text).unwrap_or_else(|e| {
            tracing::warn!("config.toml fehlerhaft, nutze Standardwerte: {e}");
            Config::default()
        }),
        Err(_) => Config::default(),
    };
    cfg.data_dir = data_dir;
    if let Ok(bind) = std::env::var("COUCHOWL_BIND") {
        cfg.bind = bind;
    }
    if let Some(web) = std::env::var_os("COUCHOWL_WEB") {
        cfg.web_dir = PathBuf::from(web);
    }
    if let Ok(v) = std::env::var("COUCHOWL_TRUSTED_PROXIES") {
        cfg.trusted_proxies = v;
    }
    if let Ok(v) = std::env::var("COUCHOWL_NETWORK") {
        cfg.network = v;
    }
    if let Some(media) = std::env::var_os("COUCHOWL_MEDIA") {
        cfg.media_dir = PathBuf::from(media);
    }
    if let Ok(v) = std::env::var("COUCHOWL_HWACCEL") {
        cfg.hwaccel = v;
    }
    if let Ok(v) = std::env::var("COUCHOWL_VAAPI_DEVICE") {
        cfg.vaapi_device = v;
    }
    if let Some(n) = std::env::var("COUCHOWL_TRANSCODES")
        .ok()
        .and_then(|v| v.trim().parse().ok())
    {
        cfg.transcodes = n;
    }
    cfg
}
