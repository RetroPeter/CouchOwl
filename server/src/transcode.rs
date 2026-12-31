//! Umwandeln beim Abspielen: `ffmpeg` liest die Datei und schreibt das Ergebnis direkt in
//! die Antwort. Es entstehen keine Zwischendateien; bricht der Player ab, endet `ffmpeg`.
//! Spulen heißt: neue Anfrage mit neuer Startstelle.

use crate::config::Config;
use crate::probe::MediaInfo;
use serde::Deserialize;
use std::ffi::OsString;
use std::path::Path;
use std::sync::Arc;
use std::time::Duration;
use tokio::sync::Semaphore;

/// Womit das Bild neu kodiert wird
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Encoder {
    Software,
    /// Intel (Quick Sync) und AMD unter Linux
    Vaapi,
    Nvenc,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum VideoMode {
    /// Bild unverändert durchreichen
    #[default]
    Copy,
    H264,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum AudioMode {
    Copy,
    #[default]
    Aac,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Container {
    /// Für Browser: eine Tonspur, keine Untertitel-Spuren
    #[default]
    Mp4,
    /// Für die Apps: alle Ton- und Untertitel-Spuren bleiben erhalten
    Mkv,
}

/// Was der Player bestellt (`?start=…&video=…`).
#[derive(Debug, Default, Deserialize)]
#[serde(default)]
pub struct Plan {
    /// Startstelle in Sekunden
    pub start: f64,
    pub video: VideoMode,
    /// Höchste Bildhöhe beim Neukodieren
    pub height: Option<i64>,
    /// Nummer der Tonspur (ab 0); ohne Angabe die Hauptspur
    pub audio: Option<usize>,
    pub acodec: AudioMode,
    /// Nummer der Bild-Untertitel (ab 0), die ins Bild gebrannt werden
    pub burn: Option<usize>,
    pub container: Container,
}

impl Plan {
    /// Neukodieren des Bildes kostet Rechenzeit; alles andere kaum.
    pub fn heavy(&self) -> bool {
        self.video == VideoMode::H264
    }

    /// Kurz fürs Protokoll: „Bild h264 1080, Ton aac Spur 0, ab 57 s, mkv“
    pub fn summary(&self) -> String {
        let video = match (self.video, self.height) {
            (VideoMode::H264, Some(h)) => format!("h264 {h}"),
            (VideoMode::H264, None) => "h264 volle Höhe".to_owned(),
            (VideoMode::Copy, _) => "kopiert".to_owned(),
        };
        // Matroska trägt die gewählte Tonspur unverändert
        let audio = match (self.container, self.audio) {
            (Container::Mkv, Some(n)) => format!("spur {n} kopiert"),
            (Container::Mkv, None) => "hauptspur kopiert".to_owned(),
            (Container::Mp4, Some(n)) => format!("{:?} Spur {n}", self.acodec),
            (Container::Mp4, None) => format!("{:?} Hauptspur", self.acodec),
        };
        let burn = self
            .burn
            .map(|n| format!(", Untertitel {n} eingebrannt"))
            .unwrap_or_default();
        format!(
            "Bild {video}, Ton {audio}{burn}, ab {:.0} s, {:?}",
            self.start, self.container
        )
        .to_lowercase()
    }

    pub fn mime(&self) -> &'static str {
        match self.container {
            Container::Mp4 => "video/mp4",
            Container::Mkv => "video/x-matroska",
        }
    }
}

/// Diese Tonformate darf MP4 unverändert tragen
const MP4_AUDIO: [&str; 5] = ["aac", "mp3", "ac3", "eac3", "opus"];
/// Untertitel, die als Bilder vorliegen (Blu-ray, DVD, DVB)
const IMAGE_SUBTITLES: [&str; 3] = ["hdmv_pgs_subtitle", "dvd_subtitle", "dvb_subtitle"];
const INVALID: &str = "invalid_plan";

/// Datenrate in kbit/s für eine Bildhöhe
fn bitrate(height: i64) -> i64 {
    match height {
        2000.. => 20_000,
        1000.. => 8_000,
        700.. => 4_000,
        460.. => 1_500,
        _ => 800,
    }
}

/// Der Aufruf von `ffmpeg`, der Textuntertitel `n` der Datei als WebVTT liefert: für den
/// Browser, der sie nicht selbst aus der Datei lesen kann. Bilduntertitel lassen sich nur
/// einbrennen.
pub fn subtitle_args(
    input: &Path,
    info: &MediaInfo,
    n: usize,
) -> Result<Vec<OsString>, &'static str> {
    let text = info
        .subtitles
        .get(n)
        .is_some_and(|s| !IMAGE_SUBTITLES.contains(&s.codec.as_str()));
    if !text {
        return Err(INVALID);
    }
    let mut a: Vec<OsString> = ["-hide_banner", "-loglevel", "error", "-nostdin", "-i"]
        .map(OsString::from)
        .into();
    a.push(input.into());
    let map = format!("0:s:{n}");
    a.extend(["-map", &map, "-f", "webvtt", "pipe:1"].map(OsString::from));
    Ok(a)
}

/// Dasselbe für einen Textuntertitel als eigene Datei (`.srt`, `.ass` …)
pub fn external_subtitle_args(input: &Path) -> Vec<OsString> {
    let mut a: Vec<OsString> = ["-hide_banner", "-loglevel", "error", "-nostdin", "-i"]
        .map(OsString::from)
        .into();
    a.push(input.into());
    a.extend(["-map", "0:s:0", "-f", "webvtt", "pipe:1"].map(OsString::from));
    a
}

/// Gewählte Tonspur, sonst die als Standard markierte, sonst die erste. Eine Nummer, die
/// es in der Datei nicht gibt, ist ein Fehler der Anfrage.
fn audio_index(plan: &Plan, info: &MediaInfo) -> Result<usize, &'static str> {
    match plan.audio {
        Some(i) if i < info.audio.len() => Ok(i),
        Some(_) => Err(INVALID),
        None => Ok(info.audio.iter().position(|t| t.default).unwrap_or(0)),
    }
}

