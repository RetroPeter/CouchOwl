import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../core/library_query.dart';
import '../core/models.dart';
import '../core/music.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import 'album_page.dart';
import 'artist_page.dart';
import 'library_view.dart' show GridSpec, letterGutter;
import 'music_mixes.dart';
import 'now_playing.dart';
import 'playlists_page.dart';

/// Der Reiter „Musik“ nach dem Entwurf: links, was gerade läuft, rechts die Sammlung
/// und die Warteschlange. Schmal stehen die Teile untereinander.
class MusicView extends StatefulWidget {
  const MusicView({super.key, required this.edge, required this.letters});

  final double edge;

  /// Hierhin meldet der Reiter „Alben“ seine Buchstaben; die Startseite zeigt die Leiste
  final ValueNotifier<LetterJump?> letters;

  @override
  State<MusicView> createState() => _MusicViewState();
}

class _MusicViewState extends State<MusicView> {
  late final Future<List<Album>> _albums = context.app.session.api
      .get<List<dynamic>>('/music/albums')
      .then((list) => [for (final a in list) Album.fromJson(a as Json)]);

  /// 0 Entdecken, 1 Alben, 2 Künstler
  int _tab = 0;

  /// Über dem Raster der Alben: Von hier aus rechnet der Sprung zu einem Buchstaben
  final _gridTop = GlobalKey();

  /// Breite des Rasters beim letzten Aufbau, für den Sprung
  double _gridWidth = 0;

  /// Alben nach Künstler A–Z, Umlaute beim Grundbuchstaben, Zeichen davor („#“)
  List<Album>? _sorted;

  /// Künstler mit Anzahl ihrer Alben, einmal berechnet
  List<(String, int)>? _artists;

  @override
  void dispose() {
    // Nach dem Bild: Die Startseite baut gerade selbst
    final letters = widget.letters;
    WidgetsBinding.instance.addPostFrameCallback((_) => letters.value = null);
    super.dispose();
  }

