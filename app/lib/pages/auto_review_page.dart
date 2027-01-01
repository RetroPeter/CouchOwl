import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import '../widgets/setting_parts.dart';
import 'match_page.dart';

/// Reiter der Liste: unsicher, kein Treffer, vom automatischen Abgleich ausgenommen
enum _Tab { unsure, none, never }

/// „Abgleich prüfen“: Was der automatische Abgleich nicht sicher zuordnen konnte. Ein
/// Bereich der Einstellungen; nichts davon wurde verändert.
class AutoReviewPanel extends StatefulWidget {
  const AutoReviewPanel({super.key});

  @override
  State<AutoReviewPanel> createState() => _AutoReviewPanelState();
}

class _AutoReviewPanelState extends State<AutoReviewPanel> {
  _Tab _tab = _Tab.unsure;
  int? _library;
  List<Library>? _libraries;
  Json? _data;
  String? _error;

  /// Titel, an denen gerade gearbeitet wird
  final _busy = <int>{};

  @override
  void initState() {
    super.initState();
    _loadLibraries();
    _load();
  }

  Future<void> _loadLibraries() async {
    try {
      final list = await context.app.session.api.get<List<dynamic>>(
        '/libraries',
      );
      if (!mounted) return;
      setState(
        () => _libraries = [
          for (final l in list)
            if ((l as Json)['kind'] != 'music') Library.fromJson(l),
        ],
      );
    } on Object {
      // Ohne Liste bleibt die Auswahl „Alle Bibliotheken“
    }
  }

  Future<void> _load() async {
    try {
      final data = await context.app.session.api.get<Json>(
        '/auto-match/review',
        {'tab': _tab.name, 'library': ?_library?.toString()},
      );
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    }
  }

  Future<void> _work(int title, Future<void> Function() action) async {
    setState(() => _busy.add(title));
    try {
      await action();
    } on Object catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    }
    if (!mounted) return;
    setState(() => _busy.remove(title));
    await _load();
  }

  void _accept(int title) => _work(
    title,
    () =>
        context.app.session.api.post<void>('/auto-match/review/$title/accept'),
  );

  void _never(int title, bool never) => _work(
    title,
    () => context.app.session.api.put<void>('/titles/$title/auto-never', {
      'never': never,
    }),
  );

  void _choose(int title) =>
      _work(title, () async => await openMatch(context, [title]));

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final data = _data;
    final counts = (data?['counts'] as Json?) ?? const {};
    int count(_Tab t) => (counts[t.name] as int?) ?? 0;
    final items = [
      for (final i in (data?['items'] as List?) ?? const []) i as Json,
    ];
    final libraries = _libraries ?? const <Library>[];
    final tabs = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (tab, label) in [
            (_Tab.unsure, l.reviewUnsure),
            (_Tab.none, l.reviewNone),
            (_Tab.never, l.reviewNever),
          ])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('$label · ${count(tab)}'),
                selected: _tab == tab,
                onSelected: (_) {
                  setState(() {
                    _tab = tab;
                    _data = null;
                  });
                  _load();
                },
              ),
            ),
        ],
      ),
    );
    // Karten, sobald der Platz neben der Seitenleiste für eine Zeile nicht reicht
    return LayoutBuilder(
      builder: (context, box) {
        final phone = box.maxWidth < 820;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    l.reviewTitle,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.7,
                    ),
                  ),
                ),
                if (count(_Tab.unsure) + count(_Tab.none) case final open
                    when open > 0) ...[
                  const SizedBox(width: 14),
                  Container(
                    height: 26,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: skin.fill,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      '$open',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: skin.onFill,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              l.reviewIntro,
              style: TextStyle(fontSize: 15, color: skin.muted),
            ),
            const SizedBox(height: 26),
            // AP-1: alles Offene der Reihe nach, wie früher „Abgleich starten“
            if (((data?['open'] as List?) ?? const []).cast<int>()
                case final open when open.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: SettingCard(
                  children: [
                    SettingLine(
                      l.reviewOpenTitles(open.length),
                      l.matchOpenHint,
                      last: true,
                      control: FilledButton(
                        onPressed: () async {
                          await openMatch(context, open);
                          if (mounted) await _load();
                        },
                        child: Text(l.reviewOneByOne),
                      ),
                    ),
                  ],
                ),
              ),
            if (libraries.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DropdownButton<int?>(
                    value: _library,
                    dropdownColor: skin.panel,
                    items: [
                      DropdownMenuItem(child: Text(l.reviewAllLibraries)),
                      for (final lib in libraries)
                        DropdownMenuItem(value: lib.id, child: Text(lib.name)),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _library = v;
                        _data = null;
                      });
                      _load();
                    },
                  ),
                ),
              ),
            tabs,
            const SizedBox(height: 16),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Skin.danger),
                ),
              ),
            if (data == null && _error == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              Text(l.reviewEmpty, style: TextStyle(color: skin.muted))
            else if (phone)
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _Card(
                    item,
                    tab: _tab,
                    busy: _busy.contains(item['title_id']),
                    onAccept: _accept,
                    onChoose: _choose,
                    onNever: _never,
                  ),
                )
            else
              SettingCard(
                children: [
                  for (final (i, item) in items.indexed)
                    _Row(
                      item,
                      tab: _tab,
                      last: i == items.length - 1,
                      busy: _busy.contains(item['title_id']),
                      onAccept: _accept,
                      onChoose: _choose,
                      onNever: _never,
                    ),
                ],
              ),
            const SizedBox(height: 12),
            Text(
              l.reviewFoot,
              style: TextStyle(fontSize: 12, color: skin.muted),
            ),
          ],
        );
      },
    );
  }
}

