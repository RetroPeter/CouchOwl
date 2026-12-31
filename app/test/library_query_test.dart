import 'package:flutter_test/flutter_test.dart';
import 'package:couchowl/core/library_query.dart';
import 'package:couchowl/core/media.dart';

TitleSummary title(
  String name, {
  int? year,
  List<String> genres = const [],
  int added = 0,
  int? width,
  bool plot = true,
}) => TitleSummary.fromJson({
  'id': name.hashCode,
  'library_id': 1,
  'kind': 'movie',
  'title': name,
  'year': year,
  'age': null,
  'genres': genres,
  'added_at': added,
  'has_poster': false,
  'has_backdrop': false,
  'has_plot': plot,
  'video_width': width,
  'video_height': width == null ? null : width * 9 ~/ 16,
});

void main() {
  final library = [
    title('Rostrot', year: 2022, genres: ['Western'], added: 30, width: 3840),
    title(
      'glasberg',
      year: 2023,
      genres: ['Thriller', 'Drama'],
      added: 10,
      width: 1920,
    ),
    title('Ödland', year: 1994, genres: ['Drama'], added: 20, width: 720),
    title(
      '12 Uhr mittags',
      year: 1952,
      genres: ['Western'],
      added: 20,
      plot: false,
    ),
  ];
  List<String> names(LibraryQuery q) => [
    for (final t in q.apply(library)) t.title,
  ];

  test('Sortierung', () {
    final q = LibraryQuery();
    // Vorgabe: zuletzt hinzugefügt, bei Gleichstand nach Titel
    expect(names(q), ['Rostrot', '12 Uhr mittags', 'Ödland', 'glasberg']);
    q.sort = LibrarySort.title;
    // Groß- und Kleinschreibung spielt keine Rolle
    expect(names(q).first, '12 Uhr mittags');
    expect(names(q).indexOf('glasberg') < names(q).indexOf('Rostrot'), isTrue);
    q.sort = LibrarySort.year;
    expect(names(q), ['glasberg', 'Rostrot', 'Ödland', '12 Uhr mittags']);
  });

  test('Sortiertitel geht vor dem Namen', () {
    final pies = [
      TitleSummary.fromJson({
        'id': 1,
        'library_id': 1,
        'kind': 'movie',
        'title': 'American Pie',
        'sort_title': 'American Pie 1',
        'genres': const <String>[],
        'added_at': 0,
        'has_poster': false,
        'has_backdrop': false,
        'has_plot': true,
      }),
      title('American Pie 2'),
      title('American Pie - Jetzt wird geheiratet'),
    ];
    final q = LibraryQuery()..sort = LibrarySort.title;
    expect(
      [for (final t in q.apply(pies)) t.title],
      [
        'American Pie - Jetzt wird geheiratet',
        'American Pie',
        'American Pie 2',
      ],
    );
  });

  test('Filter einzeln und zusammen', () {
    final q = LibraryQuery()..sort = LibrarySort.title;
    expect(q.isAll, isTrue);
    q.only4k = true;
    expect(names(q), ['Rostrot']);
    q.only4k = false;
    q.genre = 'Drama';
    expect(names(q), ['glasberg', 'Ödland']);
    q.decade = 1990;
    expect(names(q), ['Ödland']);
    expect(q.isAll, isFalse);
    q.clearFilters();
    q.noMetadata = true;
    expect(names(q), ['12 Uhr mittags']);
    q.clearFilters();
    expect((names(q).length, q.isAll), (4, true));
  });

  test('Änderungen melden sich, Marken und Buchstaben', () {
    final q = LibraryQuery();
    var changes = 0;
    q.addListener(() => changes++);
    q.genre = 'Western';
    q.sort = LibrarySort.year;
    expect(changes, 2);

    expect([for (final t in library) t.quality], ['4K', 'HD', null, null]);
    expect(
      [for (final t in library) LibraryQuery.letterOf(t)],
      ['R', 'G', 'O', '#'],
    );
  });
}
