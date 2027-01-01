import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import 'match_parts.dart';
import 'pictures_page.dart';

/// Ein Treffer einer Quelle (`/titles/<id>/match`).
class MatchCandidate {
  MatchCandidate.fromJson(Json j)
    : source = j['source'] as String,
      id = j['id'] as String,
      title = j['title'] as String,
      year = j['year'] as int?,
      image = j['image'] as String?;

  final String source;
  final String id;
  final String title;
  final int? year;
  final String? image;
}

String sourceName(String source) => switch (source) {
  'tmdb' => 'TMDB',
  'tvdb' => 'TheTVDB',
  'omdb' => 'OMDb',
  'imdb' => 'IMDb',
  'rt' => 'Rotten Tomatoes',
  'metacritic' => 'Metacritic',
  'fanart' => 'fanart.tv',
  'musicbrainz' => 'MusicBrainz',
  'audiodb' => 'TheAudioDB',
  'lrclib' => 'LRCLIB',
  final other => other,
};

/// „TMDB 7,4 · IMDb 7,2“
String ratingsLine(Map<String, double> ratings) => [
  for (final e in ratings.entries)
    '${sourceName(e.key)} ${e.value.toStringAsFixed(e.value == e.value.roundToDouble() && e.value > 10 ? 0 : 1).replaceAll('.', ',')}',
].join(' · ');

/// Öffnet den Abgleich für die Titel der Reihe nach. `true`: Es wurde etwas übernommen.
Future<bool> openMatch(BuildContext context, List<int> titleIds) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => MatchDialog(titleIds),
    ) ??
    false;

/// „Online abgleichen“ nach dem Entwurf: links die Treffer, rechts der Vergleich Feld für
/// Feld. Übernommen wird nur, was angehakt ist; gesperrte Felder bleiben.
class MatchDialog extends StatefulWidget {
  const MatchDialog(this.titleIds, {super.key});

  final List<int> titleIds;

  @override
  State<MatchDialog> createState() => _MatchDialogState();
}

class _MatchDialogState extends State<MatchDialog> {
  late final Api _api = context.app.session.api;
  final _query = TextEditingController();
  int _index = 0;
  bool _changed = false;

  TitleDetail? _title;
  Json? _sources;
  List<MatchCandidate> _candidates = const [];
  List<String> _sourceErrors = const [];
  Set<String> _failedSources = const {};
  bool _anySource = true;
  MatchCandidate? _selected;
  Json? _preview;
  Set<String> _take = {};
  bool _showAll = false;
  bool _writeFile = true;
  bool _busy = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadTitle();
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

  Future<void> _loadTitle() => _guard(() async {
    final id = widget.titleIds[_index];
    _selected = null;
    _preview = null;
    _candidates = const [];
    _sources ??= await _api.get<Json>('/settings/metadata');
    final title = TitleDetail.fromJson(await _api.get<Json>('/titles/$id'));
    if (!mounted) return;
    _title = title;
    _query.text = [title.title, ?title.year?.toString()].join(' ');
    await _search(initial: true);
  });

  Future<void> _search({bool initial = false}) async {
    final found = await _api.get<Json>(
      '/titles/${widget.titleIds[_index]}/match',
      // Beim Öffnen sucht der Server mit Titel und Jahr, wie er sie kennt
      initial ? null : {'q': _query.text.trim()},
    );
    if (!mounted) return;
    _candidates = [
      for (final c in found['candidates'] as List)
        MatchCandidate.fromJson(c as Json),
    ];
    _failedSources = {
      for (final e in found['errors'] as List)
        // Rot nur, wenn die Quelle den Schlüssel ablehnt
        if ((e as Json)['code'] == 'invalid_key') e['source'] as String,
    };
    _sourceErrors = [
      for (final e in found['errors'] as List)
        '${sourceName((e as Json)['source'] as String)}: ${errorText(context, ApiException(e['code'] as String))}',
    ];
    _anySource = found['any_source'] as bool? ?? true;
    if (_candidates.isNotEmpty) await _select(_candidates.first);
  }

  /// Öffnet die Bildauswahl aus dem Abgleich heraus. Ein gewähltes Bild ist danach
  /// gesperrt; der Haken zum Übernehmen aus dem Treffer fällt weg.
  Future<void> _pickImage({required bool backdrop}) async {
    final title = _title;
    if (title == null) return;
    if (!await openPictures(context, title, backdrop: backdrop) || !mounted) {
      return;
    }
    await _guard(() async {
      final fresh = TitleDetail.fromJson(
        await _api.get<Json>('/titles/${title.id}'),
      );
      if (!mounted) return;
      _title = fresh;
      _take.remove(backdrop ? 'backdrop' : 'cover');
      _changed = true;
    });
  }

