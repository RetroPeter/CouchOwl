import 'package:flutter/foundation.dart';

import 'media.dart';

enum LibrarySort { added, title, year }

/// Filter und Sortierung einer Bibliotheksansicht. Die Ansicht hört auf Änderungen.
class LibraryQuery extends ChangeNotifier {
  LibraryQuery({LibrarySort sort = LibrarySort.added}) : _sort = sort;

  bool _only4k = false;
  bool _noMetadata = false;
  bool _unseen = false;
  String? _genre;
  int? _decade;
  LibrarySort _sort;

  bool get only4k => _only4k;
  bool get noMetadata => _noMetadata;
  bool get unseen => _unseen;
  String? get genre => _genre;

  /// Erstes Jahr des Jahrzehnts, z. B. 1990
  int? get decade => _decade;
  LibrarySort get sort => _sort;

  /// Kein Filter gesetzt: „Alle“
  bool get isAll =>
      !_only4k && !_noMetadata && !_unseen && _genre == null && _decade == null;

  set only4k(bool v) => _change(() => _only4k = v);
  set noMetadata(bool v) => _change(() => _noMetadata = v);
  set unseen(bool v) => _change(() => _unseen = v);
  set genre(String? v) => _change(() => _genre = v);
  set decade(int? v) => _change(() => _decade = v);
  set sort(LibrarySort v) => _change(() => _sort = v);

  void clearFilters() => _change(() {
    _only4k = _noMetadata = _unseen = false;
    _genre = null;
    _decade = null;
  });

  void _change(void Function() change) {
    change();
    notifyListeners();
  }

  /// Die Titel, die zur Auswahl passen, in der gewählten Reihenfolge.
  List<TitleSummary> apply(Iterable<TitleSummary> titles) {
    final result = [
      for (final t in titles)
        if ((!_only4k || t.quality == '4K') &&
            (!_noMetadata || !t.hasPlot) &&
            (!_unseen || !t.seen) &&
            (_genre == null || t.genres.contains(_genre)) &&
            (_decade == null || decadeOf(t) == _decade))
          t,
    ];
    String key(TitleSummary t) => (t.sortTitle ?? t.title).toLowerCase();
    int byTitle(TitleSummary a, TitleSummary b) => key(a).compareTo(key(b));
    result.sort(switch (_sort) {
      LibrarySort.title => byTitle,
      // Gleichstand: nach Titel, damit die Reihenfolge fest bleibt
      LibrarySort.added => (a, b) {
        final order = b.addedAt.compareTo(a.addedAt);
        return order != 0 ? order : byTitle(a, b);
      },
      LibrarySort.year => (a, b) {
        final order = (b.year ?? 0).compareTo(a.year ?? 0);
        return order != 0 ? order : byTitle(a, b);
      },
    });
    return result;
  }

  static int? decadeOf(TitleSummary t) =>
      t.year == null ? null : t.year! ~/ 10 * 10;

  /// Buchstabe für die Leiste am Rand: A–Z, alles andere unter „#“.
  static String letterOf(TitleSummary t) => letterFor(t.title);

  /// Dasselbe für einen beliebigen Namen, etwa den Künstler eines Albums
  static String letterFor(String name) {
    final first = name.trim().isEmpty ? '#' : name.trim()[0].toUpperCase();
    const umlauts = {'Ä': 'A', 'Ö': 'O', 'Ü': 'U'};
    final letter = umlauts[first] ?? first;
    return letter.compareTo('A') >= 0 &&
            letter.compareTo('Z') <= 0 &&
            letter.length == 1
        ? letter
        : '#';
  }
}
