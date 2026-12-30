import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'home_sections.dart' show ContinuePage, HomeRows, ResumeRow;

/// Schwebende Leiste unten auf dem Handy. Der gewählte Reiter trägt seinen Namen, die
/// anderen sind Symbole.
class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.selected, required this.onSelect});

  /// 0 Für dich, 1 Filme, 2 Serien, 3 Musik
  final int selected;

  /// Die Suche ist kein Reiter: Wer sie antippt, bekommt [search] gemeldet
  static const search = 4;
  final ValueChanged<int> onSelect;

  static const height = 64.0;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final items = [
      (l.navForYou, Icons.home_outlined, true),
      (l.kindMovies, Icons.movie_outlined, true),
      (l.kindShows, Icons.tv, true),
      (l.navMusic, Icons.music_note_outlined, true),
      (l.navSearch, Icons.search, true),
    ];
    return DecoratedBox(
      decoration: const ShapeDecoration(
        shape: StadiumBorder(),
        shadows: [
          BoxShadow(
            color: Color(0x59000000),
            blurRadius: 30,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            color: skin.panel.withValues(alpha: .84),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final (i, (label, icon, works)) in items.indexed)
                  if (i == selected)
                    Semantics(
                      selected: true,
                      button: true,
                      child: Container(
                        height: 52,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: ShapeDecoration(
                          color: skin.text,
                          shape: const StadiumBorder(),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, size: 19, color: skin.background),
                            const SizedBox(width: 7),
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: skin.background,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (works)
                    Semantics(
                      button: true,
                      label: label,
                      child: InkWell(
                        onTap: () => onSelect(i),
                        customBorder: const StadiumBorder(),
                        child: SizedBox(
                          width: 50,
                          height: 52,
                          child: Icon(icon, size: 22, color: skin.muted),
                        ),
                      ),
                    )
                  else
                    NotYet(
                      child: SizedBox(
                        width: 50,
                        height: 52,
                        child: Icon(icon, size: 22, color: skin.muted),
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

/// Reiter „Für dich“ auf dem Handy: große Karten zum Wischen, darunter „Weiterschauen“.
class PhoneForYou extends StatefulWidget {
  const PhoneForYou({
    super.key,
    required this.titles,
    required this.firstId,
    required this.onOpen,
    required this.resume,
    required this.onPlay,
    required this.onWatchlist,
  });

  final List<Resume> resume;
  final Future<void> Function(int titleId, {int? fileId}) onPlay;
  final ValueChanged<TitleSummary> onWatchlist;

  final List<TitleSummary> titles;

  /// Der Titel des Tages steht vorn
  final int? firstId;
  final ValueChanged<TitleSummary> onOpen;

  @override
  State<PhoneForYou> createState() => _PhoneForYouState();
}

class _PhoneForYouState extends State<PhoneForYou> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    // Fünf Karten wie im Entwurf: Titel mit Hintergrundbild, der des Tages zuerst
    final withBackdrop = widget.titles.where((t) => t.hasBackdrop).toList();
    final pool = withBackdrop.isEmpty ? widget.titles : withBackdrop;
    final start = pool
        .indexWhere((t) => t.id == widget.firstId)
        .clamp(0, 1 << 30);
    final stage = [
      for (var i = 0; i < pool.length && i < 5; i++)
        pool[(start + i) % pool.length],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (stage.isNotEmpty) ...[
          SizedBox(
            height: 396,
            child: PageView(
              controller: _pages,
              onPageChanged: (page) => setState(() => _page = page),
              children: [
                for (final title in stage)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _StageCard(
                      title,
                      onOpen: () => widget.onOpen(title),
                      onPlay: () => widget.onPlay(title.id),
                      onWatchlist: () => widget.onWatchlist(title),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < stage.length; i++)
                  Container(
                    width: i == _page ? 18 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: ShapeDecoration(
                      color: skin.text.withValues(alpha: i == _page ? 1 : .3),
                      shape: const StadiumBorder(),
                    ),
                  ),
              ],
            ),
          ),
        ],
        HomeRows(
          titles: widget.titles,
          edge: 20,
          top: 24,
          compact: true,
          onOpen: widget.onOpen,
          onPlay: widget.onPlay,
          // „Weiterschauen“ erscheint, sobald etwas angefangen ist
          continueRow: widget.resume.isEmpty
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Expanded(
                            child: Text(
                              l.continueWatching,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ContinuePage(
                                  resume: widget.resume,
                                  titles: widget.titles,
                                  onPlay: widget.onPlay,
                                ),
                              ),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: skin.accent,
                              textStyle: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            child: Text(l.filterAll),
                          ),
                        ],
                      ),
                    ),
                    ResumeRow(
                      resume: widget.resume,
                      titles: widget.titles,
                      edge: 20,
                      compact: true,
                      onPlay: widget.onPlay,
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Eine Karte der Bühne: Hintergrundbild, Marke, Titel, Angaben, Abspielen.
class _StageCard extends StatelessWidget {
  const _StageCard(
    this.title, {
    required this.onOpen,
    required this.onPlay,
    required this.onWatchlist,
  });

  final TitleSummary title;
  final VoidCallback onOpen;
  final VoidCallback onPlay;
  final VoidCallback onWatchlist;

  /// So lange gilt ein Titel als neu
  static const _newFor = Duration(days: 14);

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final bg = skin.background;
    final kind = title.isShow ? l.kindShows : l.kindMovies;
    final isNew =
        title.addedAt >=
        DateTime.now().subtract(_newFor).millisecondsSinceEpoch ~/ 1000;
    final facts = [
      ?title.genres.firstOrNull,
      ?title.year?.toString(),
      if (title.runtimeMin case final minutes?) runtimeText(context, minutes),
    ].join(' · ');
    return Semantics(
      button: true,
      label: title.title,
      child: Material(
        color: skin.panel,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Ohne Hintergrundbild das Plakat; den Namen trägt die Karte ohnehin
              if (title.hasBackdrop)
                ApiImage(title.backdropPath)
              else if (title.hasPoster)
                ApiImage(title.posterPath),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [.3, .58, 1],
                    colors: [
                      bg.withValues(alpha: 0),
                      bg.withValues(alpha: .55),
                      bg.withValues(alpha: .94),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 16,
                top: 16,
                child: Container(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: ShapeDecoration(
                    color: bg.withValues(alpha: .6),
                    shape: const StadiumBorder(),
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      isNew ? l.newIn(kind) : kind,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.2,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text.rich(
                      TextSpan(
                        text: facts,
                        children: [
                          if (title.quality case final quality?)
                            TextSpan(
                              text: facts.isEmpty ? quality : ' · $quality',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: skin.body),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: PlayButton(
                            height: 50,
                            expand: true,
                            onTap: onPlay,
                          ),
                        ),
                        const SizedBox(width: 10),
                        GhostCircle(
                          icon: title.watchlist ? Icons.bookmark : Icons.add,
                          label: title.watchlist
                              ? l.watchlistRemove
                              : l.watchlistAdd,
                          size: 50,
                          active: title.watchlist,
                          onTap: onWatchlist,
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
    );
  }
}
