import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import 'match_page.dart' show sourceName;
import 'match_parts.dart';

/// Öffnet den Abgleich eines Albums. `true`: Es wurde etwas übernommen.
Future<bool> openAlbumMatch(BuildContext context, int albumId) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlbumMatchDialog(albumId),
    ) ??
    false;

/// „Album abgleichen“ nach dem Entwurf: links die Treffer von MusicBrainz und TheAudioDB
/// mit Punkten, rechts Feld für Feld, was übernommen wird.
class AlbumMatchDialog extends StatefulWidget {
  const AlbumMatchDialog(this.albumId, {super.key});

  final int albumId;

  @override
  State<AlbumMatchDialog> createState() => _AlbumMatchDialogState();
}

class _AlbumMatchDialogState extends State<AlbumMatchDialog> {
  late final Api _api = context.app.session.api;
  final _query = TextEditingController();

  Json? _album;
  Json? _sources;
  List<Json> _candidates = const [];
  List<String> _errors = const [];
  bool _anySource = true;
  Json? _selected;
  Json? _preview;
  Set<String> _take = {};
  bool _busy = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _guard(() async {
      _sources = await _api.get<Json>('/settings/metadata');
      _album = await _api.get<Json>('/music/albums/${widget.albumId}');
      _query.text = _album!['name'] as String;
      await _search();
    });
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _search() async {
    final q = Uri.encodeQueryComponent(_query.text.trim());
    final found = await _api.get<Json>(
      '/music/albums/${widget.albumId}/match?q=$q',
    );
    if (!mounted) return;
    _candidates = (found['candidates'] as List).cast<Json>();
    _anySource = found['any_source'] as bool? ?? true;
    _errors = [
      for (final e in (found['errors'] as List).cast<Json>())
        '${sourceName(e['source'] as String)}: '
            '${errorText(context, ApiException(e['code'] as String))}',
    ];
    _selected = null;
    _preview = null;
    // Der beste Treffer ist gleich ausgewählt, wenn er sicher ist
    if (_candidates.firstOrNull case final best?
        when (best['score'] as int? ?? 0) >= 80) {
      await _select(best);
    }
  }

  Future<void> _select(Json hit) async {
    setState(() {
      _selected = hit;
      _preview = null;
    });
    final preview = await _api.get<Json>(
      '/music/albums/${widget.albumId}/match/${hit['source']}/${hit['id']}',
    );
    if (!mounted || _selected != hit) return;
    _preview = preview;
    _take = {
      for (final row in _rows())
        if (row.next != null && row.next != row.now) row.field,
    };
  }

  List<MatchRow> _rows() {
    final l = context.l;
    final a = _album!;
    final p = _preview!;
    String text(Object? v) => v?.toString() ?? '';
    String? next(Object? v) =>
        v == null || v.toString().isEmpty ? null : v.toString();
    final tracks = (a['tracks_list'] as List).length;
    final remoteTracks = (p['tracks'] as List).length;
    final genres = (p['genres'] as List).join(', ');
    return [
      (
        field: 'cover',
        label: l.albumFieldCover,
        now: a['has_cover'] == true ? l.matchHasCover : '',
        next: p['cover'] == null ? null : l.matchNewCover,
      ),
      (
        field: 'name',
        label: l.albumFieldName,
        now: text(a['name']),
        next: next(p['title']),
      ),
      (
        field: 'artist',
        label: l.albumFieldArtist,
        now: text(a['artist']),
        next: next(p['artist']),
      ),
      (
        field: 'year',
        label: l.albumFieldYear,
        now: text(a['year']),
        next: next(p['year']),
      ),
      (
        field: 'genre',
        label: l.albumFieldGenre,
        now: text(a['genre']),
        next: next(genres),
      ),
      (
        field: 'label',
        label: l.albumFieldLabel,
        now: text(a['label']),
        next: next(p['label']),
      ),
      (
        field: 'tracks',
        label: l.albumFieldTracks,
        now: l.musicTrackCount(tracks),
        next: remoteTracks == 0 ? null : l.albumTracksNamed(remoteTracks),
      ),
      (
        field: 'artist_info',
        label: l.albumFieldArtistInfo,
        now: '',
        next: l.albumArtistInfoNext,
      ),
    ];
  }