/// Der Aufruf von `ffmpeg` für einen Plan. Prüft alles, was aus der Anfrage kommt, gegen
/// die Daten der Datei; in den Aufruf gelangen nur Zahlen und feste Wörter.
pub fn args(
    input: &Path,
    info: &MediaInfo,
    plan: &Plan,
    encoder: Encoder,
    vaapi_device: &str,
) -> Result<Vec<OsString>, &'static str> {
    if !plan.start.is_finite() || !(0.0..=1e6).contains(&plan.start) {
        return Err(INVALID);
    }
    let video = info.video.as_ref().ok_or(INVALID)?;
    let mut a: Vec<OsString> = Vec::new();
    let mut add = |items: &[&str]| a.extend(items.iter().map(OsString::from));
    add(&["-hide_banner", "-loglevel", "error", "-nostdin"]);
    let vaapi = plan.heavy() && encoder == Encoder::Vaapi;
    if vaapi {
        add(&["-vaapi_device", vaapi_device]);
    }
    if plan.start > 0.0 {
        add(&["-ss", &format!("{:.3}", plan.start)]);
    }
    add(&["-i"]);
    a.push(input.into());
    let mut add = |items: &[&str]| a.extend(items.iter().map(OsString::from));

    match plan.video {
        VideoMode::Copy => {
            if plan.burn.is_some() {
                return Err(INVALID);
            }
            add(&["-map", "0:V:0", "-c:v", "copy"]);
            // Ohne diese Marke spielen Apple-Geräte HEVC in MP4 nicht
            if plan.container == Container::Mp4 && video.codec == "hevc" {
                add(&["-tag:v", "hvc1"]);
            }
        }
        VideoMode::H264 => {
            // Ohne Vorgabe bleibt die Höhe der Datei (bis 4K)
            let wanted = plan.height.unwrap_or(2160).clamp(144, 2160);
            let fitting = if video.height > 0 {
                wanted.min(video.height)
            } else {
                wanted
            };
            // H.264 verlangt gerade Maße
            let height = fitting / 2 * 2;
            let mut chain = Vec::new();
            if height < video.height {
                chain.push(format!("scale=-2:{height}"));
            }
            if video.hdr.is_some() {
                // HDR auf normales Bild abbilden, sonst wirkt es blass
                chain.push(
                    "zscale=t=linear:npl=100,format=gbrpf32le,zscale=p=bt709,\
                     tonemap=tonemap=hable:desat=0,zscale=t=bt709:m=bt709:r=tv"
                        .into(),
                );
            }
            chain.push(
                if vaapi {
                    "format=nv12,hwupload"
                } else {
                    "format=yuv420p"
                }
                .into(),
            );
            let chain = chain.join(",");
            match plan.burn {
                Some(n) => {
                    let image = info
                        .subtitles
                        .get(n)
                        .is_some_and(|s| IMAGE_SUBTITLES.contains(&s.codec.as_str()));
                    if !image {
                        return Err(INVALID);
                    }
                    add(&[
                        "-filter_complex",
                        &format!(
                            "[0:s:{n}][0:V:0]scale2ref[s][v];[v][s]overlay[o];[o]{chain}[out]"
                        ),
                        "-map",
                        "[out]",
                    ]);
                }
                None => add(&["-map", "0:V:0", "-vf", &chain]),
            }
            let rate = format!("{}k", bitrate(height));
            let buffer = format!("{}k", bitrate(height) * 2);
            match encoder {
                Encoder::Software => add(&[
                    "-c:v", "libx264", "-preset", "veryfast", "-crf", "23", "-maxrate", &rate,
                    "-bufsize", &buffer,
                ]),
                Encoder::Vaapi => add(&["-c:v", "h264_vaapi", "-b:v", &rate, "-maxrate", &rate]),
                Encoder::Nvenc => add(&[
                    "-c:v",
                    "h264_nvenc",
                    "-preset",
                    "p4",
                    "-b:v",
                    &rate,
                    "-maxrate",
                    &rate,
                    "-bufsize",
                    &buffer,
                ]),
            }
            // Alle zwei Sekunden ein Einstiegsbild, damit das Bild zügig beginnt
            add(&["-force_key_frames", "expr:gte(t,n_forced*2)"]);
        }
    }

    match plan.container {
        Container::Mkv => {
            // Nur die gewählte Tonspur: Jede weitere liest und sendet die NAS umsonst mit
            if !info.audio.is_empty() {
                let index = audio_index(plan, info)?;
                add(&["-map", &format!("0:a:{index}"), "-c:a", "copy"]);
            }
            add(&["-map", "0:s?", "-map", "0:t?"]);
            add(&["-c:t", "copy"]);
            for (i, subtitle) in info.subtitles.iter().enumerate() {
                // Die Textuntertitel von MP4 kennt Matroska nicht
                let codec = if subtitle.codec == "mov_text" {
                    "srt"
                } else {
                    "copy"
                };
                add(&[&format!("-c:s:{i}"), codec]);
            }
            add(&["-f", "matroska"]);
        }
        Container::Mp4 => {
            if info.audio.is_empty() {
                add(&["-an"]);
            } else {
                let index = audio_index(plan, info)?;
                let track = &info.audio[index];
                add(&["-map", &format!("0:a:{index}")]);
                if plan.acodec == AudioMode::Copy && MP4_AUDIO.contains(&track.codec.as_str()) {
                    add(&["-c:a", "copy"]);
                } else if track.channels > 2 {
                    add(&["-c:a", "aac", "-ac", "6", "-b:a", "384k"]);
                } else {
                    add(&["-c:a", "aac", "-ac", "2", "-b:a", "192k"]);
                }
            }
            add(&["-sn", "-map_metadata", "-1"]);
            // In Stücken geschrieben, damit der Browser abspielt, während die Datei entsteht
            add(&[
                "-f",
                "mp4",
                "-movflags",
                "frag_keyframe+empty_moov+default_base_moof",
            ]);
        }
    }
    add(&[
        "-map_chapters",
        "-1",
        "-max_muxing_queue_size",
        "2048",
        "pipe:1",
    ]);
    Ok(a)
}