  List<Album> _byArtist(List<Album> albums) => _sorted ??= [...albums]
    ..sort((a, b) {
      final letter = LibraryQuery.letterFor(
        a.artist,
      ).compareTo(LibraryQuery.letterFor(b.artist));
      if (letter != 0) return letter;
      final artist = a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
      if (artist != 0) return artist;
      final year = (a.year ?? 0).compareTo(b.year ?? 0);
      return year != 0
          ? year
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  /// Meldet die Buchstaben (nur im Reiter „Alben“) nach dem Bild an die Startseite
  void _report(List<Album>? albums) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.letters.value = albums == null || albums.isEmpty
          ? null
          : (
              letters: {
                for (final a in albums) LibraryQuery.letterFor(a.artist),
              }.toList()..sort(),
              jump: (letter) => _jump(letter, albums),
            );
    });
  }

  /// Springt zum ersten Album, dessen Künstler mit dem Buchstaben beginnt
  void _jump(String letter, List<Album> albums) {
    final index = albums.indexWhere(
      (a) => LibraryQuery.letterFor(a.artist) == letter,
    );
    final top = _gridTop.currentContext?.findRenderObject();
    if (index < 0 || top is! RenderBox || _gridWidth <= 0) return;
    final grid = albumGrid(_gridWidth, MediaQuery.textScalerOf(context));
    final gridTop =
        RenderAbstractViewport.of(top).getOffsetToReveal(top, 0).offset +
        top.size.height;
    final position = Scrollable.of(context).position;
    position.animateTo(
      (gridTop + index ~/ grid.columns * (grid.rowExtent + grid.mainGap)).clamp(
        0,
        position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  void _open(Album album) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => AlbumPage(albumId: album.id)));

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final layout = Layout.of(context);
    final edge = widget.edge;
    Widget box(Widget child) => SliverToBoxAdapter(
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: edge),
          child: child,
        ),
      ),
    );
    return FutureBuilder(
      future: _albums,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return box(
            Padding(
              padding: EdgeInsets.symmetric(vertical: edge),
              child: Text(errorText(context, snapshot.error!)),
            ),
          );
        }
        final albums = snapshot.data;
        if (albums == null) {
          return box(
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        final newest = [...albums]
          ..sort((a, b) => b.addedAt.compareTo(a.addedAt));
        final tabs = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (i, label) in [
                l.musicDiscover,
                l.musicAlbums,
                l.musicArtists,
                l.musicPlaylists,
              ].indexed)
                TextButton(
                  onPressed: () => setState(() => _tab = i),
                  style: TextButton.styleFrom(
                    foregroundColor: _tab == i ? skin.text : skin.muted,
                    textStyle: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 14,
                      fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  child: Text(label),
                ),
            ],
          ),
        );
        final grid = _tab == 1 && albums.isNotEmpty;
        _report(grid ? _byArtist(albums) : null);
        final header = box(
          KeyedSubtree(
            key: _gridTop,
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 12),
              child: tabs,
            ),
          ),
        );
        if (grid) {
          final phone = layout == Layout.phone;
          return SliverMainAxisGroup(
            slivers: [
              header,
              SliverPadding(
                padding: EdgeInsets.only(
                  left: edge,
                  right: edge + letterGutter(phone: phone),
                ),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    _gridWidth = constraints.crossAxisExtent;
                    return AlbumSliverGrid(
                      _byArtist(albums),
                      grid: albumGrid(
                        _gridWidth,
                        MediaQuery.textScalerOf(context),
                      ),
                      onOpen: _open,
                    );
                  },
                ),
              ),
            ],
          );
        }
        // Künstler als Liste, die nur die sichtbaren Zeilen baut
        if (_tab == 2 && albums.isNotEmpty) {
          final artists = _artists ??= artistsOf(albums);
          return SliverMainAxisGroup(
            slivers: [
              header,
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: edge),
                sliver: SliverList.builder(
                  itemCount: artists.length,
                  itemBuilder: (context, i) {
                    final (name, count) = artists[i];
                    return Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(l.musicAlbumCount(count)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => openArtist(context, name),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        }
        final Widget body;
        if (albums.isEmpty) {
          body = Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(l.musicEmpty, style: TextStyle(color: skin.muted)),
          );
        } else if (_tab == 3) {
          body = const PlaylistsView();
        } else {
          final discover = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MusicMixes(),
              const SizedBox(height: 16),
              RowHeading(
                l.musicNew,
                trailing: TextButton(
                  onPressed: () => setState(() => _tab = 1),
                  child: Text(l.musicAllAlbums),
                ),
              ),
              const SizedBox(height: 14),
              AlbumGrid(
                newest.take(layout == Layout.phone ? 4 : 6).toList(),
                onOpen: _open,
              ),
              const SizedBox(height: 28),
              const UpNextList(),
            ],
          );
          body = layout == Layout.wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(width: 400, child: NowPlaying()),
                    const SizedBox(width: 36),
                    Expanded(child: discover),
                  ],
                )
              : discover;
        }
        return SliverMainAxisGroup(slivers: [header, box(body)]);
      },
    );
  }
}

/// Der Sprung zu einem Buchstaben: welche vorkommen und was ein Tipp tut
typedef LetterJump = ({List<String> letters, ValueChanged<String> jump});

/// Maße des Albenrasters: Spalten wie beim kleinen Raster, Zeile aus Cover und zwei
/// Textzeilen. Raster und Sprung rechnen damit gleich.
GridSpec albumGrid(double width, TextScaler text) {
  final columns = (width / 170).floor().clamp(2, 8);
  final cell = (width - 16 * (columns - 1)) / columns;
  return (
    columns: columns,
    rowExtent: cell + 8 + text.scale(14) * 1.6 + text.scale(13) * 1.6,
    crossGap: 16,
    mainGap: 20,
  );
}

