import 'package:couchowl/pages/lyrics_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Liedtext: Zeitmarken werden zur Stelle, Kopfzeilen fallen weg', () {
    final lines = parseLyrics(
      '[ar:Vektor 84]\n[00:01.5]Erste Zeile\r\n[01:02.345]Zweite\nOhne Marke',
    );
    expect(lines, [
      (at: const Duration(seconds: 1, milliseconds: 500), text: 'Erste Zeile'),
      (
        at: const Duration(minutes: 1, seconds: 2, milliseconds: 345),
        text: 'Zweite',
      ),
      (at: null, text: 'Ohne Marke'),
    ]);
  });
}