/// Was der Server umwandeln kann, und wie viel zugleich.
pub struct Transcoder {
    /// `None`: `ffmpeg` fehlt
    pub encoder: Option<Encoder>,
    pub vaapi_device: String,
    /// Plätze für das Neukodieren des Bildes
    pub heavy: Arc<Semaphore>,
    /// Plätze für Ton und Umpacken
    pub light: Arc<Semaphore>,
}

impl Transcoder {
    pub async fn detect(cfg: &Config) -> Self {
        let encoder = detect(cfg).await;
        match encoder {
            Some(e) => tracing::info!("Umwandlung bereit ({e:?})"),
            None => tracing::warn!("ffmpeg fehlt: Dateien laufen nur unverändert"),
        }
        Self {
            encoder,
            vaapi_device: cfg.vaapi_device.clone(),
            heavy: Arc::new(Semaphore::new(cfg.transcodes.clamp(1, 16))),
            light: Arc::new(Semaphore::new(16)),
        }
    }
}

async fn ffmpeg(args: &[&str]) -> bool {
    let mut command = tokio::process::Command::new("ffmpeg");
    command
        .args(args)
        .stdin(std::process::Stdio::null())
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::null())
        .kill_on_drop(true);
    tokio::time::timeout(Duration::from_secs(20), command.status())
        .await
        .is_ok_and(|status| status.is_ok_and(|s| s.success()))
}

