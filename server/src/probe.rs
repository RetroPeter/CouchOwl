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
    pub chapters: Vec<Chapter>,
}

#[derive(Debug, PartialEq, Serialize, Deserialize)]
pub struct Chapter {
    pub start_s: f64,
    pub title: Option<String>,
}

/// Was in einem Musikstück steht (von Picard oder einem anderen Programm eingetragen)
#[derive(Debug, Default, PartialEq)]
pub struct AudioTags {
    pub title: Option<String>,
    pub artist: Option<String>,
    pub album: Option<String>,
    pub album_artist: Option<String>,
    /// Sampler-Kennzeichen (iTunes `cpil`, ID3 `TCMP`)
    pub compilation: bool,
    pub track_no: Option<i64>,
    pub disc_no: Option<i64>,
    pub year: Option<i64>,
    pub genre: Option<String>,
    pub duration_s: Option<f64>,
    pub codec: Option<String>,
    /// ReplayGain in dB, z. B. aus „-6.54 dB“
    pub track_gain: Option<f64>,
    pub album_gain: Option<f64>,
    /// Nummern bei MusicBrainz, von Picard eingetragen
    pub mb_album: Option<String>,
    pub mb_album_artist: Option<String>,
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

#[derive(Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct Subtitle {
    pub codec: String,
    pub language: Option<String>,
    pub title: Option<String>,
    pub forced: bool,
    /// Für Hörgeschädigte; nur bei eigenen Dateien aus dem Namen bekannt
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub sdh: bool,
    /// Eigene Datei neben dem Video (`subs.rs`), nicht in der Datenbank gespeichert
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub external: bool,
}

#[derive(Deserialize)]
struct Raw {
    format: Option<RawFormat>,
    #[serde(default)]
    streams: Vec<RawStream>,
    #[serde(default)]
    chapters: Vec<RawChapter>,
}

#[derive(Deserialize, Default)]
#[serde(default)]
struct RawChapter {
    start_time: Option<String>,
    tags: Tags,
}

#[derive(Deserialize)]
struct RawFormat {
    duration: Option<String>,
    format_name: Option<String>,
    #[serde(default)]
    tags: Tags,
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
    tags: Tags,
    disposition: RawDisposition,
    side_data_list: Vec<RawSideData>,
}

/// Die Namen der Felder schreibt jedes Format anders groß („ARTIST“, „Artist“, „artist“).
#[derive(Deserialize, Default)]
#[serde(transparent)]
struct Tags(std::collections::HashMap<String, serde_json::Value>);

impl Tags {
    fn get(&self, names: &[&str]) -> Option<String> {
        self.0
            .iter()
            .find(|(key, _)| names.iter().any(|n| key.eq_ignore_ascii_case(n)))
            .and_then(|(_, value)| value.as_str())
            .map(str::trim)
            .filter(|v| !v.is_empty())
            .map(str::to_owned)
    }

    /// „3“ oder „3/12“ → 3
    fn number(&self, names: &[&str]) -> Option<i64> {
        self.get(names)?.split('/').next()?.trim().parse().ok()
    }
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
        let language = s.tags.get(&["language"]).filter(|l| l != "und");
        let title = s.tags.get(&["title"]);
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
                title,
                default: s.disposition.default == 1,
            }),
            "subtitle" => info.subtitles.push(Subtitle {
                codec,
                language,
                title,
                forced: s.disposition.forced == 1,
                ..Subtitle::default()
            }),
            _ => {}
        }
    }
    info.chapters = raw
        .chapters
        .into_iter()
        .filter_map(|c| {
            Some(Chapter {
                start_s: c.start_time?.parse().ok()?,
                title: c.tags.get(&["title"]),
            })
        })
        .collect();
    Some(info)
}

