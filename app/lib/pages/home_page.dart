import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../core/library_query.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/music.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import '../widgets/profile_menu.dart';
import 'home_phone.dart';
import 'downloads_page.dart';
import '../core/downloads.dart';
import 'settings_home.dart' show HomeBackdrop;
import 'home_sections.dart';
import 'library_view.dart';
import 'music_page.dart';
import 'play_actions.dart';
import 'search_page.dart';
import 'settings_page.dart';
import 'title_page.dart';

/// Startseite nach dem Entwurf „Ambient“: Leiste mit Reitern, „Heute für dich“, darunter
/// die Reihen. Die Reiter Filme und Serien zeigen die Titel dieser Art. Auf dem Handy
/// liegen die Reiter in einer Leiste unten.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

typedef _Content = ({
  List<Library> libraries,
  List<TitleSummary> titles,
  TitleDetail? hero,
  List<Resume> resume,
});

class _HomePageState extends State<HomePage> {
  late Future<_Content> _content = _load();

  /// Breite der Reiter oben, gemessen nach dem Zeichnen: Danach richtet sich, ob daneben
  /// das breite Suchfeld passt
  final _tabsKey = GlobalKey();
  double? _tabsWidth;

  void _measureTabs() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final width = _tabsKey.currentContext?.size?.width;
    if (mounted && width != null && width != _tabsWidth) {
      setState(() => _tabsWidth = width);
    }
  });

  static const _watchlist = 4;

  /// Reiter „Downloads“: kein eigener Inhalt, er öffnet die Seite
  static const _downloads = 5;

  static const _music = 3;

  /// 0 Für dich, 1 Filme, 2 Serien, 3 Musik, 4 Merkliste
  int _tab = 0;

  /// Die Titel der Bibliothek, sobald sie geladen sind: für die Suche
  List<TitleSummary> _known = const [];

  /// Filter und Sortierung, je Reiter eigene; Filme und Serien beginnen mit A–Z
  final _queries = {
    1: LibraryQuery(sort: LibrarySort.title),
    2: LibraryQuery(sort: LibrarySort.title),
    _watchlist: LibraryQuery(),
  };
  final _scroll = ScrollController();
  final _libraryHeader = GlobalKey();

  /// Buchstabenleiste der Alben, solange Musik › Alben offen ist
  final _albumLetters = ValueNotifier<LetterJump?>(null);

  @override
  void initState() {
    super.initState();
    for (final query in _queries.values) {
      query.addListener(_queryChanged);
    }
    // Hat das Konto „Auf allen Geräten gleich“ an, gelten seine Einstellungen auch hier
    context.app.settings.attach(context.app.session.api);
  }

  @override
  void dispose() {
    for (final query in _queries.values) {
      query.dispose();
    }
    _scroll.dispose();
    _albumLetters.dispose();
    super.dispose();
  }

  void _queryChanged() => setState(() {});

  /// Springt zum ersten Titel mit diesem Buchstaben. Dafür gilt die Reihenfolge A–Z.
  void _jumpToLetter(
    String letter,
    List<TitleSummary> shown,
    double gridWidth,
  ) {
    final query = _queries[_tab]!;
    if (query.sort != LibrarySort.title) {
      query.sort = LibrarySort.title;
      shown = query.apply(shown);
    }
    final index = shown.indexWhere((t) => LibraryQuery.letterOf(t) == letter);
    final header = _libraryHeader.currentContext?.findRenderObject();
    if (index < 0 || header is! RenderBox) return;
    final grid = libraryGrid(
      gridWidth,
      phone: Layout.of(context) == Layout.phone,
    );
    // Das Raster beginnt unter dem Kopf mit den Filtern
    final gridTop =
        RenderAbstractViewport.of(header).getOffsetToReveal(header, 0).offset +
        header.size.height;
    final row = index ~/ grid.columns;
    _scroll.animateTo(
      (gridTop + row * (grid.rowExtent + grid.mainGap)).clamp(
        0,
        _scroll.position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Future<_Content> _load() async {
    final api = context.app.session.api;
    final (libraryList, titleList, resumeList) = await (
      api.get<List<dynamic>>('/libraries'),
      api.get<List<dynamic>>('/titles'),
      api.get<List<dynamic>>('/continue'),
    ).wait;
    final titles = [
      for (final t in titleList) TitleSummary.fromJson(t as Json),
    ];
    // Der große Titel wechselt jeden Tag; er braucht ein Hintergrundbild
    final withBackdrop = titles.where((t) => t.hasBackdrop).toList();
    final day = DateTime.now().difference(DateTime(2026)).inDays;
    final hero = withBackdrop.isEmpty
        ? null
        : TitleDetail.fromJson(
            await api.get<Json>(
              '/titles/${withBackdrop[day % withBackdrop.length].id}',
            ),
          );
    _known = titles;
    return (
      libraries: [for (final l in libraryList) Library.fromJson(l as Json)],
      titles: titles,
      hero: hero,
      resume: [for (final r in resumeList) Resume.fromJson(r as Json)],
    );
  }

  Future<void> _play(int titleId, {int? fileId}) async {
    await playTitle(context, titleId, fileId: fileId);
    if (mounted) await _refreshTitle(titleId);
  }

  Future<void> _toggleWatchlist(TitleSummary title) async {
    await putTitleState(context, title.id, 'watchlist', {
      'on': !title.watchlist,
    });
    if (mounted) await _refreshTitle(title.id);
  }

  /// Nach Abspielen, Merkliste oder Filmseite hat sich nur dieser Titel geändert: ihn und
  /// „Weiterschauen“ neu holen statt der ganzen Liste. Klappt das nicht, alles neu laden.
  Future<void> _refreshTitle(int id) async {
    final api = context.app.session.api;
    try {
      final current = await _content;
      final (one, resumeList) = await (
        api.get<Json>('/titles/$id'),
        api.get<List<dynamic>>('/continue'),
      ).wait;
      final fresh = TitleDetail.fromJson(one);
      final titles = [for (final t in current.titles) t.id == id ? fresh : t];
      _known = titles;
      if (!mounted) return;
      setState(() {
        _content = Future.value((
          libraries: current.libraries,
          titles: titles,
          hero: current.hero?.id == id ? fresh : current.hero,
          resume: [for (final r in resumeList) Resume.fromJson(r as Json)],
        ));
      });
    } on Object {
      if (mounted) await _reload();
    }
  }

  Future<void> _reload() async {
    final next = _load();
    // Mit Rumpf: Ein Pfeil gäbe den Wert der Zuweisung zurück, und das ist hier ein Future
    setState(() {
      _content = next;
    });
    await next.then<void>((_) {}, onError: (_) {});
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    // In den Bibliotheken kann sich alles geändert haben
    if (mounted) await _reload();
  }

  Future<void> _openTitle(TitleSummary title, List<TitleSummary> all) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TitlePage(title.id, library: all),
      ),
    );
    if (mounted) await _refreshTitle(title.id);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final session = context.app.session;
    final user = session.user!;
    final width = MediaQuery.sizeOf(context).width;
    final layout = Layout.of(context);
    final phone = layout == Layout.phone;
    final edge = layout.edge;
    void select(int tab) {
      setState(() => _tab = tab);
      // Jeder Reiter beginnt oben
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }

    // Vor dem sicheren Bereich gemessen: Darin wäre der Rand schon abgezogen
    final navBottom = (26 - MediaQuery.paddingOf(context).bottom).clamp(
      10.0,
      26.0,
    );
    final profile = ProfileMenu(
      size: phone ? 40 : 46,
      user: user,
      entries: [
        // Auf dem Handy hat die Merkliste keinen Platz in der Leiste unten
        if (phone)
          ProfileEntry(
            Icons.bookmark_border,
            l.navWatchlist,
            () => select(_watchlist),
          ),
        if (phone && Downloads.instance.supported)
          ProfileEntry(
            Icons.download_outlined,
            l.downloads,
            () => _open(const DownloadsPage()),
          ),
        ProfileEntry(
          Icons.settings_outlined,
          l.settings,
          () => _open(const SettingsPage()),
        ),
        if (user.isAdmin) ...[
          ProfileEntry(
            Icons.video_library_outlined,
            l.menuLibraries,
            () => _open(const SettingsAreaPage(SettingsArea.libraries)),
          ),
          ProfileEntry(
            Icons.fact_check_outlined,
            l.reviewTitle,
            () => _open(const SettingsAreaPage(SettingsArea.review)),
            badge: () => reviewCount(context),
          ),
          ProfileEntry(
            Icons.login,
            l.loginSettingsTitle,
            () => _open(const SettingsAreaPage(SettingsArea.loginPage)),
          ),
        ],
        ProfileEntry(Icons.logout, l.logout, () {
          ApiImage.clear();
          context.app.settings.detach();
          MusicPlayer.instance.stop();
          session.logout();
        }, danger: true),
      ],
    );
    final tabs = PillTabs(
      key: _tabsKey,
      labels: [
        l.navForYou,
        l.kindMovies,
        l.kindShows,
        l.navMusic,
        l.navWatchlist,
        // Nur in den Apps: öffnet die Downloads als eigene Seite
        if (Downloads.instance.supported) l.downloads,
      ],
      selected: _tab,
      onSelect: (i) =>
          i == _downloads ? _open(const DownloadsPage()) : select(i),
    );
    // Breit läuft der Inhalt bis zum unteren Rand und hinter der schwebenden Musikleiste
    // weiter; am Handy sitzt die eigene Leiste über ihr
    final under = phone ? 0.0 : MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: GlowBackground(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Eigener Hintergrund nach der Einstellung, hinter allem
            FutureBuilder(
              future: _content,
              builder: (context, snapshot) => ListenableBuilder(
                listenable: context.app.settings,
                builder: (context, _) => switch (snapshot.data) {
                  final content? => HomeBackdrop(
                    titles: content.titles,
                    titleId:
                        content.resume.firstOrNull?.titleId ?? content.hero?.id,
                  ),
                  null => const SizedBox.shrink(),
                },
              ),
            ),
            SafeArea(
              bottom: phone,
              child: RefreshIndicator(
                onRefresh: _reload,
                child: FutureBuilder(
                  future: _content,
                  builder: (context, snapshot) {
                    final content = snapshot.data;
                    final query = _queries[_tab];
                    // Platz rechts neben dem Raster für die Buchstabenleiste
                    final gutter = query == null
                        ? 0.0
                        : letterGutter(phone: phone);
                    final gridWidth = width - 2 * edge - gutter;
                    final ofKind = content == null || query == null
                        ? const <TitleSummary>[]
                        : content.titles
                              .where(
                                (t) => _tab == _watchlist
                                    ? t.watchlist
                                    : t.isShow == (_tab == 2),
                              )
                              .toList();
                    final heading = switch (_tab) {
                      1 => l.kindMovies,
                      2 => l.kindShows,
                      _watchlist => l.navWatchlist,
                      _music => l.navMusic,
                      _ => l.navForYou,
                    };
                    final shown =
                        query?.apply(ofKind) ?? const <TitleSummary>[];
                    final grid = libraryGrid(gridWidth, phone: phone);
                    // Bibliothek mit eigenem Kopf: sonst trägt das Handy Reitername und Konto
                    final library =
                        query != null &&
                        content != null &&
                        content.libraries.isNotEmpty;
                    Widget box(Widget child) =>
                        SliverToBoxAdapter(child: child);
                    Widget letterBar(
                      List<String> letters,
                      ValueChanged<String> onLetter,
                    ) => Positioned(
                      right: phone ? 6 : edge - 4,
                      top: 0,
                      bottom: phone ? 100 : 0,
                      child: Center(
                        child: SingleChildScrollView(
                          child: LetterBar(
                            compact: phone,
                            letters: letters,
                            onLetter: onLetter,
                          ),
                        ),
                      ),
                    );
                    return Stack(
                      children: [
                        CustomScrollView(
                          controller: _scroll,
                          // Vorladen: Kacheln etwa zwei Reihen unterhalb des Bildschirms
                          // entstehen schon, ihre Plakate laden vorab
                          cacheExtent: 800,
                          slivers: [
                            if (!phone)
                              box(
                                SizedBox(
                                  height: 92,
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: edge,
                                    ),
                                    child: Row(
                                      children: [
                                        const BrandLogo(height: 48),
                                        SizedBox(
                                          width: layout == Layout.wide
                                              ? 52
                                              : 24,
                                        ),
                                        // Passt das Suchfeld nicht neben die Reiter (iPad hochkant),
                                        // wird es zum Knopf; die Reiter bleiben ganz sichtbar
                                        Expanded(
                                          child: LayoutBuilder(
                                            builder: (context, box) {
                                              _measureTabs();
                                              final field =
                                                  layout == Layout.wide &&
                                                  box.maxWidth -
                                                          (_tabsWidth ?? 0) -
                                                          16 >=
                                                      _SearchField.width + 28;
                                              return Row(
                                                children: [
                                                  // Notfalls lassen sich die Reiter schieben
                                                  Expanded(
                                                    child: Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child:
                                                          SingleChildScrollView(
                                                            scrollDirection:
                                                                Axis.horizontal,
                                                            child: tabs,
                                                          ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 16),
                                                  if (field) ...[
                                                    // Das Feld öffnet die Suche; getippt
                                                    // wird dort
                                                    Semantics(
                                                      button: true,
                                                      label: l.navSearch,
                                                      excludeSemantics: true,
                                                      child: GestureDetector(
                                                        onTap: () => openSearch(
                                                          context,
                                                          _known,
                                                        ),
                                                        child: AbsorbPointer(
                                                          child: _SearchField(
                                                            hint: l.searchHint,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 28),
                                                  ] else ...[
                                                    GhostCircle(
                                                      icon: Icons.search,
                                                      label: l.navSearch,
                                                      size: 46,
                                                      onTap: () => openSearch(
                                                        context,
                                                        _known,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 12),
                                                  ],
                                                ],
                                              );
                                            },
                                          ),
                                        ),
                                        profile,
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            else if (!library)
                              box(
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    edge,
                                    14,
                                    edge,
                                    14,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          heading,
                                          style: const TextStyle(
                                            fontSize: 26,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -.5,
                                          ),
                                        ),
                                      ),
                                      profile,
                                    ],
                                  ),
                                ),
                              ),
                            if (snapshot.hasError)
                              box(_Message(errorText(context, snapshot.error!)))
                            else if (content == null)
                              box(
                                const Padding(
                                  padding: EdgeInsets.all(48),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                              )
                            else if (content.libraries.isEmpty)
                              box(
                                _Message(
                                  user.isAdmin
                                      ? l.homeNoLibrariesAdmin
                                      : l.homeNoLibrariesUser,
                                  action: user.isAdmin
                                      ? FilledButton(
                                          onPressed: () => _open(
                                            const SettingsAreaPage(
                                              SettingsArea.libraries,
                                            ),
                                          ),
                                          child: Text(l.libraryAdd),
                                        )
                                      : null,
                                ),
                              )
                            else if (_tab == _music)
                              MusicView(edge: edge, letters: _albumLetters)
                            else if (query == null)
                              box(
                                phone
                                    ? PhoneForYou(
                                        titles: content.titles,
                                        firstId: content.hero?.id,
                                        resume: content.resume,
                                        onPlay: _play,
                                        onWatchlist: _toggleWatchlist,
                                        onOpen: (t) =>
                                            _openTitle(t, content.titles),
                                      )
                                    : ForYou(
                                        hero: content.hero,
                                        titles: content.titles,
                                        resume: content.resume,
                                        onPlay: _play,
                                        onWatchlist: _toggleWatchlist,
                                        edge: edge,
                                        onOpen: (t) =>
                                            _openTitle(t, content.titles),
                                      ),
                              )
                            else ...[
                              box(
                                Padding(
                                  key: _libraryHeader,
                                  padding: EdgeInsets.only(
                                    top: phone ? 14 : 8,
                                    bottom: phone ? 14 : 18,
                                  ),
                                  child: LibraryHeader(
                                    heading: heading,
                                    query: query,
                                    titles: ofKind,
                                    count: switch (_tab) {
                                      1 => l.countMovies(shown.length),
                                      2 => l.countShows(shown.length),
                                      _ => l.countTitles(shown.length),
                                    },
                                    layout: layout,
                                    onSearch: () => openSearch(context, _known),
                                  ),
                                ),
                              ),
                              if (shown.isEmpty)
                                box(
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: edge,
                                      vertical: 24,
                                    ),
                                    child: Text(
                                      ofKind.isNotEmpty
                                          ? l.libraryNoMatch
                                          : _tab == _watchlist
                                          ? l.watchlistEmpty
                                          : l.homeLibraryEmpty,
                                      style: TextStyle(color: skin.muted),
                                    ),
                                  ),
                                )
                              else
                                SliverPadding(
                                  padding: EdgeInsets.only(
                                    left: edge,
                                    right: edge + gutter,
                                  ),
                                  sliver: LibraryGrid(
                                    titles: shown,
                                    grid: grid,
                                    compact: phone,
                                    onOpen: (t) =>
                                        _openTitle(t, content.titles),
                                  ),
                                ),
                            ],
                            // Auf dem Handy endet der Inhalt über der schwebenden Leiste
                            box(SizedBox(height: phone ? 116 : 48 + under)),
                          ],
                        ),
                        // Bleibt beim Blättern stehen, sonst wäre sie nach der ersten Reihe weg
                        if (shown.isNotEmpty)
                          letterBar(
                            {
                              for (final t in shown) LibraryQuery.letterOf(t),
                            }.toList()..sort(),
                            (letter) => _jumpToLetter(letter, shown, gridWidth),
                          ),
                        // Musik › Alben meldet ihre Buchstaben selbst
                        if (_tab == _music)
                          ValueListenableBuilder(
                            valueListenable: _albumLetters,
                            builder: (context, bar, _) => bar == null
                                ? const SizedBox.shrink()
                                : letterBar(bar.letters, bar.jump),
                          ),
                        if (phone)
                          Positioned(
                            left: 14,
                            right: 14,
                            // Im Entwurf 26 über dem Rand; ein Teil davon ist schon der
                            // Bereich der Wischgeste
                            bottom: navBottom,
                            child: BottomNav(
                              // Die Merkliste hat unten keinen Reiter
                              selected: _tab > _music ? -1 : _tab,
                              onSelect: (i) => i == BottomNav.search
                                  ? openSearch(context, _known)
                                  : select(i),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.hint});

  static const width = 300.0;

  final String hint;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      width: width,
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: ShapeDecoration(
        color: skin.text.withValues(alpha: .07),
        shape: const StadiumBorder(),
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 18, color: skin.muted),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              hint,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 15, color: skin.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(28, 56, 28, 20),
    child: Column(
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, height: 1.5, color: context.skin.body),
        ),
        if (action != null) ...[const SizedBox(height: 20), action!],
      ],
    ),
  );
}
