import 'media.dart';

/// Was dieses Gerät abspielt. Die Apps spielen alles; im Browser entscheidet der Browser.
class DeviceCaps {
  const DeviceCaps({required this.everything, required this.canPlay});

  final bool everything;

  /// Antwort des Browsers auf ein Format wie `video/mp4; codecs="hvc1"`
  final bool Function(String mime) canPlay;

  static const _video = {
    'h264': 'video/mp4; codecs="avc1.640028"',
    'hevc': 'video/mp4; codecs="hvc1.1.6.L120.90"',
    'av1': 'video/mp4; codecs="av01.0.08M.08"',
    'vp9': 'video/webm; codecs="vp09.00.40.08"',
    'vp8': 'video/webm; codecs="vp8"',
  };
  static const _audio = {
    'aac': 'audio/mp4; codecs="mp4a.40.2"',
    'mp3': 'audio/mpeg',
    'opus': 'audio/webm; codecs="opus"',
    'vorbis': 'audio/webm; codecs="vorbis"',
    'flac': 'audio/flac',
    'ac3': 'audio/mp4; codecs="ac-3"',
    'eac3': 'audio/mp4; codecs="ec-3"',
  };
  static const _container = {
    'mov': 'video/mp4',
    'mp4': 'video/mp4',
    'matroska': 'video/x-matroska',
    'webm': 'video/webm',
  };

  bool _knows(Map<String, String> table, String? name) =>
      everything || (table[name] != null && canPlay(table[name]!));

  bool video(String? codec) => _knows(_video, codec);
  bool audio(String? codec) => _knows(_audio, codec);
  bool container(String? name) => _knows(_container, name);
}

/// Wie eine Datei zum Gerät kommt: unverändert oder vom Server umgewandelt.
class StreamPlan {
  const StreamPlan.direct()
    : video = null,
      height = null,
      audio = null,
      audioCopy = true,
      burn = null,
      mkv = false,
      silent = false;

  const StreamPlan.converted({
    required String this.video,
    this.height,
    this.audio,
    this.audioCopy = false,
    this.burn,
    this.mkv = false,
  }) : silent = false;

  /// Unverändert, obwohl das Gerät die Tonspur nicht kennt (der Server kann nicht umwandeln)
  const StreamPlan.directSilent()
    : video = null,
      height = null,
      audio = null,
      audioCopy = true,
      burn = null,
      mkv = false,
      silent = true;

  /// `null`: unverändert; sonst „copy“ (Bild bleibt) oder „h264“ (Bild neu)
  final String? video;
  final int? height;
  final int? audio;
  final bool audioCopy;
  final int? burn;

  /// Für die Apps: Matroska mit allen Spuren statt MP4 mit einer Tonspur
  final bool mkv;
  final bool silent;

  bool get direct => video == null;
  bool get newPicture => video == 'h264';

  /// Die Bestellung an `/files/<id>/transcode`
  String query(double startS) => [
    'start=${startS.toStringAsFixed(3)}',
    'video=$video',
    if (height != null) 'height=$height',
    if (audio != null) 'audio=$audio',
    'acodec=${audioCopy ? 'copy' : 'aac'}',
    if (burn != null) 'burn=$burn',
    'container=${mkv ? 'mkv' : 'mp4'}',
  ].join('&');
}

/// Endet ein umgewandelter Datenstrom deutlich vor dem Ende des Films, hat der Server die
/// Umwandlung abgebrochen; ein direkt abgespielter Film endet nur, wenn er zu Ende ist.
bool endedEarly(StreamPlan plan, Duration position, Duration duration) =>
    !plan.direct &&
    duration > Duration.zero &&
    duration - position > const Duration(seconds: 30);

/// Diese Tonformate reicht der Server in MP4 unverändert durch
const _mp4Audio = {'aac', 'mp3', 'ac3', 'eac3', 'opus'};

/// Wählt den Weg für eine Datei. [maxHeight] ist die gewünschte Qualität (`null`:
/// Original), [audio] die gewählte Tonspur, [burn] ein gewählter Bild-Untertitel.
StreamPlan planFor(
  MediaInfo? media, {
  required DeviceCaps caps,
  required bool serverConverts,
  int? maxHeight,
  int? audio,
  int? burn,
}) {
  if (media == null || media.videoCodec == null)
    return const StreamPlan.direct();
  final tooTall = maxHeight != null && media.videoHeight > maxHeight;
  if (caps.everything) {
    // Die Apps brauchen den Server nur für eine kleinere Fassung. Er schickt nur die
    // gewählte Tonspur mit; jede weitere kostete die NAS beim Lesen und Senden Zeit.
    return tooTall && serverConverts
        ? StreamPlan.converted(
            video: 'h264',
            height: maxHeight,
            audio: audio ?? media.mainAudioIndex,
            audioCopy: true,
            mkv: true,
          )
        : const StreamPlan.direct();
  }
  final track = audio ?? media.mainAudioIndex;
  final codec = track == null ? null : media.audioCodec(track);
  final audioFine = track == null || caps.audio(codec);
  final pictureFine = caps.video(media.videoCodecId);
  final simple =
      pictureFine &&
      audioFine &&
      !tooTall &&
      burn == null &&
      caps.container(media.container) &&
      // Der Browser spielt die Hauptspur; eine andere muss der Server heraussuchen
      (track == null || track == media.mainAudioIndex);
  if (simple) return const StreamPlan.direct();
  if (!serverConverts) {
    return audioFine
        ? const StreamPlan.direct()
        : const StreamPlan.directSilent();
  }
  final newPicture = !pictureFine || tooTall || burn != null;
  return StreamPlan.converted(
    video: newPicture ? 'h264' : 'copy',
    // Ohne Vorgabe bleibt die Höhe der Datei
    height: newPicture ? maxHeight : null,
    audio: track,
    audioCopy: audioFine && _mp4Audio.contains(codec),
    burn: burn,
  );
}