/// Liest die Angaben eines Musikstücks aus derselben Ausgabe. Bei Ogg und Opus stehen sie
/// an der Tonspur statt an der Datei.
pub fn parse_tags(json: &str) -> Option<AudioTags> {
    let raw: Raw = serde_json::from_str(json).ok()?;
    let audio = raw.streams.iter().find(|s| s.codec_type == "audio")?;
    let format = raw.format.as_ref();
    let get = |names: &[&str]| {
        format
            .and_then(|f| f.tags.get(names))
            .or_else(|| audio.tags.get(names))
    };
    let number = |names: &[&str]| {
        format
            .and_then(|f| f.tags.number(names))
            .or_else(|| audio.tags.number(names))
    };
    Some(AudioTags {
        title: get(&["title"]),
        artist: get(&["artist"]),
        album: get(&["album"]),
        album_artist: get(&["album_artist", "albumartist", "album artist"]),
        compilation: get(&["compilation", "itunescompilation", "tcmp"])
            .is_some_and(|v| v == "1" || v.eq_ignore_ascii_case("true")),
        track_no: number(&["track", "tracknumber"]),
        disc_no: number(&["disc", "discnumber"]),
        year: get(&["date", "year", "originaldate"])
            .and_then(|d| d.get(..4)?.parse().ok())
            .filter(|y| (1000..=2200).contains(y)),
        genre: get(&["genre"]),
        duration_s: format.and_then(|f| f.duration.as_deref()?.parse().ok()),
        codec: audio.codec_name.clone(),
        track_gain: get(&["replaygain_track_gain"]).and_then(|g| gain(&g)),
        album_gain: get(&["replaygain_album_gain"]).and_then(|g| gain(&g)),
        mb_album: get(&["musicbrainz_albumid", "musicbrainz album id"]).and_then(|v| mbid(&v)),
        mb_album_artist: get(&["musicbrainz_albumartistid", "musicbrainz album artist id"])
            .and_then(|v| mbid(&v)),
    })
}

/// Die erste Nummer aus „id1/id2“ oder „id1; id2“, wenn sie wie eine MusicBrainz-Nummer aussieht
pub fn mbid(text: &str) -> Option<String> {
    let first = text
        .split(['/', ';', ','])
        .next()?
        .trim()
        .to_ascii_lowercase();
    is_mbid(&first).then_some(first)
}

/// 8-4-4-4-12 Zeichen aus 0–9 und a–f
pub fn is_mbid(text: &str) -> bool {
    let parts: Vec<&str> = text.split('-').collect();
    parts.iter().map(|p| p.len()).eq([8, 4, 4, 4, 12])
        && parts.iter().all(|p| {
            p.bytes()
                .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
        })
}

/// „-6.54 dB“ → -6.54; Unsinn fällt weg
fn gain(text: &str) -> Option<f64> {
    let value: f64 = text
        .trim()
        .trim_end_matches("dB")
        .trim_end_matches("db")
        .trim()
        .parse()
        .ok()?;
    (value.is_finite() && (-60.0..=60.0).contains(&value)).then_some(value)
}

/// Fragt `ffprobe`. `None`: Programm fehlt, Datei unlesbar oder keine Mediendatei.
pub async fn run(file: &Path) -> Option<MediaInfo> {
    parse(&output(file).await?)
}

/// Wie [`run`], für Musik.
pub async fn tags(file: &Path) -> Option<AudioTags> {
    parse_tags(&output(file).await?)
}

/// Liedtext aus den Tags eines Stücks (ID3 „USLT“, Vorbis „LYRICS“ …)
pub async fn lyrics(file: &Path) -> Option<String> {
    lyrics_in(&output(file).await?)
}

fn lyrics_in(json: &str) -> Option<String> {
    let v: serde_json::Value = serde_json::from_str(json).ok()?;
    let tag = |tags: &serde_json::Value| {
        tags.as_object()?
            .iter()
            .find(|(k, _)| {
                let k = k.to_lowercase();
                k.starts_with("lyrics") || k == "unsyncedlyrics"
            })
            .and_then(|(_, v)| v.as_str())
            .map(str::trim)
            .filter(|t| !t.is_empty())
            .map(str::to_owned)
    };
    v.get("format")
        .and_then(|f| f.get("tags"))
        .and_then(tag)
        .or_else(|| {
            v.get("streams")?
                .as_array()?
                .iter()
                .find_map(|s| s.get("tags").and_then(tag))
        })
}

