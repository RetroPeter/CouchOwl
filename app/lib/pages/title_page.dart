import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/models.dart';
import '../core/playback.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import '../widgets/poster_beside.dart';
import '../widgets/side_column.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/title_logo.dart';
import 'edit_title_page.dart';
import 'home_sections.dart';
import 'match_page.dart';
import 'pictures_page.dart';
import 'play_actions.dart';
import 'player_page.dart';
import 'show_sections.dart';
import 'download_parts.dart';
import 'title_parts.dart';
import 'title_phone.dart';
import 'title_tabs.dart';
import 'trailer_sheet.dart';

/// Ein Film oder eine Serie nach dem Entwurf „Ambient“: großes Hintergrundbild, Plakat
/// und Kopf, darunter links die Reihen und rechts Wiedergabe und Details. Die Seite färbt
/// sich nach dem Plakat des Titels. Das Handy hat eine eigene Aufteilung.
class TitlePage extends StatefulWidget {
  const TitlePage(this.id, {super.key, this.library = const []});

  final int id;

  /// Alle Titel, aus denen „Ähnlich wie …“ entsteht
  final List<TitleSummary> library;

  @override
  State<TitlePage> createState() => _TitlePageState();
}

class _TitlePageState extends State<TitlePage> {
  late Future<TitleDetail> _title = _load();
  final _choice = ValueNotifier(const PlaybackChoice());

  @override
  void dispose() {
    _choice.dispose();
    super.dispose();
  }

  Future<TitleDetail> _load() => context.app.session.api
      .get<Json>('/titles/${widget.id}')
      .then(TitleDetail.fromJson);

  /// Lädt neu; bis die Antwort da ist, bleibt der bisherige Stand zu sehen.
  Future<void> _reload() async {
    if (!mounted) return;
    final next = _load();
    setState(() {
      _title = next;
    });
    await next.then<void>((_) {}, onError: (_) {});
  }

  TitleActions _actions(TitleDetail title) => TitleActions(
    choice: _choice,
    play: ({fileId, random = false, fromStart = false}) async {
      final request = requestFor(
        title,
        fileId: fileId,
        random: random,
        choice: _choice.value,
        startAt: fromStart ? Duration.zero : null,
      );
      if (request == null) return;
      await openPlayer(context, request);
      await _reload();
    },
    setSeen: (seen, {season, fileId}) async {
      await putTitleState(context, widget.id, 'seen', {
        'seen': seen,
        'season': ?season,
        'file': ?fileId,
      });
      await _reload();
    },
    setWatchlist: (on) async {
      await putTitleState(context, widget.id, 'watchlist', {'on': on});
      await _reload();
    },
    open: (request) async {
      await openPlayer(context, request);
      await _reload();
    },
    edit: () async {
      if (await openEditTitle(context, title)) await _reload();
    },
    match: () async {
      if (await openMatch(context, [widget.id])) await _reload();
    },
    pictures: () async {
      if (await openPictures(context, title)) await _reload();
    },
    // Lokaler Trailer vor dem aus dem Netz; was der Server nicht zulässt, gibt es nicht
    trailer: switch ((
      title.localTrailers
          ? title.extras.where((e) => e.isTrailer).firstOrNull
          : null,
      title.youtubeTrailers ? title.trailer : null,
    )) {
      (final local?, _) => () => openPlayer(
        context,
        extraRequest(title, local),
      ),
      (_, final url?) => switch (youtubeId(url)) {
        final id? => () => showYoutubeTrailer(context, title, id),
        // Kein YouTube: wie bisher außerhalb der App
        null => () => launchUrl(
          Uri.parse(url),
          mode: LaunchMode.externalApplication,
        ),
      },
      _ => null,
    },
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _title,
    builder: (context, snapshot) {
      final title = snapshot.data;
      return Tinted(
        // Bis der Titel geladen ist, gilt die Farbe aus der Liste: So springt sie nicht
        color:
            title?.color ??
            widget.library.where((t) => t.id == widget.id).firstOrNull?.color,
        child: Scaffold(
          body: title != null
              ? (Layout.of(context) == Layout.phone
                    ? PhoneTitle(
                        title,
                        library: widget.library,
                        actions: _actions(title),
                      )
                    : _Body(
                        title,
                        library: widget.library,
                        actions: _actions(title),
                      ))
              : SafeArea(
                  child: Stack(
                    children: [
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: BackCircle(),
                      ),
                      Center(
                        child: snapshot.hasError
                            ? Padding(
                                padding: const EdgeInsets.all(32),
                                child: Text(
                                  errorText(context, snapshot.error!),
                                  textAlign: TextAlign.center,
                                ),
                              )
                            : const CircularProgressIndicator(),
                      ),
                    ],
                  ),
                ),
        ),
      );
    },
  );
}