  Future<void> _select(MatchCandidate candidate) async {
    _selected = candidate;
    _preview = null;
    if (mounted) setState(() {});
    final preview = await _api.get<Json>(
      '/titles/${widget.titleIds[_index]}/match/${candidate.source}/${Uri.encodeComponent(candidate.id)}',
    );
    if (!mounted || _selected != candidate) return;
    _preview = preview;
    // Vorgewählt: alles, was sich ändern würde und nicht gesperrt ist
    _take = {
      for (final row in _rows())
        if (row.next != null &&
            row.next != row.now &&
            !_title!.locked.contains(row.field))
          row.field,
    };
    setState(() {});
  }

  List<MatchRow> _rows() {
    final l = context.l;
    final title = _title!;
    final p = _preview ?? const <String, dynamic>{};
    String? text(String key) => p[key]?.toString();
    String? joined(String key) {
      final list = (p[key] as List? ?? const []).cast<String>();
      return list.isEmpty ? null : list.join(', ');
    }

    final people = [
      for (final x in p['people'] as List? ?? const [])
        if ((x as Json)['kind'] == 'actor') x['name'] as String,
    ];
    final ratings = {
      for (final e in (p['ratings'] as Map? ?? const {}).entries)
        e.key as String: (e.value as num).toDouble(),
    };
    final cast = title.cast.map((c) => c.name).toList();
    String castLine(List<String> names) => names.isEmpty
        ? ''
        : names.length <= 3
        ? names.join(', ')
        : l.matchCastMore(names.take(3).join(', '), names.length - 3);
    final episodes = p['episodes'] as int? ?? 0;
    return [
      (
        field: 'cover',
        label: l.fieldCover,
        now: title.hasPoster ? l.matchHasCover : '',
        next: p['poster'] == null ? null : l.matchNewCover,
      ),
      (
        field: 'backdrop',
        label: l.fieldBackdrop,
        now: title.hasBackdrop ? l.matchHasCover : '',
        next: p['backdrop'] == null ? null : l.matchNewCover,
      ),
      (
        field: 'logo',
        label: l.fieldLogo,
        now: title.hasLogo ? l.matchHasCover : '',
        next: p['logo'] == null ? null : l.matchNewCover,
      ),
      (
        field: 'title',
        label: l.fieldTitle,
        now: title.title,
        next: text('title'),
      ),
      (
        field: 'original_title',
        label: l.fieldOriginalTitle,
        now: title.originalTitle ?? '',
        next: text('original_title'),
      ),
      (
        field: 'year',
        label: l.fieldYear,
        now: title.year?.toString() ?? '',
        next: text('year'),
      ),
      (
        field: 'plot',
        label: l.fieldPlot,
        now: title.plot ?? '',
        next: text('plot'),
      ),
      (
        field: 'tagline',
        label: l.fieldTagline,
        now: title.tagline ?? '',
        next: text('tagline'),
      ),
      (
        field: 'genres',
        label: l.filterGenre,
        now: title.genres.join(', '),
        next: joined('genres'),
      ),
      (
        field: 'cast',
        label: l.tabCast,
        now: castLine(cast),
        next: people.isEmpty ? null : castLine(people),
      ),
      (
        field: 'ratings',
        label: l.fieldRatings,
        now: ratingsLine(title.ratings),
        next: ratings.isEmpty
            ? null
            : ratingsLine({...title.ratings, ...ratings}),
      ),
      (
        field: 'age',
        label: l.fieldAge,
        now: title.age == null ? '' : l.ageRating(title.age!),
        next: p['age'] == null ? null : l.ageRating(p['age'] as int),
      ),
      (
        field: 'runtime_min',
        label: l.fieldRuntime,
        now: title.runtimeMin == null ? '' : l.minutes(title.runtimeMin!),
        next: p['runtime_min'] == null
            ? null
            : l.minutes(p['runtime_min'] as int),
      ),
      (
        field: 'premiered',
        label: l.fieldPremiered,
        now: shownDate(title.premiered, german: germanApp(context)),
        next: switch (text('premiered')) {
          null => null,
          final date => shownDate(date, german: germanApp(context)),
        },
      ),
      (
        field: 'studios',
        label: l.studio,
        now: title.studios.join(', '),
        next: joined('studios'),
      ),
      (
        field: 'trailer',
        label: l.trailer,
        now: title.trailer ?? '',
        next: text('trailer'),
      ),
      if (title.isShow)
        (
          field: 'episodes',
          label: l.fieldEpisodes,
          now: '',
          next: episodes == 0 ? null : l.matchEpisodes(episodes),
        ),
    ];
  }