async fn output(file: &Path) -> Option<String> {
    let mut command = tokio::process::Command::new("ffprobe");
    command
        .args(["-v", "quiet", "-print_format", "json"])
        .args(["-show_format", "-show_streams", "-show_chapters"])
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
    String::from_utf8(output.stdout).ok()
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
    fn musicbrainz_numbers_from_tags() {
        let id = "8ce3a3a0-b7a2-4a2e-9a3e-0f6f1d2b5c11";
        assert_eq!(mbid(id).as_deref(), Some(id));
        assert_eq!(
            mbid(&format!(
                " {} / 1b2c3d4e-0000-4000-8000-000000000000",
                id.to_uppercase()
            ))
            .as_deref(),
            Some(id)
        );
        assert_eq!(mbid("kein-nummer"), None);
        assert_eq!(mbid("8ce3a3a0-b7a2-4a2e-9a3e-0f6f1d2b5c1"), None);
        let json = format!(
            r#"{{"format": {{"tags": {{"MusicBrainz Album Id": "{id}"}}}},
                "streams": [{{"codec_type": "audio", "codec_name": "mp3",
                  "tags": {{"MUSICBRAINZ_ALBUMARTISTID": "{id}"}}}}]}}"#
        );
        let tags = parse_tags(&json).unwrap();
        assert_eq!(tags.mb_album.as_deref(), Some(id));
        assert_eq!(tags.mb_album_artist.as_deref(), Some(id));
    }

    #[test]
    fn lyrics_from_format_or_stream_tags() {
        let format =
            r#"{"format": {"tags": {"title": "A", "LYRICS-eng": " Erste Zeile\nZweite "}}}"#;
        assert_eq!(lyrics_in(format).as_deref(), Some("Erste Zeile\nZweite"));
        let stream =
            r#"{"format": {"tags": {}}, "streams": [{"tags": {"UNSYNCEDLYRICS": "Text"}}]}"#;
        assert_eq!(lyrics_in(stream).as_deref(), Some("Text"));
        assert_eq!(lyrics_in(r#"{"format": {"tags": {"lyrics": "  "}}}"#), None);
    }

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
                forced: true,
                ..Subtitle::default()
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

    #[test]
    fn chapters_and_music_tags() {
        let info = parse(
            r#"{"streams":[],"chapters":[
                {"start_time":"0.000000","tags":{"title":"Anfang"}},
                {"start_time":"612.500000","tags":{}},
                {"tags":{"title":"ohne Zeit"}}
            ]}"#,
        )
        .unwrap();
        assert_eq!(info.chapters.len(), 2);
        assert_eq!(info.chapters[0].title.as_deref(), Some("Anfang"));
        assert_eq!(
            (info.chapters[1].start_s, &info.chapters[1].title),
            (612.5, &None)
        );

        // FLAC schreibt die Namen groß, die Nummer als „3/12“
        let tags = parse_tags(
            r#"{"format":{"duration":"239.4","tags":{"ARTIST":"Vektor 84","ALBUM":"Blaue Stunde",
                "TITLE":"Spiegelsee","track":"3/12","DATE":"2024-03-01","album_artist":"Vektor 84",
                "REPLAYGAIN_TRACK_GAIN":"-6.54 dB","REPLAYGAIN_ALBUM_GAIN":"kaputt"}},
               "streams":[{"codec_type":"audio","codec_name":"flac"}]}"#,
        )
        .unwrap();
        assert_eq!(tags.title.as_deref(), Some("Spiegelsee"));
        assert_eq!((tags.track_no, tags.year), (Some(3), Some(2024)));
        assert_eq!(tags.codec.as_deref(), Some("flac"));
        assert_eq!((tags.track_gain, tags.album_gain), (Some(-6.54), None));
        // Ogg: Angaben an der Tonspur
        let tags = parse_tags(
            r#"{"format":{"duration":"10"},
               "streams":[{"codec_type":"audio","codec_name":"opus","tags":{"Artist":"Ida Sand"}}]}"#,
        )
        .unwrap();
        assert_eq!(tags.artist.as_deref(), Some("Ida Sand"));
        // Ein Video ohne Tonspur ist kein Musikstück
        assert_eq!(parse_tags(r#"{"streams":[{"codec_type":"video"}]}"#), None);
    }
}
