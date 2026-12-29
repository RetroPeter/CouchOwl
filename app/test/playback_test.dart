import 'package:flutter_test/flutter_test.dart';
import 'package:couchowl/core/media.dart';
import 'package:couchowl/core/playback.dart';

Map<String, Object?> file(int id, {double at = 0, bool seen = false}) => {
  'id': id,
  'name': '$id.mkv',
  'size': 1,
  'media': null,
  'position_s': at,
  'seen': seen,
};

/// Serie mit Specials (Datei 90) und zwei Staffeln; die Dateien tragen die Nummern
/// 11, 12, 13 (Staffel 1) und 21, 22 (Staffel 2). Folge 13 hat keine Datei.
TitleDetail show(Map<int, Map<String, Object?>> files) {
  Map<String, Object?> episode(int id, int number) => {
    'id': id,
    'episode': number,
    'name': 'Folge $id',
    'plot': null,
    'aired': null,
    'has_thumb': false,
    'files': [?files[id]],
  };
  return TitleDetail.fromJson({
    'id': 1,
    'library_id': 1,
    'kind': 'show',
    'title': 'Nordlicht',
    'has_poster': false,
    'has_backdrop': false,
    'files': <Object>[],
    'seasons': [
      {
        'season': 0,
        'episodes': [episode(90, 1)],
      },
      {
        'season': 1,
        'episodes': [episode(11, 1), episode(12, 2), episode(13, 3)],
      },
      {
        'season': 2,
        'episodes': [episode(21, 1), episode(22, 2)],
      },
    ],
  });
}

void main() {
  Map<int, Map<String, Object?>> files({
    Set<int> seen = const {},
    Map<int, double> at = const {},
  }) => {
    for (final id in [90, 11, 12, 21, 22])
      id: file(id, seen: seen.contains(id), at: at[id] ?? 0),
  };
  int? next(TitleDetail title) {
    final request = requestFor(title)!;
    return request.items[request.index].file.id;
  }

  test(
    'Reihenfolge: Staffeln zuerst, Specials am Ende, nur Folgen mit Datei',
    () {
      final items = episodesOf(show(files()));
      expect([for (final i in items) i.file.id], [11, 12, 21, 22, 90]);
      expect([for (final i in items) i.season], [1, 1, 2, 2, 0]);
    },
  );

  test('Womit es weitergeht', () {
    expect(next(show(files())), 11, reason: 'nichts gesehen: von vorn');
    expect(next(show(files(seen: {11}))), 12);
    expect(next(show(files(seen: {11, 12}))), 21, reason: 'über die Staffel');
    expect(
      next(show(files(seen: {11}, at: {21: 300}))),
      21,
      reason: 'eine angefangene Folge geht vor',
    );
    expect(
      next(show(files(seen: {21}))),
      22,
      reason: 'nach der zuletzt gesehenen, nicht die erste Lücke',
    );
    expect(
      next(show(files(seen: {11, 12, 21, 22}))),
      90,
      reason: 'danach die Specials',
    );
    expect(next(show(files(seen: {11, 12, 21, 22, 90}))), 11);
    // Eine gesehene Folge mit altem Stand zählt nicht als angefangen
    expect(next(show({...files(), 11: file(11, at: 50, seen: true)})), 12);
  });

  test('Bestimmte Datei, Film, nichts abzuspielen', () {
    final request = requestFor(show(files()), fileId: 21)!;
    expect((request.index, request.items.length), (2, 5));
    expect(requestFor(show(files()), fileId: 999), isNull);
    expect(requestFor(show({})), isNull);

    final film = TitleDetail.fromJson({
      'id': 2,
      'library_id': 1,
      'kind': 'movie',
      'title': 'Rostrot',
      'has_poster': false,
      'has_backdrop': false,
      'files': [file(1), file(2, at: 600)],
      'seasons': <Object>[],
    });
    // Zwei Fassungen: Es spielt nur die angefangene, nicht beide nacheinander
    final one = requestFor(film)!;
    expect((one.items.single.file.id, one.index), (2, 0));
    expect(requestFor(film, fileId: 1)!.items.single.file.id, 1);
  });
}
