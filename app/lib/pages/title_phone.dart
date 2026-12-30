import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/playback.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'person_panel.dart';
import 'play_actions.dart';
import 'title_page.dart';
import 'show_sections.dart';
import 'title_parts.dart';

/// Film oder Serie auf dem Handy nach der Canvas-Seite „Handy & iPad“: Hintergrundbild
/// oben, darunter Kopf, großer Abspielknopf und die Abschnitte untereinander.
class PhoneTitle extends StatelessWidget {
  const PhoneTitle(
    this.title, {
    super.key,
    required this.library,
    required this.actions,
  });

  final TitleDetail title;
  final List<TitleSummary> library;
  final TitleActions actions;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final bg = skin.background;
    final show = title.isShow;
    final file = mainFile(title);
    final media = file?.media;
    final rating = title.rating?.toStringAsFixed(1).replaceAll('.', ',');
    const side = EdgeInsets.symmetric(horizontal: 20);

    final name = Text(
      title.title,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: show ? 40 : 34,
        fontWeight: FontWeight.w800,
        letterSpacing: show ? -1.2 : -1,
        height: 1,
      ),
    );
    final facts = TextStyle(fontSize: 13, color: skin.body);

    return Stack(
      children: [
        // Farbschein hinter der Seite, etwa halb so stark wie auf der Startseite. Er
        // steht fest: In der Seite endete er mit einer Kante, wo der Inhalt aufhört.
        Positioned(
          left: -200,
          top: 200,
          width: 800,
          height: 600,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [
                  skin.glow.withValues(alpha: skin.glow.a * .47),
                  skin.glow.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: SingleChildScrollView(
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: 334,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (title.hasBackdrop)
                        ApiImage(
                          title.backdropPath,
                          fallback: ColoredBox(color: bg),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0, .3, .7, 1],
                            colors: [
                              bg.withValues(alpha: .25),
                              bg.withValues(alpha: 0),
                              bg.withValues(alpha: .6),
                              bg,
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const BackCircle(),
                            // Verwalter: abgleichen und bearbeiten; sonst der Platz
                            // für den Fernseher, der später kommt
                            if (context.app.session.user?.isAdmin ?? false)
                              TitleMenu(actions)
                            else
                              NotYet(
                                child: GhostCircle(
                                  icon: Icons.cast,
                                  label: l.castToTv,
                                  size: 46,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 90),
                      Padding(
                        padding: side,
                        child: show
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  name,
                                  const SizedBox(height: 10),
                                  Text.rich(
                                    TextSpan(
                                      text: [
                                        l.showSeasons(
                                          title.seasons
                                              .where((s) => s.number > 0)
                                              .length,
                                        ),
                                        ?title.year?.toString(),
                                      ].join(' · '),
                                      children: [
                                        if (rating != null) ...[
                                          const TextSpan(text: ' · '),
                                          TextSpan(
                                            text: rating,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: skin.text,
                                            ),
                                          ),
                                          TextSpan(text: ' ${l.ratingFromNfo}'),
                                        ],
                                      ],
                                    ),
                                    style: facts,
                                  ),
                                ],
                              )
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (title.hasPoster) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: SizedBox(
                                        width: 104,
                                        height: 156,
                                        child: ApiImage(title.posterPath),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        name,
                                        const SizedBox(height: 8),
                                        Text(
                                          [
                                            ?title.genres.firstOrNull,
                                            ?title.year?.toString(),
                                            if (title.runtimeMin
                                                case final minutes?)
                                              runtimeText(context, minutes),
                                          ].join(' · '),
                                          style: facts,
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 5,
                                          runSpacing: 5,
                                          children: [
                                            if (title.age case final age?)
                                              Tag(l.ageRating(age)),
                                            for (final tag in [
                                              ?media?.resolution,
                                              ?media?.hdr,
                                              ?media?.channels,
                                            ])
                                              Tag(tag),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        TitleRatings(title),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 24),
                      Padding(
                        padding: side,
                        child: Row(
                          children: [
                            Expanded(
                              child: PlayButton(
                                height: 52,
                                expand: true,
                                label: playLabel(context, title),
                                onTap: () => actions.play(),
                              ),
                            ),
                            if (show) ...[
                              const SizedBox(width: 10),
                              GhostCircle(
                                icon: title.watchlist
                                    ? Icons.bookmark
                                    : Icons.add,
                                label: title.watchlist
                                    ? l.watchlistRemove
                                    : l.watchlistAdd,
                                size: 52,
                                active: title.watchlist,
                                onTap: () =>
                                    actions.setWatchlist(!title.watchlist),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (show && title.seasons.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: ShowSections(
                            title,
                            library: library,
                            actions: actions,
                            phone: true,
                          ),
                        )
                      else ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                          child: Row(
                            children: [
                              Expanded(
                                child: actions.trailer == null
                                    ? NotYet(
                                        child: _Action(
                                          Icons.smart_display_outlined,
                                          l.trailer,
                                        ),
                                      )
                                    : _Action(
                                        Icons.smart_display_outlined,
                                        l.trailer,
                                        onTap: actions.trailer,
                                      ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _Action(
                                  title.watchlist ? Icons.bookmark : Icons.add,
                                  l.watchlistShort,
                                  active: title.watchlist,
                                  onTap: () =>
                                      actions.setWatchlist(!title.watchlist),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _Action(
                                  Icons.check,
                                  l.seenShort,
                                  active: title.seen,
                                  onTap: () => actions.setSeen(!title.seen),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child:
                                    context.app.session.user?.isAdmin ?? false
                                    ? _Action(
                                        Icons.edit_outlined,
                                        l.edit,
                                        onTap: actions.edit,
                                      )
                                    : NotYet(
                                        child: _Action(
                                          Icons.edit_outlined,
                                          l.edit,
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                        if (title.plot case final plot?)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                            child: Text(
                              plot,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.55,
                                color: skin.body,
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                          child: _PlaybackLine(title, choice: actions.choice),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                          child: Text(
                            l.tabCast,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        // Die Reihe läuft wie im Entwurf über den rechten Rand hinaus.
                        // Ohne Abgleich stehen leere Kreise an ihrem Platz.
                        if (title.cast.isNotEmpty)
                          PhoneCast(title, library: library)
                        else
                          NotYet(
                            child: SizedBox(
                              height: 74,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                physics: const NeverScrollableScrollPhysics(),
                                padding: side,
                                itemCount: 6,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (_, _) => const SizedBox(
                                  width: 64,
                                  child: Column(
                                    children: [
                                      Blank(
                                        width: 56,
                                        height: 56,
                                        circle: true,
                                      ),
                                      SizedBox(height: 8),
                                      Blank(width: 48, height: 9, radius: 5),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Padding(
                          padding: side,
                          child: SimilarRow(title, library: library),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                          child: DetailsCard(media, title: title),
                        ),
                      ],
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Einer der vier Knöpfe unter „Abspielen“: Symbol über Wort.
class _Action extends StatelessWidget {
  const _Action(this.icon, this.label, {this.onTap, this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Hell ausgefüllt: Der Zustand ist gesetzt
  final bool active;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final color = active ? skin.background : skin.text;
    return Material(
      color: active ? skin.text : skin.text.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 62,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(height: 5),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Zeile „Wiedergabe“: Fassung, Ton und Untertitel in einer Zeile. Ein Tipp öffnet die
/// Karte „Wiedergabe“ als Blatt, dort lässt sich alles wählen.
class _PlaybackLine extends StatelessWidget {
  const _PlaybackLine(this.title, {required this.choice});

  final TitleDetail title;
  final ValueNotifier<PlaybackChoice> choice;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return ValueListenableBuilder(
      valueListenable: choice,
      builder: (context, picked, _) {
        final file = chosenFile(title, picked);
        final media = file?.media;
        final audio = media?.audioLines ?? const <String>[];
        final subtitles = media?.subtitles ?? const <String>[];
        final value = [
          [?media?.resolution, ?media?.hdr].join(' '),
          if (picked.audio case final i? when i < audio.length)
            audio[i]
          else
            ?media?.mainAudio,
          if (picked.subtitle case final i? when i >= 0 && i < subtitles.length)
            subtitles[i]
          else
            l.subtitlesShort,
        ].where((part) => part.isNotEmpty).join(' · ');
        return Material(
          color: skin.text.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showModalBottomSheet<void>(
              context: context,
              backgroundColor: skin.panel,
              showDragHandle: true,
              isScrollControlled: true,
              builder: (_) => SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: PlaybackCard(title, choice: choice),
                ),
              ),
            ),
            child: Container(
              height: 58,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.playback.toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .9,
                            color: skin.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: skin.muted),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