  Future<void> _apply() => _guard(() async {
    final candidate = _selected!;
    final done = await _api
        .post<Json>('/titles/${widget.titleIds[_index]}/match', {
          'source': candidate.source,
          'id': candidate.id,
          'fields': _take.toList(),
          'write_file': _writeFile,
        });
    _changed = true;
    if (!mounted) return;
    if (done['file_written'] == false) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l.fileNotWritable)));
    }
    await _advance();
  });

  Future<void> _advance() async {
    if (_index + 1 >= widget.titleIds.length) {
      Navigator.of(context).pop(_changed);
      return;
    }
    _index++;
    await _loadTitle();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 900;
    final title = _title;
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
                      widget.titleIds.length > 1
                          ? l.matchProgress(_index + 1, widget.titleIds.length)
                          : l.matchOnline,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: skin.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title?.title ?? '',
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
              if (wide && _sources != null) ...[
                for (final (source, name, on) in [
                  ('tmdb', 'TMDB', _sources!['tmdb_key_set'] == true),
                  ('omdb', 'OMDb', _sources!['omdb_key_set'] == true),
                  (
                    'tvdb',
                    l.matchTvdbShows,
                    _sources!['tvdb_key_set'] == true ||
                        _sources!['tvdb_builtin'] == true,
                  ),
                  ('', l.matchLocalNfo, title?.hasNfo ?? false),
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 6, top: 6),
                    child: SourceChip(
                      name,
                      on: on,
                      // Schlüssel hinterlegt, aber die Quelle lehnt ihn ab
                      failed: on && _failedSources.contains(source),
                    ),
                  ),
                const SizedBox(width: 12),
              ],
              IconButton(
                tooltip: l.close,
                onPressed: () => Navigator.of(context).pop(_changed),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          // Wo der Titel liegt: Falsche Treffer aus NFO oder online fallen so auf
          if (title?.folder case final folder?)
            Padding(
              padding: const EdgeInsets.only(top: 10, right: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.folder_outlined, size: 16, color: skin.muted),
                  const SizedBox(width: 6),
                  Flexible(
                    child: SelectableText(
                      folder,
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
            hintText: l.matchSearchHint,
            isDense: true,
            filled: true,
            fillColor: skin.text.withValues(alpha: .07),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(22),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l.matchSearchIds,
          style: TextStyle(fontSize: 12, color: skin.muted),
        ),
        const SizedBox(height: 10),
        for (final error in _sourceErrors)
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
          Text(l.matchNoKeys, style: TextStyle(color: skin.muted))
        else if (_candidates.isEmpty && !_busy)
          Text(l.matchNoHits, style: TextStyle(color: skin.muted)),
        for (final c in _candidates)
          MatchHit(
            c,
            selected: c == _selected,
            exact:
                title != null &&
                c.title.toLowerCase() == title.title.toLowerCase() &&
                c.year == title.year,
            sameTitleOnly: title != null && c.year != title.year,
            onTap: () => _guard(() => _select(c)),
          ),
      ],
    );

    final rows = title == null || _preview == null
        ? const <MatchRow>[]
        : _rows().where((row) {
            if (row.next == null) return _showAll && row.now.isNotEmpty;
            return _showAll || row.next != row.now;
          }).toList();
    final compare = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              l.matchCompare,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _showAll ? '' : l.matchSameHidden,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: skin.muted),
              ),
            ),
            Checkbox(
              value: _showAll,
              onChanged: (v) => setState(() => _showAll = v ?? false),
            ),
            Flexible(
              child: Text(
                l.matchShowAll,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_selected == null)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _busy ? '' : l.matchPickHit,
              style: TextStyle(color: skin.muted),
            ),
          )
        else if (_preview == null)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(l.matchNothingNew, style: TextStyle(color: skin.muted)),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: skin.text.withValues(alpha: .03),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                for (final row in rows)
                  CompareRow(
                    row,
                    source: sourceName(_selected!.source),
                    locked: title!.locked.contains(row.field),
                    taken: _take.contains(row.field),
                    newImage: switch (row.field) {
                      'cover' => _preview!['poster'] as String?,
                      'backdrop' => _preview!['backdrop'] as String?,
                      _ => null,
                    },
                    onChanged: (on) => setState(
                      () => on ? _take.add(row.field) : _take.remove(row.field),
                    ),
                    onPickImage: switch (row.field) {
                      'cover' => () => _pickImage(backdrop: false),
                      'backdrop' => () => _pickImage(backdrop: true),
                      _ => null,
                    },
                    stacked: !wide,
                  ),
              ],
            ),
          ),
      ],
    );

    final footer = Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 18),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Checkbox(
                value: _writeFile,
                onChanged: (v) => setState(() => _writeFile = v ?? false),
              ),
              Flexible(
                child: Text(
                  l.matchWriteFile,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          // Auf dem Handy brechen die beiden Knöpfe um
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: _busy ? null : _advance,
                child: Text(l.matchSkip),
              ),
              FilledButton(
                onPressed: _busy || _preview == null || _take.isEmpty
                    ? null
                    : _apply,
                child: Text(l.matchApply(_take.length)),
              ),
            ],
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
        constraints: const BoxConstraints(maxWidth: 1300, maxHeight: 760),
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
                          width: 330,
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