/// Alle Alben als Raster, das nur die sichtbaren Kacheln baut
class AlbumSliverGrid extends StatelessWidget {
  const AlbumSliverGrid(
    this.albums, {
    super.key,
    required this.grid,
    required this.onOpen,
  });

  final List<Album> albums;
  final GridSpec grid;
  final ValueChanged<Album> onOpen;

  @override
  Widget build(BuildContext context) => SliverGrid.builder(
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: grid.columns,
      mainAxisSpacing: grid.mainGap,
      crossAxisSpacing: grid.crossGap,
      mainAxisExtent: grid.rowExtent,
    ),
    itemCount: albums.length,
    itemBuilder: (context, i) =>
        _AlbumTile(albums[i], onTap: () => onOpen(albums[i])),
  );
}

/// Alben als Raster, so breit wie der Platz
class AlbumGrid extends StatelessWidget {
  const AlbumGrid(this.albums, {super.key, required this.onOpen});

  final List<Album> albums;
  final ValueChanged<Album> onOpen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = (box.maxWidth / 170).floor().clamp(2, 8);
      final width = (box.maxWidth - 16 * (columns - 1)) / columns;
      return Wrap(
        spacing: 16,
        runSpacing: 20,
        children: [
          for (final album in albums)
            SizedBox(
              width: width,
              child: _AlbumTile(album, onTap: () => onOpen(album)),
            ),
        ],
      );
    },
  );
}

class _AlbumTile extends StatelessWidget {
  const _AlbumTile(this.album, {required this.onTap});

  final Album album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${album.name}, ${album.artist}',
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AlbumCover(album),
          const SizedBox(height: 8),
          Text(
            album.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          Text(
            album.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: context.skin.muted),
          ),
        ],
      ),
    ),
  );
}

/// „Als Nächstes“: die Warteschlange nach dem laufenden Stück.
class UpNextList extends StatelessWidget {
  const UpNextList({super.key, this.heading = true});

  /// Ohne Überschrift im Bereich neben dem Player, der sie schon als Knopf trägt
  final bool heading;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final player = MusicPlayer.instance;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final next = player.upNext;
        if (next.isEmpty) return const SizedBox.shrink();
        final offset = player.queue.length - next.length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (heading) ...[
              RowHeading(context.l.statusNext),
              const SizedBox(height: 10),
            ],
            for (final (i, item) in next.take(8).indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: skin.text.withValues(alpha: .04),
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => player.jumpTo(offset + i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: AlbumCover(item.album, radius: 8),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              item.track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              item.track.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14, color: skin.muted),
                            ),
                          ),
                          Text(
                            trackClock(item.track.durationS),
                            style: TextStyle(fontSize: 13, color: skin.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Reihe „Neu in der Sammlung“ auf der Startseite: die jüngsten Alben. Ohne Musik in der
/// Bibliothek bleibt die Reihe weg.
class HomeMusicRow extends StatefulWidget {
  const HomeMusicRow({super.key, required this.edge});

  final double edge;

  @override
  State<HomeMusicRow> createState() => _HomeMusicRowState();
}

class _HomeMusicRowState extends State<HomeMusicRow> {
  late final Future<List<Album>> _albums = context.app.session.api
      .get<List<dynamic>>('/music/albums')
      .then(
        (list) =>
            [for (final a in list) Album.fromJson(a as Json)]
              ..sort((a, b) => b.addedAt.compareTo(a.addedAt)),
      );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _albums,
    builder: (context, snapshot) {
      final albums = snapshot.data ?? const <Album>[];
      if (albums.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(widget.edge, 36, widget.edge, 14),
            child: RowHeading(context.l.musicNew),
          ),
          SizedBox(
            height: 226,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: widget.edge),
              itemCount: albums.length.clamp(0, 12),
              separatorBuilder: (_, _) => const SizedBox(width: 16),
              itemBuilder: (context, i) => SizedBox(
                width: 172,
                child: _AlbumTile(
                  albums[i],
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AlbumPage(albumId: albums[i].id),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
