import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import 'pictures_page.dart';
import '../widgets/api_image.dart';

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
  final other => other,
};

/// „TMDB 7,4 · IMDb 7,2“
String ratingsLine(Map<String, double> ratings) => [
  for (final e in ratings.entries)
    '${sourceName(e.key)} ${e.value.toStringAsFixed(e.value == e.value.roundToDouble() && e.value > 10 ? 0 : 1).replaceAll('.', ',')}',
].join(' · ');

/// Ein Feld im Vergleich: jetzt und neu als Text; `null` = die Quelle weiß nichts dazu.
typedef _Row = ({String field, String label, String now, String? next});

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

  List<_Row> _rows() {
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
      child: Row(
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
                child: _SourceChip(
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
          _Hit(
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
        ? const <_Row>[]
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
                  _CompareRow(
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

class _SourceChip extends StatelessWidget {
  const _SourceChip(this.name, {required this.on, this.failed = false});

  final String name;
  final bool on;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: ShapeDecoration(
        color: (on ? skin.accent : skin.text).withValues(alpha: on ? .16 : .06),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: failed
                  ? const Color(0xFFE5484D)
                  : on
                  ? const Color(0xFF6FE0A0)
                  : skin.muted,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            name,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: on ? skin.text : skin.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bild einer Quelle, durch den eigenen Server gereicht.
class RemoteImage extends StatelessWidget {
  const RemoteImage(this.url, {super.key});

  final String url;

  @override
  Widget build(BuildContext context) =>
      ApiImage('/meta/image?url=${Uri.encodeQueryComponent(url)}');
}

class _Hit extends StatelessWidget {
  const _Hit(
    this.candidate, {
    required this.selected,
    required this.exact,
    required this.sameTitleOnly,
    required this.onTap,
  });

  final MatchCandidate candidate;
  final bool selected;
  final bool exact;
  final bool sameTitleOnly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? skin.accent.withValues(alpha: .14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 56,
                    height: 84,
                    child: candidate.image == null
                        ? ColoredBox(color: skin.text.withValues(alpha: .08))
                        : RemoteImage(candidate.image!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        candidate.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          ?candidate.year?.toString(),
                          sourceName(candidate.source),
                        ].join(' · '),
                        style: TextStyle(fontSize: 12, color: skin.muted),
                      ),
                      const SizedBox(height: 4),
                      if (exact)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: ShapeDecoration(
                            color: const Color(
                              0xFF6FE0A0,
                            ).withValues(alpha: .18),
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            l.matchExact,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      else if (sameTitleOnly)
                        Text(
                          l.matchTitleOnly,
                          style: TextStyle(fontSize: 11, color: skin.muted),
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

class _CompareRow extends StatelessWidget {
  const _CompareRow(
    this.row, {
    required this.source,
    required this.locked,
    required this.taken,
    required this.newImage,
    required this.onChanged,
    required this.stacked,
    this.onPickImage,
  });

  /// Bei Cover und Hintergrundbild: öffnet die Bildauswahl für dieses Feld
  final VoidCallback? onPickImage;

  final _Row row;
  final String source;
  final bool locked;
  final bool taken;
  final String? newImage;
  final ValueChanged<bool> onChanged;

  /// Auf dem Handy stehen „Jetzt“ und „Neu“ untereinander
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final dash = l.unknownValue;
    final muted = TextStyle(fontSize: 13, color: skin.muted);
    final nowText = Text(
      row.now.isEmpty ? dash : row.now,
      maxLines: 5,
      overflow: TextOverflow.ellipsis,
      style: row.now.isEmpty ? muted : const TextStyle(fontSize: 13),
    );
    final now = onPickImage == null
        ? nowText
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              nowText,
              TextButton.icon(
                onPressed: onPickImage,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: Text(l.picturesTitle),
              ),
            ],
          );
    final next = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (newImage case final image?)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: row.field == 'cover' ? 84 : 168,
                height: row.field == 'cover' ? 126 : 94,
                // Ein Klick auf das Bild öffnet die Auswahl aller Bilder
                child: InkWell(onTap: onPickImage, child: RemoteImage(image)),
              ),
            ),
          )
        else
          Text(
            row.next ?? dash,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: locked || row.next == null
                ? muted
                : const TextStyle(fontSize: 13),
          ),
        if (locked) Text(l.matchLocked, style: muted.copyWith(fontSize: 12)),
      ],
    );
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            row.label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
        if (locked) ...[
          const SizedBox(width: 6),
          Icon(Icons.lock, size: 14, color: skin.muted),
        ],
      ],
    );
    final check = Checkbox(
      value: taken && !locked,
      onChanged: locked || row.next == null
          ? null
          : (v) => onChanged(v ?? false),
      semanticLabel: l.matchTake(row.label),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: stacked
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                check,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      label,
                      const SizedBox(height: 4),
                      Text(l.matchNow, style: muted.copyWith(fontSize: 11)),
                      now,
                      const SizedBox(height: 6),
                      Text(
                        l.matchNewFrom(source),
                        style: muted.copyWith(fontSize: 11),
                      ),
                      next,
                    ],
                  ),
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                check,
                SizedBox(
                  width: 150,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: label,
                  ),
                ),
                Expanded(
                  flex: 36,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12, right: 12),
                    child: now,
                  ),
                ),
                Expanded(
                  flex: 42,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: next,
                  ),
                ),
              ],
            ),
    );
  }
}
