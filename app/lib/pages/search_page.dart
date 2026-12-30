import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'album_page.dart';
import 'title_page.dart';

/// Öffnet die Suche über alles: oben rechts wie im Entwurf, auf dem Handy über die
/// ganze Breite.
Future<void> openSearch(BuildContext context, List<TitleSummary> library) =>
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: context.l.navSearch,
      barrierColor: Colors.black.withValues(alpha: .35),
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (_, _, _) => SearchPanel(library: library),
    );

class SearchPanel extends StatefulWidget {
  const SearchPanel({super.key, required this.library});

  /// Alle Titel, für „Ähnlich wie …“ auf der geöffneten Seite
  final List<TitleSummary> library;

  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

enum _Scope { all, titles, people, music }

class _SearchPanelState extends State<SearchPanel> {
  final _query = TextEditingController();
  Timer? _debounce;
  Json? _results;
  Object? _error;
  _Scope _scope = _Scope.all;

  /// Zählt die Anfragen: Eine späte Antwort auf einen alten Text gilt nicht mehr
  int _asked = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _search);
  }

  Future<void> _search() async {
    final text = _query.text.trim();
    final asked = ++_asked;
    if (text.isEmpty) {
      setState(() => _results = null);
      return;
    }
    try {
      final found = await context.app.session.api.get<Json>('/search', {
        'q': text,
      });
      if (mounted && asked == _asked) {
        setState(() {
          _results = found;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted && asked == _asked) setState(() => _error = e);
    }
  }

  void _openTitle(int id) {
    final navigator = Navigator.of(context)..pop();
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => TitlePage(id, library: widget.library),
      ),
    );
  }

  void _openAlbum(int id) {
    final navigator = Navigator.of(context)..pop();
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => AlbumPage(albumId: id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final phone = Layout.of(context) == Layout.phone;
    List<Json> list(String key) =>
        ((_results?[key] as List?) ?? const []).cast<Json>();
    final showTitles = _scope == _Scope.all || _scope == _Scope.titles;
    final showPeople = _scope == _Scope.all || _scope == _Scope.people;
    final showMusic = _scope == _Scope.all || _scope == _Scope.music;
    final titles = showTitles ? list('titles') : const <Json>[];
    final episodes = showTitles ? list('episodes') : const <Json>[];
    final people = showPeople ? list('people') : const <Json>[];
    final albums = showMusic ? list('albums') : const <Json>[];
    final tracks = showMusic ? list('tracks') : const <Json>[];
    final empty =
        titles.isEmpty &&
        episodes.isEmpty &&
        people.isEmpty &&
        albums.isEmpty &&
        tracks.isEmpty;
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: .6,
          color: skin.muted,
        ),
      ),
    );
    return SafeArea(
      child: Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            phone ? 10 : 48,
            22,
            phone ? 10 : 48,
            22,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Das helle Suchfeld des Entwurfs
                  TextField(
                    controller: _query,
                    autofocus: true,
                    onChanged: _changed,
                    onSubmitted: (_) => _search(),
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(color: Color(0xFF110E10)),
                    cursorColor: const Color(0xFF110E10),
                    decoration: InputDecoration(
                      hintText: l.searchHint,
                      hintStyle: const TextStyle(color: Color(0xFF6A6068)),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: Color(0xFF6A6068),
                      ),
                      suffixIcon: IconButton(
                        tooltip: l.close,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close, color: Color(0xFF6A6068)),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_results != null || _error != null)
                    Flexible(
                      child: Container(
                        decoration: BoxDecoration(
                          color: skin.panel,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: skin.line),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final (scope, label) in [
                                      (_Scope.all, l.searchAll),
                                      (_Scope.titles, l.searchTitles),
                                      (_Scope.people, l.searchPeople),
                                      (_Scope.music, l.navMusic),
                                    ])
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 6,
                                        ),
                                        child: ChoiceChip(
                                          label: Text(label),
                                          selected: _scope == scope,
                                          showCheckmark: false,
                                          onSelected: (_) =>
                                              setState(() => _scope = scope),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (_error case final error?)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(errorText(context, error)),
                                )
                              else if (empty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Text(
                                    l.searchNothing,
                                    style: TextStyle(color: skin.muted),
                                  ),
                                ),
                              for (final (i, t) in titles.indexed)
                                _Result(
                                  best: i == 0,
                                  image: t['has_poster'] == true
                                      ? '/titles/${t['id']}/poster'
                                      : null,
                                  imageWidth: i == 0 ? 60 : 44,
                                  imageHeight: i == 0 ? 90 : 66,
                                  overline: i == 0
                                      ? l.searchBest(
                                          t['kind'] == 'show'
                                              ? l.kindShow
                                              : l.kindMovie,
                                        )
                                      : null,
                                  title: t['title'] as String,
                                  subtitle: [
                                    if (i > 0)
                                      t['kind'] == 'show'
                                          ? l.kindShow
                                          : l.kindMovie,
                                    ?t['year']?.toString(),
                                  ].join(' · '),
                                  onTap: () => _openTitle(t['id'] as int),
                                ),
                              if (episodes.isNotEmpty)
                                heading(l.searchEpisodes),
                              for (final e in episodes)
                                _Result(
                                  image: e['has_thumb'] == true
                                      ? '/episodes/${e['id']}/thumb'
                                      : null,
                                  imageWidth: 96,
                                  imageHeight: 54,
                                  title: e['name'] as String,
                                  subtitle:
                                      '${e['show']} · ${(phone ? l.episodeLabel : l.episodeLong)(e['season'] as int, e['episode'] as int)}',
                                  onTap: () => _openTitle(e['title_id'] as int),
                                ),
                              if (people.isNotEmpty) heading(l.searchPeople),
                              for (final p in people)
                                _Result(
                                  image: p['image'] == null
                                      ? null
                                      : '/images/${p['image']}',
                                  round: true,
                                  imageWidth: 44,
                                  imageHeight: 44,
                                  title: p['name'] as String,
                                  subtitle: l.searchPersonTitles(
                                    p['titles'] as int,
                                  ),
                                  onTap: () => _openTitle(p['title_id'] as int),
                                ),
                              if (albums.isNotEmpty || tracks.isNotEmpty)
                                heading(l.navMusic),
                              for (final a in albums)
                                _Result(
                                  image: a['has_cover'] == true
                                      ? '/music/albums/${a['id']}/cover'
                                      : null,
                                  imageWidth: 44,
                                  imageHeight: 44,
                                  title: a['name'] as String,
                                  subtitle: '${l.musicAlbum} · ${a['artist']}',
                                  onTap: () => _openAlbum(a['id'] as int),
                                ),
                              for (final t in tracks)
                                _Result(
                                  image: t['has_cover'] == true
                                      ? '/music/albums/${t['album_id']}/cover'
                                      : null,
                                  imageWidth: 44,
                                  imageHeight: 44,
                                  title: t['title'] as String,
                                  subtitle:
                                      '${l.musicSong} · ${t['artist']} · ${t['album']}',
                                  onTap: () => _openAlbum(t['album_id'] as int),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.imageWidth,
    required this.imageHeight,
    this.image,
    this.overline,
    this.best = false,
    this.round = false,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? image;
  final double imageWidth;
  final double imageHeight;
  final String? overline;

  /// Der beste Treffer steht größer und farbig hinterlegt oben
  final bool best;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: best ? skin.accent.withValues(alpha: .14) : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(
                    round ? imageWidth / 2 : 8,
                  ),
                  child: SizedBox(
                    width: imageWidth,
                    height: imageHeight,
                    child: image == null
                        ? ColoredBox(color: skin.text.withValues(alpha: .08))
                        : ApiImage(image!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (overline case final overline?)
                        Text(
                          overline,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: skin.accent,
                          ),
                        ),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: best ? 20 : 14,
                          fontWeight: best ? FontWeight.w800 : FontWeight.w700,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: skin.muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
