import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'play_actions.dart';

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
        // „Weiterschauen“ erscheint, sobald etwas angefangen ist
        if (resume.isNotEmpty) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(edge, 36, edge, 14),
            child: RowHeading(
              l.continueWatching,
              trailing: NotYet(
                child: Text(
                  l.edit,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: skin.accent,
                  ),
                ),
              ),
            ),
          ),
          ResumeRow(
            resume: resume,
            titles: titles,
            edge: edge,
            compact: false,
            onPlay: onPlay,
          ),
        ],
        // Die Musikreihe des Entwurfs kommt mit der Musik; bis dahin leere Flächen
        Padding(
          padding: EdgeInsets.fromLTRB(edge, 36, edge, 14),
          child: RowHeading(
            l.musicMatching,
            trailing: Text(l.musicMatchingSub, style: muted),
          ),
        ),
        BlankRow(
          edge: edge,
          height: 172,
          count: 8,
          builder: (_) => const Blank(width: 172, height: 172),
        ),
      ],
    );
  }
}

/// Die Reihe „Weiterschauen“: je angefangenem Titel eine Karte mit Bild, Stand und Rest.
class ResumeRow extends StatelessWidget {
  const ResumeRow({
    super.key,
    required this.resume,
    required this.titles,
    required this.edge,
    required this.compact,
    required this.onPlay,
  });

  final List<Resume> resume;
  final List<TitleSummary> titles;
  final double edge;

  /// Handy: Bild oben, Text darunter
  final bool compact;
  final Future<void> Function(int titleId, {int? fileId}) onPlay;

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
                l.episodeLabel(r.season ?? 0, episode),
              if (r.minutesLeft case final minutes?)
                l.timeLeft(runtimeText(context, minutes)),
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: skin.muted),
          );
          return Semantics(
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
        color: const Color(0xFF2A140E),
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
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      stops: const [0, .45, .75],
                      colors: [
                        skin.background.withValues(alpha: .92),
                        skin.background.withValues(alpha: .55),
                        skin.background.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 32,
                  bottom: 30,
                  width: 380,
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
                            icon: title.watchlist ? Icons.bookmark : Icons.add,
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
