//! Technische Daten einer Mediendatei über `ffprobe`: Laufzeit, Bild, Ton, Untertitel.

use serde::{Deserialize, Serialize};
use std::path::Path;
use std::time::Duration;

/// Länger darf eine Datei nicht brauchen (hängendes Netzlaufwerk).
const TIMEOUT: Duration = Duration::from_secs(60);

/// So liegt das Ergebnis in der Datenbank, und so bekommt es die App.
#[derive(Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct MediaInfo {
    pub duration_s: Option<f64>,
    pub container: Option<String>,
    pub video: Option<Video>,
    pub audio: Vec<Audio>,
    pub subtitles: Vec<Subtitle>,
}

#[derive(Debug, PartialEq, Serialize, Deserialize)]
pub struct Video {
    pub codec: String,
    pub width: i64,
    pub height: i64,
    /// „hdr10“, „hlg“ oder „dolby_vision“; ohne: SDR
    pub hdr: Option<String>,
}

#[derive(Debug, PartialEq, Serialize, Deserialize)]
pub struct Audio {
    pub codec: String,
    pub channels: i64,
    pub language: Option<String>,
    pub title: Option<String>,
    pub default: bool,
}

#[derive(Debug, PartialEq, Serialize, Deserialize)]
pub struct Subtitle {
    pub codec: String,
    pub language: Option<String>,
    pub title: Option<String>,
    pub forced: bool,
}

#[derive(Deserialize)]
struct Raw {
    format: Option<RawFormat>,
    #[serde(default)]
    streams: Vec<RawStream>,
}

#[derive(Deserialize)]
struct RawFormat {
    duration: Option<String>,
    format_name: Option<String>,
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct RawStream {
    codec_type: String,
    codec_name: Option<String>,
    width: Option<i64>,
    height: Option<i64>,
    channels: Option<i64>,
    color_transfer: Option<String>,
    tags: RawTags,
    disposition: RawDisposition,
    side_data_list: Vec<RawSideData>,
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct RawTags {
    language: Option<String>,
    title: Option<String>,
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct RawDisposition {
    default: i64,
    forced: i64,
    attached_pic: i64,
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct RawSideData {
    side_data_type: String,
}

/// Liest die JSON-Ausgabe von `ffprobe -show_format -show_streams`.
pub fn parse(json: &str) -> Option<MediaInfo> {
    let raw: Raw = serde_json::from_str(json).ok()?;
    let mut info = MediaInfo {
        duration_s: raw
            .format
            .as_ref()
            .and_then(|f| f.duration.as_deref()?.parse().ok()),
        // ffprobe nennt alle Namen des Formats, etwa „matroska,webm“
        container: raw
            .format
            .and_then(|f| f.format_name?.split(',').next().map(str::to_owned)),
        ..Default::default()
    };
    for s in raw.streams {
        let codec = s.codec_name.unwrap_or_default();
        // „und“ heißt bei ffprobe: Sprache nicht angegeben
        let language = s.tags.language.filter(|l| l != "und");
        match s.codec_type.as_str() {
            // Eingebettete Coverbilder zählen als Videospur, sind aber keine
            "video" if info.video.is_none() && s.disposition.attached_pic == 0 => {
                let dolby = s
                    .side_data_list
                    .iter()
                    .any(|d| d.side_data_type.contains("DOVI"));
                info.video = Some(Video {
                    codec,
                    width: s.width.unwrap_or(0),
                    height: s.height.unwrap_or(0),
                    hdr: match s.color_transfer.as_deref() {
                        _ if dolby => Some("dolby_vision"),
                        Some("smpte2084") => Some("hdr10"),
                        Some("arib-std-b67") => Some("hlg"),
                        _ => None,
                    }
                    .map(str::to_owned),
                });
            }
            "audio" => info.audio.push(Audio {
                codec,
                channels: s.channels.unwrap_or(0),
                language,
                title: s.tags.title,
                default: s.disposition.default == 1,
            }),
            "subtitle" => info.subtitles.push(Subtitle {
                codec,
                language,
                title: s.tags.title,
                forced: s.disposition.forced == 1,
            }),
            _ => {}
        }
    }
    Some(info)
}

/// Fragt `ffprobe`. `None`: Programm fehlt, Datei unlesbar oder keine Mediendatei.
pub async fn run(file: &Path) -> Option<MediaInfo> {
    let mut command = tokio::process::Command::new("ffprobe");
    command
        .args(["-v", "quiet", "-print_format", "json"])
        .args(["-show_format", "-show_streams"])
        .arg(file)
        .stdin(std::process::Stdio::null())
        .kill_on_drop(true);
    let output = tokio::time::timeout(TIMEOUT, command.output())
        .await
        .ok()?
        .ok()?;
    if !output.status.success() {
        return None;
    }
    parse(std::str::from_utf8(&output.stdout).ok()?)
}

/// Gibt es `ffprobe` auf diesem System?
pub async fn available() -> bool {
    tokio::process::Command::new("ffprobe")
        .arg("-version")
        .stdin(std::process::Stdio::null())
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::null())
        .status()
        .await
        .is_ok_and(|s| s.success())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn real_ffprobe_output() {
        let json = std::fs::read_to_string(format!(
            "{}/../testdata/ffprobe/sample.json",
            env!("CARGO_MANIFEST_DIR")
        ))
        .unwrap();
        let info = parse(&json).unwrap();
        assert_eq!(info.container.as_deref(), Some("matroska"));
        assert!((info.duration_s.unwrap() - 2.066).abs() < 0.001);
        assert_eq!(
            info.video,
            Some(Video {
                codec: "h264".into(),
                width: 1920,
                height: 1080,
                hdr: None
            })
        );
        assert_eq!(info.audio.len(), 2);
        assert_eq!(
            info.audio[0],
            Audio {
                codec: "ac3".into(),
                channels: 6,
                language: Some("ger".into()),
                title: Some("Deutsch 5.1".into()),
                default: true
            }
        );
        assert_eq!(
            (info.audio[1].codec.as_str(), info.audio[1].default),
            ("aac", false)
        );
        assert_eq!(
            info.subtitles,
            [Subtitle {
                codec: "subrip".into(),
                language: Some("ger".into()),
                title: None,
                forced: true
            }]
        );
    }

    #[test]
    fn hdr_cover_art_and_garbage() {
        let info = parse(
            r#"{"streams":[
                {"codec_type":"video","codec_name":"mjpeg","disposition":{"attached_pic":1}},
                {"codec_type":"video","codec_name":"hevc","width":3840,"height":2160,
                 "color_transfer":"smpte2084",
                 "side_data_list":[{"side_data_type":"DOVI configuration record"}]},
                {"codec_type":"audio","codec_name":"dts","channels":8,"tags":{"language":"und"}}
            ]}"#,
        )
        .unwrap();
        let video = info.video.unwrap();
        assert_eq!(
            (video.codec.as_str(), video.hdr.as_deref()),
            ("hevc", Some("dolby_vision"))
        );
        assert_eq!(info.audio[0].language, None);
        assert_eq!(info.duration_s, None);
        assert_eq!(parse("kein json"), None);
    }
}