/// Prüft beim Start, ob `ffmpeg` da ist und die gewünschte Grafikeinheit wirklich
/// kodiert. Scheitert die Probe, rechnet der Prozessor; so bleibt das Bild nie schwarz.
async fn detect(cfg: &Config) -> Option<Encoder> {
    if !ffmpeg(&["-version"]).await {
        return None;
    }
    let wanted = match cfg.hwaccel.trim() {
        "" | "none" => return Some(Encoder::Software),
        // Quick Sync läuft unter Linux über dieselbe Schnittstelle
        "vaapi" | "qsv" => Encoder::Vaapi,
        "nvenc" => Encoder::Nvenc,
        other => {
            tracing::warn!("COUCHOWL_HWACCEL: „{other}“ unbekannt (vaapi, nvenc, none)");
            return Some(Encoder::Software);
        }
    };
    let source = ["-f", "lavfi", "-i", "color=black:s=256x144:r=5:d=0.4"];
    let encode: &[&str] = match wanted {
        Encoder::Vaapi => &["-vf", "format=nv12,hwupload", "-c:v", "h264_vaapi"],
        _ => &["-c:v", "h264_nvenc"],
    };
    let mut probe = vec!["-hide_banner", "-loglevel", "error"];
    if wanted == Encoder::Vaapi {
        probe.extend(["-vaapi_device", cfg.vaapi_device.as_str()]);
    }
    probe.extend(source);
    probe.extend(encode);
    probe.extend(["-f", "null", "-"]);
    if ffmpeg(&probe).await {
        Some(wanted)
    } else {
        tracing::warn!("Grafikeinheit ({wanted:?}) kodiert nicht, der Prozessor rechnet");
        Some(Encoder::Software)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::probe::{Audio, Subtitle, Video};

    fn info(codec: &str, height: i64, hdr: Option<&str>) -> MediaInfo {
        MediaInfo {
            video: Some(Video {
                codec: codec.into(),
                width: height * 16 / 9,
                height,
                hdr: hdr.map(str::to_owned),
            }),
            audio: vec![
                Audio {
                    codec: "aac".into(),
                    channels: 2,
                    language: Some("eng".into()),
                    title: None,
                    default: false,
                },
                Audio {
                    codec: "dts".into(),
                    channels: 8,
                    language: Some("ger".into()),
                    title: None,
                    default: true,
                },
            ],
            subtitles: vec![
                Subtitle {
                    codec: "subrip".into(),
                    language: None,
                    title: None,
                    forced: false,
                    ..Default::default()
                },
                Subtitle {
                    codec: "hdmv_pgs_subtitle".into(),
                    language: None,
                    title: None,
                    forced: false,
                    ..Default::default()
                },
            ],
            ..Default::default()
        }
    }

    #[test]
    fn summary_names_picture_sound_and_start() {
        let plan = Plan {
            start: 57.4,
            video: VideoMode::H264,
            height: Some(1080),
            container: Container::Mkv,
            ..Default::default()
        };
        assert_eq!(
            plan.summary(),
            "bild h264 1080, ton hauptspur kopiert, ab 57 s, mkv"
        );
        let copy = Plan {
            audio: Some(1),
            acodec: AudioMode::Copy,
            burn: Some(0),
            ..Default::default()
        };
        assert!(
            copy.summary()
                .starts_with("bild kopiert, ton copy spur 1, untertitel 0")
        );
    }

    fn line(info: &MediaInfo, plan: &Plan, encoder: Encoder) -> String {
        args(
            Path::new("/media/Film.mkv"),
            info,
            plan,
            encoder,
            "/dev/dri/renderD128",
        )
        .unwrap()
        .iter()
        .map(|s| s.to_string_lossy().into_owned())
        .collect::<Vec<_>>()
        .join(" ")
    }

    #[test]
    fn dts_becomes_aac_and_the_picture_stays() {
        let got = line(
            &info("hevc", 2160, Some("hdr10")),
            &Plan::default(),
            Encoder::Software,
        );
        // Die Hauptspur ist die zweite; 7.1 wird 5.1
        assert!(got.contains("-map 0:V:0 -c:v copy -tag:v hvc1 -map 0:a:1 -c:a aac -ac 6"));
        assert!(got.ends_with("pipe:1") && !got.contains("-ss"));
    }

    #[test]
    fn playable_audio_is_copied_on_request() {
        let plan = Plan {
            audio: Some(0),
            acodec: AudioMode::Copy,
            start: 61.5,
            ..Default::default()
        };
        let got = line(&info("h264", 1080, None), &plan, Encoder::Software);
        assert!(got.contains("-ss 61.500 -i /media/Film.mkv"));
        assert!(got.contains("-map 0:a:0 -c:a copy") && !got.contains("hvc1"));
        // DTS lässt sich nicht durchreichen, auch wenn der Player es bestellt
        let dts = Plan {
            audio: Some(1),
            acodec: AudioMode::Copy,
            ..Default::default()
        };
        assert!(line(&info("h264", 1080, None), &dts, Encoder::Software).contains("-c:a aac"));
    }

    #[test]
    fn picture_is_scaled_tonemapped_and_never_enlarged() {
        let plan = Plan {
            video: VideoMode::H264,
            height: Some(720),
            ..Default::default()
        };
        let got = line(&info("hevc", 2160, Some("hdr10")), &plan, Encoder::Software);
        assert!(got.contains("-vf scale=-2:720,zscale=t=linear") && got.contains("format=yuv420p"));
        assert!(got.contains("-c:v libx264") && got.contains("-maxrate 4000k"));
        // Ohne Vorgabe bleibt die Höhe der Datei, auch in 4K
        let full = Plan {
            video: VideoMode::H264,
            ..Default::default()
        };
        let got = line(&info("hevc", 2160, None), &full, Encoder::Software);
        assert!(
            !got.contains("scale=") && got.contains("-maxrate 20000k"),
            "{got}"
        );
        // Eine kleine Datei bleibt klein
        let small = line(&info("mpeg2video", 576, None), &plan, Encoder::Nvenc);
        assert!(small.contains("-vf format=yuv420p -c:v h264_nvenc") && small.contains("1500k"));
        let vaapi = line(&info("hevc", 1080, None), &plan, Encoder::Vaapi);
        assert!(vaapi.contains("-vaapi_device /dev/dri/renderD128"));
        assert!(vaapi.contains("scale=-2:720,format=nv12,hwupload -c:v h264_vaapi"));
    }

    #[test]
    fn only_image_subtitles_burn_in() {
        let media = info("h264", 1080, None);
        let burn = |n, video| Plan {
            video,
            burn: Some(n),
            ..Default::default()
        };
        let got = line(&media, &burn(1, VideoMode::H264), Encoder::Software);
        assert!(got.contains("[0:s:1][0:V:0]scale2ref[s][v];[v][s]overlay[o]"));
        for bad in [
            burn(0, VideoMode::H264),
            burn(7, VideoMode::H264),
            burn(1, VideoMode::Copy),
        ] {
            assert!(args(Path::new("a.mkv"), &media, &bad, Encoder::Software, "").is_err());
        }
    }

    #[test]
    fn only_text_subtitles_become_webvtt() {
        let media = info("h264", 1080, None);
        let got = subtitle_args(Path::new("/media/Film.mkv"), &media, 0)
            .unwrap()
            .iter()
            .map(|s| s.to_string_lossy().into_owned())
            .collect::<Vec<_>>()
            .join(" ");
        assert!(got.ends_with("-i /media/Film.mkv -map 0:s:0 -f webvtt pipe:1"));
        // Spur 1 ist ein Bilduntertitel, Spur 7 gibt es nicht
        for bad in [1, 7] {
            assert!(subtitle_args(Path::new("a.mkv"), &media, bad).is_err());
        }
    }

    #[test]
    fn apps_get_one_sound_track_and_every_subtitle() {
        let mut plan = Plan {
            video: VideoMode::H264,
            container: Container::Mkv,
            ..Default::default()
        };
        let mut media = info("hevc", 2160, None);
        media.subtitles[0].codec = "mov_text".into();
        // Ohne Wahl die als Standard markierte Spur (hier 1), mit Wahl genau diese;
        // Untertitel alle
        let got = line(&media, &plan, Encoder::Software);
        assert!(
            got.contains("-map 0:a:1 -c:a copy -map 0:s? -map 0:t?"),
            "{got}"
        );
        assert!(!got.contains("0:a?"));
        assert!(got.contains("-c:s:0 srt -c:s:1 copy -f matroska"));
        plan.audio = Some(0);
        assert!(line(&media, &plan, Encoder::Software).contains("-map 0:a:0 -c:a copy"));
        plan.audio = Some(9);
        assert!(args(Path::new("a.mkv"), &media, &plan, Encoder::Software, "").is_err());
    }

    #[test]
    fn nonsense_is_refused() {
        let media = info("h264", 1080, None);
        let bad_audio = Plan {
            audio: Some(2),
            ..Default::default()
        };
        let bad_start = Plan {
            start: f64::NAN,
            ..Default::default()
        };
        for plan in [bad_audio, bad_start] {
            assert!(args(Path::new("a.mkv"), &media, &plan, Encoder::Software, "").is_err());
        }
        // Ohne Bild gibt es nichts umzuwandeln
        let audio_only = MediaInfo::default();
        assert!(
            args(
                Path::new("a.mkv"),
                &audio_only,
                &Plan::default(),
                Encoder::Software,
                ""
            )
            .is_err()
        );
    }
}
