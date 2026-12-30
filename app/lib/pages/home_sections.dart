import 'package:flutter/material.dart';

import '../core/app_settings.dart' show HomeRow;
import '../core/media.dart';
import '../core/models.dart' show Json;
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'music_page.dart';
import 'play_actions.dart';
import 'settings_panels.dart' show say;

/// Ohne Plakat steht der Name auf der Fläche.
class PosterOrName extends StatelessWidget {
  const PosterOrName(this.title, {super.key});

  final TitleSummary title;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final name = ColoredBox(
      color: skin.panel,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Text(
            title.title,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w800, color: skin.muted),
          ),
        ),
      ),
    );
    return title.hasPoster ? ApiImage(title.posterPath, fallback: name) : name;
  }
}

/// Reiter „Für dich“: die große Bühne mit den Tipps daneben, darunter die Reihen.
class ForYou extends StatelessWidget {
  const ForYou({
    super.key,
    required this.hero,
    required this.titles,
    required this.edge,
    required this.onOpen,
    required this.resume,
    required this.onPlay,
    required this.onWatchlist,
  });

  /// Angefangene Titel für „Weiterschauen“
  final List<Resume> resume;
  final Future<void> Function(int titleId, {int? fileId}) onPlay;
  final ValueChanged<TitleSummary> onWatchlist;

  /// Der Titel des Tages; fehlt, solange kein Titel ein Hintergrundbild hat
  final TitleDetail? hero;
  final List<TitleSummary> titles;
  final double edge;
  final ValueChanged<TitleSummary> onOpen;

  /// So lange gilt ein Titel als neu
  static const _newFor = Duration(days: 14);

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final muted = TextStyle(fontSize: 14, color: skin.muted);
    // Neben der Bühne: die Titel nach dem des Tages, reihum
    final start = hero == null
        ? 0
        : titles.indexWhere((t) => t.id == hero!.id) + 1;
    final picks = [
      for (var i = 0; i < titles.length && i < 12; i++)
        titles[(start + i) % titles.length],
    ].where((t) => t.id != hero?.id).toList();
    final newSince =
        DateTime.now().subtract(_newFor).millisecondsSinceEpoch ~/ 1000;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(edge, 14, edge, 16),
          child: RowHeading(
            l.todayForYou,
            large: true,
            trailing: Text(l.todaySub, style: muted),
          ),
        ),
        SizedBox(
          height: 380,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: edge),
            children: [
              if (hero case final hero?)
                _Stage(
                  hero,
                  onOpen: () => onOpen(hero),
                  onPlay: () => onPlay(hero.id),
                  onWatchlist: () => onWatchlist(hero),
                ),
              for (final pick in picks)
                Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: _Pick(
                    pick,
                    tag: pick.addedAt >= newSince
                        ? l.tagNew
                        : pick.genres.firstOrNull,
                    onTap: () => onOpen(pick),
                  ),
                ),
            ],
          ),
        ),
        HomeRows(
          titles: titles,
          edge: edge,
          onOpen: onOpen,
          onPlay: onPlay,
          // „Weiterschauen“ erscheint, sobald etwas angefangen ist
          continueRow: resume.isEmpty
              ? null
              : _Continue(
                  resume: resume,
                  titles: titles,
                  edge: edge,
                  onPlay: onPlay,
                ),
        ),
      ],
    );
  }
}

/// Die Reihe „Weiterschauen“: je angefangenem Titel eine Karte mit Bild, Stand und Rest.
/// „Weiterschauen“ mit „Bearbeiten“: Dann trägt jede Kachel ein X, das den Titel aus der
/// Reihe nimmt. Er verschwindet sofort; lehnt der Server ab, kommt er zurück.
class _Continue extends StatefulWidget {
  const _Continue({
    required this.resume,
    required this.titles,
    required this.edge,
    required this.onPlay,
  });

  final List<Resume> resume;
  final List<TitleSummary> titles;
  final double edge;
  final Future<void> Function(int titleId, {int? fileId}) onPlay;

  @override
  State<_Continue> createState() => _ContinueState();
}

class _ContinueState extends State<_Continue> {
  bool _editing = false;
  final _removed = <int>{};

  Future<void> _remove(int titleId) async {
    setState(() => _removed.add(titleId));
    try {
      await context.app.session.api.delete<void>('/continue/$titleId');
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _removed.remove(titleId));
      say(context, errorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final resume = [
      for (final r in widget.resume)
        if (!_removed.contains(r.titleId)) r,
    ];
    if (resume.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(widget.edge, 36, widget.edge, 14),
          child: RowHeading(
            l.continueWatching,
            trailing: TextButton(
              onPressed: () => setState(() => _editing = !_editing),
              style: TextButton.styleFrom(
                foregroundColor: skin.accent,
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(_editing ? l.picturesDone : l.edit),
            ),
          ),
        ),
        ResumeRow(
          resume: resume,
          titles: widget.titles,
          edge: widget.edge,
          compact: false,
          onPlay: widget.onPlay,
          onRemove: _editing ? _remove : null,
        ),
      ],
    );
  }
}