/// Pfad eines Bilds: das eigene Plakat oder das der Quelle über den Server
String _ownPoster(Json item) => '/titles/${item['title_id']}/poster';
String? _remote(Json? s) => switch (s?['image']) {
  final String url => '/meta/image?url=${Uri.encodeQueryComponent(url)}',
  _ => null,
};

String _reason(BuildContext context, Json item) {
  final l = context.l;
  return switch (item['reason']) {
    'close' => l.reviewReasonClose,
    'no_year' => l.reviewReasonNoYear,
    'below_min' => l.reviewReasonBelowMin,
    'part' => l.reviewReasonPart,
    'none' => l.reviewReasonNone,
    'untried' => l.reviewReasonUntried,
    _ => '',
  };
}

/// Jahr und Laufzeit bzw. Staffeln eines Vorschlags
String _info(BuildContext context, Json s) => [
  ?(s['year'] as int?)?.toString(),
  if (s['seasons'] case final int n) context.l.reviewSeasons(n),
  if (s['runtime_min'] case final int m) runtimeText(context, m),
].join(' · ');

/// Zeigt ein Plakat kurz groß über der Liste. Ein Tipp irgendwo schließt es wieder, im
/// Browser auch Esc.
void showPosterLarge(BuildContext context, String path, String label) {
  final size = MediaQuery.sizeOf(context);
  final width = (size.width * .6).clamp(200.0, 340.0);
  showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: label,
    barrierColor: Colors.black.withValues(alpha: .72),
    pageBuilder: (context, _, _) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                width: width,
                height: width * 1.5,
                child: ApiImage(path),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Antippbares Plakat
class _Cover extends StatelessWidget {
  const _Cover(this.path, this.label, {required this.width});

  final String? path;
  final String label;
  final double width;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final path = this.path;
    final box = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: width,
        height: width * 1.5,
        child: path == null
            ? ColoredBox(color: skin.text.withValues(alpha: .08))
            : ApiImage(path),
      ),
    );
    if (path == null) return box;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: () => showPosterLarge(context, path, label),
        child: MouseRegion(cursor: SystemMouseCursors.zoomIn, child: box),
      ),
    );
  }
}

/// Punkte als Balken mit Zahl; unter 80 gedämpft
class _Bar extends StatelessWidget {
  const _Bar(this.score);