  Future<void> _apply() => _guard(() async {
    await _api.post<void>('/music/albums/${widget.albumId}/match', {
      'source': _selected!['source'],
      'id': _selected!['id'],
      'fields': _take.toList(),
    });
    if (mounted) Navigator.of(context).pop(true);
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final album = _album;
    final sources = _sources;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.albumMatch,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: skin.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      album?['name'] as String? ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (wide && sources != null) ...[
                for (final (name, on) in [
                  ('MusicBrainz', sources['musicbrainz'] != false),
                  ('TheAudioDB', sources['audiodb'] != false),
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 6, top: 6),
                    child: SourceChip(name, on: on),
                  ),
                const SizedBox(width: 12),
              ],
              IconButton(
                tooltip: l.close,
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          if (album?['folder'] case final String folder)
            Padding(
              padding: const EdgeInsets.only(top: 10, right: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.folder_outlined, size: 16, color: skin.muted),
                  const SizedBox(width: 6),
                  Flexible(
                    child: SelectableText(
                      [
                        folder,
                        l.musicTrackCount(
                          (album!['tracks_list'] as List).length,
                        ),
                      ].join(' · '),
                      maxLines: 1,
                      style: TextStyle(fontSize: 13, color: skin.muted),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    final hits = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _query,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _guard(_search),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search, size: 20),
            isDense: true,
            filled: true,
            fillColor: skin.text.withValues(alpha: .07),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final error in _errors)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              error,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        if (!_anySource)
          Text(l.albumMatchNoSources, style: TextStyle(color: skin.muted))
        else if (_candidates.isEmpty && !_busy)
          Text(l.matchNoHits, style: TextStyle(color: skin.muted)),
        for (final c in _candidates)
          _Hit(
            c,
            selected: identical(c, _selected),
            onTap: () => _guard(() => _select(c)),
          ),
        const SizedBox(height: 8),
        Text(
          l.albumMatchPoints,
          style: TextStyle(fontSize: 12, color: skin.muted, height: 1.5),
        ),
      ],
    );

    final preview = _preview;
    final Widget compare;
    if (_selected == null) {
      compare = Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          _busy ? '' : l.matchPickHit,
          style: TextStyle(color: skin.muted),
        ),
      );
    } else if (preview == null || album == null) {
      compare = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    } else {
      compare = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: skin.text.withValues(alpha: .03),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                for (final row in _rows())
                  CompareRow(
                    row,
                    source: sourceName(_selected!['source'] as String),
                    locked: false,
                    taken: _take.contains(row.field),
                    newImage: row.field == 'cover'
                        ? preview['cover'] as String?
                        : null,
                    onChanged: (on) => setState(
                      () => on ? _take.add(row.field) : _take.remove(row.field),
                    ),
                    stacked: !wide,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            l.albumMatchNote,
            style: TextStyle(fontSize: 12, color: skin.muted, height: 1.5),
          ),
        ],
      );
    }

    final footer = Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 18),
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 8,
        children: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: Text(l.matchSkip),
          ),
          FilledButton(
            onPressed: _busy || preview == null || _take.isEmpty
                ? null
                : _apply,
            child: Text(l.matchApply(_take.length)),
          ),
        ],
      ),
    );

    return Dialog(
      insetPadding: EdgeInsets.all(wide ? 40 : 10),
      backgroundColor: skin.panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1300, maxHeight: 820),
        child: Column(
          children: [
            header,
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Text(
                  errorText(context, error),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 450,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(18),
                            child: hits,
                          ),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(6, 18, 24, 18),
                            child: compare,
                          ),
                        ),
                      ],
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [hits, const SizedBox(height: 18), compare],
                      ),
                    ),
            ),
            footer,
          ],
        ),
      ),
    );
  }
}

/// Ein Treffer: Cover, Album, Künstler, Angaben der Quelle und Punkte
class _Hit extends StatelessWidget {
  const _Hit(this.hit, {required this.selected, required this.onTap});

  final Json hit;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final score = hit['score'] as int? ?? 0;
    final image = hit['image'] as String?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected
              ? skin.accent.withValues(alpha: .12)
              : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected ? skin.accent : skin.text.withValues(alpha: .08),
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox.square(
                      dimension: 64,
                      child: image == null
                          ? ColoredBox(
                              color: skin.text.withValues(alpha: .08),
                              child: Icon(Icons.album, color: skin.muted),
                            )
                          : RemoteImage(image),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hit['title'] as String,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          hit['artist'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: skin.body),
                        ),
                        Text(
                          [
                            sourceName(hit['source'] as String),
                            if (hit['year'] case final int year) '$year',
                            ?hit['info'] as String?,
                            if (hit['tracks'] case final int n)
                              l.musicTrackCount(n),
                          ].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: skin.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$score',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: score >= 80
                          ? const Color(0xFF3FB950)
                          : skin.accent,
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
