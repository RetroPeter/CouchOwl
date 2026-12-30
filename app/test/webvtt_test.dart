import 'package:couchowl/pages/player_text_subtitles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WebVTT aus ffmpeg: Zeiten, Formatierung, Überlappung', () {
    final cues = parseWebVtt('''WEBVTT

00:01.000 --> 00:03.500
<i>Hallo</i>
Welt

1
01:00:02.250 --> 01:00:04.000
Später

01:00:03.000 --> 01:00:05.000
Gleichzeitig

00:09.000 --> 00:10.000
''');
    expect(cues, hasLength(3));
    expect(cues.first.start, const Duration(seconds: 1));
    expect(cues.first.text, 'Hallo\nWelt');
    expect(cueText(cues, const Duration(seconds: 2)), 'Hallo\nWelt');
    expect(cueText(cues, const Duration(milliseconds: 3500)), '');
    expect(
      cueText(cues, const Duration(hours: 1, milliseconds: 3500)),
      'Später\nGleichzeitig',
    );
  });
}
