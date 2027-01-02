import 'package:couchowl/core/music.dart';
import 'package:flutter_test/flutter_test.dart';

Album _album(int id, String artist) => Album.fromJson({
  'id': id,
  'name': 'Album $id',
  'artist': artist,
  'year': null,
  'has_cover': false,
  'tracks': 1,
  'added_at': 0,
});

void main() {
  test('Schreibweisen eines Künstlers sind ein Künstler', () {
    for (final name in ['a-ha', 'A-ha', 'A-Ha', 'A-HA', 'A - HA']) {
      expect(artistKey(name), 'aha', reason: name);
    }
    expect(artistKey(' ? '), '?');
    expect(artistKey('50 Cent'), isNot(artistKey('50 Cent & G Unit')));
  });

  test('Die Liste zeigt die häufigste Schreibweise mit allen Alben', () {
    final artists = artistsOf([
      _album(1, 'a-ha'),
      _album(2, 'A-Ha'),
      _album(3, 'a-ha'),
      _album(4, 'A - HA'),
      _album(5, 'Abba'),
    ]);
    expect(artists, [('a-ha', 4), ('Abba', 1)]);
  });
}