/// Die Datei, deren Technik die Seite zeigt: beim Film die erste Fassung, bei der Serie
/// die erste Folge.
MediaFile? mainFile(TitleDetail title) =>
    title.files.firstOrNull ??
    title.seasons.firstOrNull?.episodes.firstOrNull?.files.firstOrNull;

class _Body extends StatelessWidget {
  const _Body(this.title, {required this.library, required this.actions});

  final TitleDetail title;
  final List<TitleSummary> library;
  final TitleActions actions;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    // iPad hochkant; das Handy hat mit [PhoneTitle] eine eigene Seite
    final tablet = Layout.of(context) == Layout.tablet;
    // Serien haben einen eigenen Kopf (ohne Plakat) und statt der Reihen ihre Staffeln
    final show = title.isShow;
    const edge = 48.0;
    final bg = skin.background;
    final file = mainFile(title);
    final media = file?.media;

    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TitleName(
          title,
          maxHeight: tablet ? 120 : 150,
          maxWidth: tablet ? 440 : 560,
          text: Text(
            title.title,
            style: TextStyle(
              // Hochkant wie im Entwurf der Serienseite; ein Filmtitel hat dort neben dem
              // Plakat weniger Platz
              fontSize: tablet ? (show ? 72 : 56) : (show ? 80 : 72),
              fontWeight: FontWeight.w800,
              letterSpacing: tablet ? -2.5 : (show ? -3.6 : -2.9),
              height: show && !tablet ? .92 : .95,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              [
                if (show)
                  l.showSeasons(title.seasons.where((s) => s.number > 0).length)
                else
                  ?title.genres.firstOrNull,
                ?title.year?.toString(),
                if (title.runtimeMin case final minutes? when !show)
                  runtimeText(context, minutes),
              ].join(' · '),
              style: TextStyle(fontSize: 14, color: skin.body),
            ),
            if (title.age case final age?)
              Tag(l.ageRating(age), outlined: true),
            for (final tag in [
              ?media?.resolution,
              ?media?.hdr,
              ?media?.channels,
            ])
              Tag(tag),
          ],
        ),
        const SizedBox(height: 14),
        TitleRatings(title),
        if (title.plot case final plot?) ...[
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Text(
              plot,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, height: 1.55, color: skin.body),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            PlayButton(
              height: 52,
              label: playLabel(context, title),
              onTap: () => actions.play(),
            ),
            if (show)
              GhostPill(
                l.randomEpisode,
                onTap: () => actions.play(random: true),
              )
            else if (actions.trailer case final trailer?)
              GhostPill(l.trailer, onTap: trailer),
            GhostCircle(
              icon: title.watchlist ? Icons.bookmark : Icons.add,
              label: title.watchlist ? l.watchlistRemove : l.watchlistAdd,
              size: 52,
              iconSize: 26,
              active: title.watchlist,
              onTap: () => actions.setWatchlist(!title.watchlist),
            ),
            // Herunterladen: die vorgewählte Fassung, sonst die erste
            if (!show && canDownload(context))
              ValueListenableBuilder(
                valueListenable: actions.choice,
                builder: (context, choice, _) => switch (title.files
                    .where((f) => f.id == choice.fileId)
                    .followedBy(title.files)
                    .firstOrNull) {
                  final file? => DownloadCircle(title: title, file: file),
                  null => const SizedBox.shrink(),
                },
              ),
            if (!show) ...[
              GhostCircle(
                icon: Icons.check,
                label: title.seen ? l.markUnseen : l.markSeen,
                size: 52,
                iconSize: 26,
                active: title.seen,
                onTap: () => actions.setSeen(!title.seen),
              ),
            ],
            if (context.app.session.user?.isAdmin ?? false)
              GhostCircle(
                icon: Icons.edit_outlined,
                label: l.editMetadata,
                size: 52,
                iconSize: 26,
                onTap: actions.edit,
              ),
          ],
        ),
      ],
    );

    // Mit Hintergrundbild sitzt der Text auf Milchglas: lesbar auf jedem Bild, und das
    // Bild bleibt überall sichtbar
    final glass = title.hasBackdrop;
    final framed = !glass
        ? head
        : Align(
            alignment: Alignment.bottomLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Glass(child: head),
            ),
          );

    final rows = TitleTabs(title, library: library, actions: actions);

    final aside = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlaybackCard(title, choice: actions.choice),
        const SizedBox(height: 16),
        DetailsCard(media, title: title),
      ],
    );

    return SingleChildScrollView(
      child: Stack(
        children: [
          // Hintergrundbild oben, nach unten und links in die Grundfarbe auslaufend
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: tablet ? 620 : 644,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (title.hasBackdrop)
                  // Etwas kürzer als der Verlauf darüber, sonst bleibt am unteren Rand
                  // des Bilds ein feiner Strich stehen
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: ApiImage(
                      title.backdropPath,
                      fallback: ColoredBox(color: bg),
                    ),
                  ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, .22, .62, 1],
                      colors: [
                        bg.withValues(alpha: .55),
                        bg.withValues(alpha: .1),
                        bg.withValues(alpha: .55),
                        bg,
                      ],
                    ),
                  ),
                ),
                // Ohne Milchglas dunkelt ein Verlauf von links den Platz für den Text ab
                if (!glass)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: .625,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              bg.withValues(alpha: .85),
                              bg.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(edge, 24, edge, 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const BackCircle(),
                      const SizedBox(width: 14),
                      Text(
                        title.isShow ? l.kindShows : l.kindMovies,
                        style: TextStyle(fontSize: 14, color: skin.body),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text('/', style: TextStyle(color: skin.muted)),
                      ),
                      Expanded(
                        child: Text(
                          title.title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (context.app.session.user?.isAdmin ?? false)
                        TitleMenu(actions),
                    ],
                  ),
                  const SizedBox(height: 80),
                  if (title.hasPoster && title.showPoster)
                    PosterBeside(
                      poster: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: ApiImage(title.posterPath),
                      ),
                      box: framed,
                    )
                  else
                    framed,
                  const SizedBox(height: 60),
                  if (show && title.seasons.isNotEmpty)
                    ShowSections(title, library: library, actions: actions)
                  else if (tablet) ...[
                    // Hochkant ist neben den Reihen kein Platz für die Karten
                    rows,
                    const SizedBox(height: 28),
                    aside,
                  ] else
                    // Schauspieler-Kasten und „Ähnlich wie“ nehmen unterhalb der
                    // Spalte die volle Breite
                    SideColumn(
                      main: rows,
                      side: Padding(
                        padding: const EdgeInsets.only(top: 62),
                        child: aside,
                      ),
                      sideWidth: 380,
                      gap: 40,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reihe „Ähnlich wie …“: Titel derselben Art mit einem gemeinsamen Genre.
class SimilarRow extends StatelessWidget {
  const SimilarRow(this.title, {super.key, required this.library});

  final TitleDetail title;
  final List<TitleSummary> library;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final similar = library
        .where(
          (t) =>
              t.id != title.id &&
              t.isShow == title.isShow &&
              t.genres.any(title.genres.contains),
        )
        .take(8)
        .toList();
    if (similar.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RowHeading(context.l.similarTo(title.title)),
          const SizedBox(height: 14),
          SizedBox(
            height: 210,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: similar.length,
              separatorBuilder: (_, _) => const SizedBox(width: 16),
              itemBuilder: (context, i) => Semantics(
                button: true,
                label: similar[i].title,
                excludeSemantics: true,
                child: Material(
                  color: skin.panel,
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            TitlePage(similar[i].id, library: library),
                      ),
                    ),
                    child: SizedBox(
                      width: 140,
                      child: PosterOrName(similar[i]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Die Bewertungen je Quelle; ohne Abgleich die eine aus der NFO.
class TitleRatings extends StatelessWidget {
  const TitleRatings(this.title, {super.key});

  final TitleDetail title;

  @override
  Widget build(BuildContext context) {
    String number(double v, {bool whole = false}) => whole
        ? v.round().toString()
        : v.toStringAsFixed(1).replaceAll('.', ',');
    // In der Reihenfolge des Entwurfs; unbekannte Quellen am Ende
    const order = ['tmdb', 'imdb', 'rt', 'metacritic', 'tvdb'];
    int rank(String source) =>
        order.contains(source) ? order.indexOf(source) : order.length;
    final ratings = Map.fromEntries(
      title.ratings.entries.toList()
        ..sort((a, b) => rank(a.key).compareTo(rank(b.key))),
    );
    return Wrap(
      spacing: 20,
      runSpacing: 6,
      children: [
        if (ratings.isEmpty)
          Rating(
            title.rating == null ? null : number(title.rating!),
            context.l.ratingFromNfo,
          ),
        for (final e in ratings.entries)
          Rating(
            e.key == 'rt'
                ? '${number(e.value, whole: true)} %'
                : number(e.value, whole: e.key == 'metacritic'),
            sourceName(e.key),
          ),
      ],
    );
  }
}

/// Das Menü „⋯“ des Verwalters: abgleichen und bearbeiten.
class TitleMenu extends StatelessWidget {
  const TitleMenu(this.actions, {super.key, this.size = 46});

  final TitleActions actions;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return PopupMenuButton<VoidCallback>(
      tooltip: l.moreActions,
      onSelected: (run) => run(),
      color: skin.panel,
      itemBuilder: (_) => [
        PopupMenuItem(value: actions.match, child: Text(l.matchOnline)),
        PopupMenuItem(value: actions.edit, child: Text(l.editMetadata)),
        PopupMenuItem(value: actions.pictures, child: Text(l.picturesTitle)),
      ],
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: skin.background.withValues(alpha: .35),
          border: Border.all(color: skin.text.withValues(alpha: .25)),
        ),
        child: Icon(Icons.more_horiz, size: 20, color: skin.text),
      ),
    );
  }
}