class ResumeRow extends StatelessWidget {
  const ResumeRow({
    super.key,
    required this.resume,
    required this.titles,
    required this.edge,
    required this.compact,
    required this.onPlay,
    this.onRemove,
  });

  final List<Resume> resume;
  final List<TitleSummary> titles;
  final double edge;

  /// Handy: Bild oben, Text darunter
  final bool compact;
  final Future<void> Function(int titleId, {int? fileId}) onPlay;

  /// Beim Bearbeiten: nimmt einen Titel aus der Reihe; sonst `null`
  final ValueChanged<int>? onRemove;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final byId = {for (final t in titles) t.id: t};
    final entries = [
      for (final r in resume)
        if (byId[r.titleId] case final title?) (r, title),
    ];
    return SizedBox(
      height: compact ? 172 : 104,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: edge),
        itemCount: entries.length,
        separatorBuilder: (_, _) => SizedBox(width: compact ? 12 : 14),
        itemBuilder: (context, i) {
          final (r, title) = entries[i];
          final image = ApiImage(
            r.hasThumb
                ? '/episodes/${r.episodeId}/thumb'
                : title.hasBackdrop
                ? title.backdropPath
                : title.posterPath,
            fallback: const Blank(radius: 0),
          );
          final bar = ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: r.progress,
              minHeight: 4,
              color: skin.accent,
              backgroundColor: skin.text.withValues(alpha: .3),
            ),
          );
          final name = Text(
            title.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 14 : 15,
              fontWeight: FontWeight.w800,
            ),
          );
          final rest = Text(
            [
              if (r.episode case final episode?)
                l.episodeLong(r.season ?? 0, episode),
              if (r.minutesLeft case final minutes?)
                l.timeLeft(runtimeText(context, minutes)),
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: skin.muted),
          );
          final card = Semantics(
            button: true,
            label: title.title,
            child: Material(
              color: compact
                  ? Colors.transparent
                  : skin.text.withValues(alpha: .06),
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onPlay(title.id, fileId: r.fileId),
                child: compact
                    ? SizedBox(
                        width: 212,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: SizedBox(
                                height: 119,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    image,
                                    Positioned(
                                      left: 10,
                                      right: 10,
                                      bottom: 10,
                                      child: bar,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            name,
                            const SizedBox(height: 2),
                            rest,
                          ],
                        ),
                      )
                    : Container(
                        width: 360,
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 150,
                                height: 84,
                                child: image,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  name,
                                  const SizedBox(height: 4),
                                  rest,
                                  const SizedBox(height: 10),
                                  bar,
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          );
          final remove = onRemove;
          if (remove == null) return card;
          return Stack(
            children: [
              card,
              Positioned(
                top: 6,
                right: 6,
                child: Material(
                  color: Colors.black.withValues(alpha: .65),
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: IconButton(
                    tooltip: l.removeFromContinue(title.title),
                    onPressed: () => remove(title.id),
                    icon: const Icon(Icons.close, size: 18),
                    color: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// „Weiterschauen“ ganz, als Liste: auf dem Handy hinter „Alle“. Jeder Eintrag lässt sich
/// abspielen oder per X herausnehmen.
class ContinuePage extends StatefulWidget {
  const ContinuePage({
    super.key,
    required this.resume,
    required this.titles,
    required this.onPlay,
  });

  final List<Resume> resume;
  final List<TitleSummary> titles;
  final Future<void> Function(int titleId, {int? fileId}) onPlay;

  @override
  State<ContinuePage> createState() => _ContinuePageState();
}

class _ContinuePageState extends State<ContinuePage> {
  final _removed = <int>{};

  Future<void> _remove(int titleId) async {
    setState(() => _removed.add(titleId));
    try {
      await context.app.session.api.delete<void>('/continue/$titleId');
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _removed.remove(titleId));
      say(context, errorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final byId = {for (final t in widget.titles) t.id: t};
    final entries = [
      for (final r in widget.resume)
        if (!_removed.contains(r.titleId))
          if (byId[r.titleId] case final title?) (r, title),
    ];
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          bottom: false,
          // Eigene Fläche für die Zeilen: Sonst verdeckte der Hintergrund ihren Tipp-Effekt
          child: Material(
            type: MaterialType.transparency,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: l.back,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.chevron_left),
                  ),
                ),
                Text(
                  l.continueWatching,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.6,
                  ),
                ),
                const SizedBox(height: 16),
                for (final (r, title) in entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 96,
                        height: 54,
                        child: ApiImage(
                          r.hasThumb
                              ? '/episodes/${r.episodeId}/thumb'
                              : title.hasBackdrop
                              ? title.backdropPath
                              : title.posterPath,
                          fallback: const Blank(radius: 0),
                        ),
                      ),
                    ),
                    title: Text(
                      title.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      [
                        if (r.episode case final episode?)
                          l.episodeLong(r.season ?? 0, episode),
                        if (r.minutesLeft case final minutes?)
                          l.timeLeft(runtimeText(context, minutes)),
                      ].join(' · '),
                      style: TextStyle(color: skin.muted),
                    ),
                    trailing: IconButton(
                      tooltip: l.removeFromContinue(title.title),
                      onPressed: () => _remove(title.id),
                      icon: const Icon(Icons.close),
                    ),
                    onTap: () => widget.onPlay(title.id, fileId: r.fileId),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reihe von Plakaten mit Überschrift; leer zeigt sie nichts.
class PosterRow extends StatelessWidget {
  const PosterRow({
    super.key,
    required this.heading,
    required this.titles,
    required this.edge,
    required this.onOpen,
    this.hint,
    this.top = 36,
  });

  final String heading;

  /// Kleine Erklärung neben der Überschrift
  final String? hint;
  final List<TitleSummary> titles;
  final double edge;
  final double top;
  final ValueChanged<TitleSummary> onOpen;

  @override
  Widget build(BuildContext context) {
    if (titles.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(edge, top, edge, 14),
          child: RowHeading(
            heading,
            trailing: hint == null
                ? null
                : Text(
                    hint!,
                    style: TextStyle(fontSize: 13, color: context.skin.muted),
                  ),
          ),
        ),
        SizedBox(
          height: 180,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: edge),
            itemCount: titles.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => Semantics(
              button: true,
              label: titles[i].title,
              excludeSemantics: true,
              child: Material(
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onOpen(titles[i]),
                  child: SizedBox(width: 120, child: PosterOrName(titles[i])),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Die Reihen unter „Heute für dich“ in der eingestellten Reihenfolge. Empfehlungen,
/// „Als Nächstes“ und „Lange nicht geschaut“ kommen vom Server (`/recommendations`), nur
/// aus der eigenen Sammlung; was dort genannt wird, hier in [titles] aber fehlt, fällt weg.
class HomeRows extends StatefulWidget {
  const HomeRows({
    super.key,
    required this.titles,
    required this.edge,
    required this.onOpen,
    required this.onPlay,
    required this.continueRow,
    this.top = 36,
    this.compact = false,
  });

  final List<TitleSummary> titles;
  final double edge;
  final double top;

  /// Handy: Kacheln im Hochformat
  final bool compact;
  final ValueChanged<TitleSummary> onOpen;
  final Future<void> Function(int titleId, {int? fileId}) onPlay;

  /// „Weiterschauen“, wie die Seite es zeigt; `null`, solange nichts angefangen ist
  final Widget? continueRow;

  @override
  State<HomeRows> createState() => _HomeRowsState();
}

class _HomeRowsState extends State<HomeRows> {
  late final Future<Json> _data = context.app.session.api
      .get<Json>('/recommendations')
      .catchError((Object _) => <String, dynamic>{});

  /// So viele neue Titel je Reihe
  static const _newest = 20;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final titles = widget.titles;
    final byId = {for (final t in titles) t.id: t};
    List<TitleSummary> pick(Object? ids) => [
      for (final id in ids as List? ?? const []) ?byId[id],
    ];
    List<TitleSummary> newest(bool shows) =>
        (titles.where((t) => t.isShow == shows).toList()
              ..sort((a, b) => b.addedAt.compareTo(a.addedAt)))
            .take(_newest)
            .toList();
    Widget posters(String heading, List<TitleSummary> list, [String? hint]) =>
        PosterRow(
          heading: heading,
          hint: hint,
          titles: list,
          edge: widget.edge,
          top: widget.top,
          onOpen: widget.onOpen,
        );
    return ListenableBuilder(
      listenable: context.app.settings,
      builder: (context, _) => FutureBuilder(
        future: _data,
        builder: (context, snap) {
          final data = snap.data ?? const <String, dynamic>{};
          final because = data['because'] as Json?;
          final seed = byId[because?['title_id']];
          final person = data['with_person'] as Json?;
          final upNext = [
            for (final j in data['up_next'] as List? ?? const [])
              Resume.fromJson(j as Json),
          ].where((r) => byId.containsKey(r.titleId)).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final row in context.app.settings.homeRows)
                switch (row) {
                  HomeRow.continueWatching =>
                    widget.continueRow ?? const SizedBox.shrink(),
                  HomeRow.upNext when upNext.isNotEmpty => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          widget.edge,
                          widget.top,
                          widget.edge,
                          14,
                        ),
                        child: RowHeading(l.upNext),
                      ),
                      ResumeRow(
                        resume: upNext,
                        titles: titles,
                        edge: widget.edge,
                        compact: widget.compact,
                        onPlay: widget.onPlay,
                      ),
                    ],
                  ),
                  HomeRow.recommendations => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (seed != null)
                        posters(
                          l.recBecause(seed.title),
                          pick(because!['titles']),
                          l.recBecauseHint,
                        ),
                      if (person != null)
                        posters(
                          l.recWith(person['name'] as String),
                          pick(person['titles']),
                          l.recWithHint,
                        ),
                    ],
                  ),
                  HomeRow.newMovies => posters(
                    l.newIn(l.kindMovies),
                    newest(false),
                  ),
                  HomeRow.newShows => posters(
                    l.newIn(l.kindShows),
                    newest(true),
                  ),
                  HomeRow.favorites => posters(
                    l.favorites,
                    titles.where((t) => t.favorite).toList(),
                  ),
                  HomeRow.watchlist => posters(
                    l.navWatchlist,
                    titles.where((t) => t.watchlist).toList(),
                  ),
                  HomeRow.stale => posters(
                    l.recStale,
                    pick(data['stale']),
                    l.recStaleHint,
                  ),
                  HomeRow.music => HomeMusicRow(edge: widget.edge),
                  HomeRow.upNext => const SizedBox.shrink(),
                },
            ],
          );
        },
      ),
    );
  }
}

