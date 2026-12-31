import 'package:couchowl/core/media.dart';
import 'package:couchowl/core/transcode.dart';
import 'package:flutter_test/flutter_test.dart';

MediaInfo media({
  String video = 'hevc',
  int height = 2160,
  String container = 'matroska',
  List<String> audio = const ['dts'],
  List<String> subtitles = const [],
}) => MediaInfo.fromJson({
  'duration_s': 6000,
  'container': container,
  'video': {'codec': video, 'width': height * 16 ~/ 9, 'height': height},
  'audio': [
    for (final (i, codec) in audio.indexed)
      {'codec': codec, 'channels': 6, 'default': i == 0},
  ],
  'subtitles': [
    for (final codec in subtitles) {'codec': codec, 'forced': false},
  ],
});

void main() {
  const app = DeviceCaps(everything: true, canPlay: _never);
  // Ein Browser wie Firefox: kein DTS, kein Dolby, sonst das Übliche
  final browser = DeviceCaps(
    everything: false,
    canPlay: (mime) => !mime.contains('ac-3') && !mime.contains('ec-3'),
  );

  test(
    'Apps spielen alles unverändert, außer eine kleinere Fassung ist gewünscht',
    () {
      expect(planFor(media(), caps: app, serverConverts: true).direct, isTrue);
      final small = planFor(
        media(),
        caps: app,
        serverConverts: true,
        maxHeight: 720,
      );
      expect(small.query(12.5), contains('video=h264&height=720'));
      expect(
        small.query(12.5),
        allOf(startsWith('start=12.500'), endsWith('container=mkv')),
      );
      // Nur eine Tonspur: die Hauptspur, sonst die gewählte
      expect(small.query(0), contains('audio=0&acodec=copy'));
      expect(
        planFor(
          media(),
          caps: app,
          serverConverts: true,
          maxHeight: 720,
          audio: 1,
        ).query(0),
        contains('audio=1&acodec=copy'),
      );
      // Ohne ffmpeg auf dem Server bleibt es beim Original
      expect(
        planFor(
          media(),
          caps: app,
          serverConverts: false,
          maxHeight: 720,
        ).direct,
        isTrue,
      );
    },
  );

  test('Browser: DTS wird Ton, das Bild bleibt', () {
    final plan = planFor(media(), caps: browser, serverConverts: true);
    expect(
      plan.query(0),
      'start=0.000&video=copy&audio=0&acodec=aac&container=mp4',
    );
    expect(plan.newPicture, isFalse);
  });

  test('Browser: was er kann, läuft unverändert', () {
    final fine = media(video: 'h264', height: 1080, audio: ['aac', 'dts']);
    expect(planFor(fine, caps: browser, serverConverts: true).direct, isTrue);
    // Die zweite Spur sucht der Server heraus; DTS wird dabei umgewandelt
    final second = planFor(fine, caps: browser, serverConverts: true, audio: 1);
    expect(second.query(0), contains('video=copy&audio=1&acodec=aac'));
    // AVI kennt kein Browser: umpacken, Ton und Bild bleiben
    final avi = media(
      video: 'h264',
      height: 720,
      container: 'avi',
      audio: ['mp3'],
    );
    expect(
      planFor(avi, caps: browser, serverConverts: true).query(0),
      contains('video=copy&audio=0&acodec=copy'),
    );
  });

  test('Abgebrochene Umwandlung gilt nicht als Ende des Films', () {
    const film = Duration(minutes: 112);
    const converted = StreamPlan.converted(video: 'h264', height: 1080);
    expect(endedEarly(converted, const Duration(seconds: 57), film), isTrue);
    expect(endedEarly(converted, film, film), isFalse);
    // Unverändert abgespielt endet der Film nur, wenn er zu Ende ist
    expect(
      endedEarly(const StreamPlan.direct(), const Duration(seconds: 57), film),
      isFalse,
    );
    // Ohne bekannte Länge lässt sich nichts sagen
    expect(endedEarly(converted, Duration.zero, Duration.zero), isFalse);
  });

  test(
    'Browser: unbekanntes Bild und eingebrannte Untertitel kodieren neu',
    () {
      final old = media(video: 'mpeg2video', height: 576, audio: ['mp2']);
      final plan = planFor(old, caps: browser, serverConverts: true);
      expect(plan.newPicture, isTrue);
      // Ohne gewählte Qualität bleibt die Höhe der Datei
      expect(plan.height, isNull);
      final burned = planFor(
        media(
          video: 'h264',
          height: 1080,
          audio: ['aac'],
          subtitles: ['hdmv_pgs_subtitle'],
        ),
        caps: browser,
        serverConverts: true,
        burn: 0,
      );
      expect(
        burned.query(0),
        contains('video=h264&audio=0&acodec=copy&burn=0'),
      );
    },
  );

  test('Ohne Umwandlung auf dem Server: unverändert, notfalls mit Hinweis', () {
    final plan = planFor(media(), caps: browser, serverConverts: false);
    expect((plan.direct, plan.silent), (true, true));
    expect(planFor(null, caps: browser, serverConverts: true).direct, isTrue);
  });

  test('Welche Untertitel Bilder sind', () {
    final info = media(
      subtitles: ['subrip', 'hdmv_pgs_subtitle', 'dvd_subtitle'],
    );
    expect(info.imageSubtitles, [false, true, true]);
    expect(media(height: 404).resolution, 'SD');
  });

  test('Untertitel als eigene Dateien stehen hinter den Spuren', () {
    final info = MediaInfo.fromJson({
      'audio': [],
      'subtitles': [
        {'codec': 'subrip', 'language': 'ger', 'forced': false},
        {
          'codec': 'subrip',
          'language': 'eng',
          'forced': false,
          'sdh': true,
          'external': true,
        },
        {
          'codec': 'dvd_subtitle',
          'language': 'ger',
          'forced': true,
          'external': true,
        },
      ],
    });
    expect(info.subtitles, ['Deutsch', 'Englisch SDH', 'Deutsch forced']);
    expect(info.externalSubtitles, [false, true, true]);
    expect(info.imageSubtitles, [false, false, true]);
  });
}

bool _never(String _) => false;