  final int score;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final color = score >= 80 ? skin.accent : const Color(0xFFC9A43C);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 80,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: score / 100,
              minHeight: 6,
              color: color,
              backgroundColor: skin.text.withValues(alpha: .12),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$score %',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

typedef _OnTitle = void Function(int title);
typedef _OnNever = void Function(int title, bool never);

/// Knöpfe je Eintrag, abhängig vom Reiter
List<Widget> _buttons(
  BuildContext context,
  Json item,
  _Tab tab, {
  required bool busy,
  required _OnTitle onAccept,
  required _OnTitle onChoose,
  required _OnNever onNever,
  bool compact = false,
}) {
  final l = context.l;
  final id = item['title_id'] as int;
  final hasBest = item['best'] != null;
  if (tab == _Tab.never) {
    return [
      OutlinedButton(
        onPressed: busy ? null : () => onNever(id, false),
        child: Text(l.reviewAllowAgain),
      ),
    ];
  }
  return [
    if (hasBest)
      FilledButton.icon(
        onPressed: busy ? null : () => onAccept(id),
        icon: const Icon(Icons.check, size: 18),
        label: Text(l.reviewAccept),
      ),
    if (hasBest)
      OutlinedButton(
        onPressed: busy ? null : () => onChoose(id),
        child: Text(compact ? l.reviewOtherShort : l.reviewOther),
      )
    else
      FilledButton(
        onPressed: busy ? null : () => onChoose(id),
        child: Text(l.reviewSearch),
      ),
    if (!compact)
      OutlinedButton(
        onPressed: busy ? null : () => onNever(id, true),
        child: Text(l.reviewNeverMatch),
      ),
  ];
}

class _Row extends StatelessWidget {
  const _Row(
    this.item, {
    required this.tab,
    required this.last,
    required this.busy,
    required this.onAccept,
    required this.onChoose,
    required this.onNever,
  });

  final Json item;
  final _Tab tab;
  final bool last;
  final bool busy;
  final _OnTitle onAccept;
  final _OnTitle onChoose;
  final _OnNever onNever;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final best = item['best'] as Json?;
    final second = item['second'] as Json?;
    final name = item['title'] as String;
    final reason = _reason(context, item);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(color: skin.text.withValues(alpha: .06)),
              ),
      ),
      child: Row(
        children: [
          _Cover(
            (item['has_poster'] as bool? ?? false) ? _ownPoster(item) : null,
            name,
            width: 56,
          ),
          const SizedBox(width: 18),
          SizedBox(
            width: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item['library']}/${item['folder']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: skin.muted),
                ),
                if (reason.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    reason,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFC9A43C),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (tab != _Tab.never) ...[
            Icon(Icons.arrow_forward, size: 18, color: skin.muted),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: tab == _Tab.never
                ? const SizedBox.shrink()
                : best == null
                ? Text(
                    l.reviewNoSuggestion,
                    style: TextStyle(color: skin.muted),
                  )
                : Row(
                    children: [
                      _Cover(_remote(best), best['title'] as String, width: 44),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              best['title'] as String,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              _info(context, best),
                              style: TextStyle(fontSize: 12, color: skin.muted),
                            ),
                            const SizedBox(height: 4),
                            _Bar(best['score'] as int),
                            if (second != null)
                              Text(
                                '2. ${second['title']} · ${second['score']} %',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: skin.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(width: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _buttons(
              context,
              item,
              tab,
              busy: busy,
              onAccept: onAccept,
              onChoose: onChoose,
              onNever: onNever,
            ),
          ),
        ],
      ),
    );
  }
}

/// Handy: ein Eintrag als Karte; „Nie abgleichen“ steckt hinter „⋯“
class _Card extends StatelessWidget {
  const _Card(
    this.item, {
    required this.tab,
    required this.busy,
    required this.onAccept,
    required this.onChoose,
    required this.onNever,
  });

  final Json item;
  final _Tab tab;
  final bool busy;
  final _OnTitle onAccept;
  final _OnTitle onChoose;
  final _OnNever onNever;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final best = item['best'] as Json?;
    final name = item['title'] as String;
    final reason = _reason(context, item);
    final id = item['title_id'] as int;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: skin.text.withValues(alpha: .05),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Cover(
                (item['has_poster'] as bool? ?? false)
                    ? _ownPoster(item)
                    : null,
                name,
                width: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (reason.isNotEmpty)
                      Text(
                        reason,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFC9A43C),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (best != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: skin.text.withValues(alpha: .04),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  _Cover(_remote(best), best['title'] as String, width: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          best['title'] as String,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _info(context, best),
                          style: TextStyle(fontSize: 11, color: skin.muted),
                        ),
                        const SizedBox(height: 3),
                        _Bar(best['score'] as int),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _buttons(
                    context,
                    item,
                    tab,
                    busy: busy,
                    onAccept: onAccept,
                    onChoose: onChoose,
                    onNever: onNever,
                    compact: true,
                  ),
                ),
              ),
              if (tab != _Tab.never)
                PopupMenuButton<void>(
                  tooltip: l.reviewNeverMatch,
                  icon: const Icon(Icons.more_horiz),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      onTap: busy ? null : () => onNever(id, true),
                      child: Text(l.reviewNeverMatch),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