/// Reihe leerer Flächen für etwas, das es noch nicht gibt.
class BlankRow extends StatelessWidget {
  const BlankRow({
    super.key,
    required this.edge,
    required this.height,
    required this.count,
    required this.builder,
    this.gap = 14,
  });

  final double gap;

  final double edge;
  final double height;
  final int count;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => NotYet(
    child: SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: edge),
        itemCount: count,
        separatorBuilder: (_, _) => SizedBox(width: gap),
        itemBuilder: (context, _) => builder(context),
      ),
    ),
  );
}

/// Die große Bühne: Hintergrundbild, kleines Plakat, Titel, Angaben, Knöpfe.
class _Stage extends StatelessWidget {
  const _Stage(
    this.title, {
    required this.onOpen,
    required this.onPlay,
    required this.onWatchlist,
  });

  final TitleDetail title;
  final VoidCallback onOpen;
  final VoidCallback onPlay;
  final VoidCallback onWatchlist;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final media = title.files.firstOrNull?.media;
    final quality = [?media?.resolution, ?media?.hdr].join(' ');
    final facts = [
      ?title.genres.firstOrNull,
      ?title.year?.toString(),
      if (title.runtimeMin case final minutes?) runtimeText(context, minutes),
    ].join(' · ');
    return Semantics(
      button: true,
      label: title.title,
      child: Material(
        color: skin.brightness == Brightness.dark
            ? const Color(0xFF1A1B1F)
            : const Color(0xFF2A140E),
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: SizedBox(
            width: 676,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ApiImage(title.backdropPath),
                Positioned(
                  left: 16,
                  bottom: 16,
                  width: 412,
                  child: Glass(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (title.hasPoster)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 84,
                              height: 126,
                              child: ApiImage(title.posterPath),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          title.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.3,
                            height: 1,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text.rich(
                          TextSpan(
                            text: facts,
                            children: [
                              if (quality.isNotEmpty)
                                TextSpan(
                                  text: ' · $quality',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                          style: TextStyle(fontSize: 14, color: skin.body),
                        ),
                        if (title.plot case final plot?) ...[
                          const SizedBox(height: 12),
                          Text(
                            plot,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.5,
                              color: skin.body,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            PlayButton(
                              label: playLabel(context, title),
                              onTap: onPlay,
                            ),
                            GhostCircle(
                              icon: title.watchlist
                                  ? Icons.bookmark
                                  : Icons.add,
                              label: title.watchlist
                                  ? l.watchlistRemove
                                  : l.watchlistAdd,
                              active: title.watchlist,
                              onTap: onWatchlist,
                            ),
                            GhostCircle(
                              icon: Icons.info_outline,
                              label: l.moreInfo,
                              onTap: onOpen,
                            ),
                          ],
                        ),
                      ],
                    ),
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

/// Hohe Plakatkarte neben der Bühne, mit Marke oben links.
class _Pick extends StatelessWidget {
  const _Pick(this.title, {required this.tag, required this.onTap});

  final TitleSummary title;
  final String? tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Semantics(
      button: true,
      label: title.title,
      excludeSemantics: true,
      child: Material(
        color: skin.panel,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 253,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PosterOrName(title),
                if (tag case final tag?)
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      height: 26,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: ShapeDecoration(
                        color: skin.background.withValues(alpha: .7),
                        shape: const StadiumBorder(),
                      ),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          tag,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: skin.text,
                          ),
                        ),
                      ),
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
