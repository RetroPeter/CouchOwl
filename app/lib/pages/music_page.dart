import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/music.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import 'album_page.dart';
import 'now_playing.dart';

/// Der Reiter „Musik“ nach dem Entwurf: links, was gerade läuft, rechts die Sammlung
/// und die Warteschlange. Schmal stehen die Teile untereinander.
class MusicView extends StatefulWidget {
  const MusicView({super.key, required this.edge});

  final double edge;

  @override
  State<MusicView> createState() => _MusicViewState();
}

class _MusicViewState extends State<MusicView> {
  late final Future<List<Album>> _albums = context.app.session.api
      .get<List<dynamic>>('/music/albums')
      .then((list) => [for (final a in list) Album.fromJson(a as Json)]);

  /// 0 Entdecken, 1 Alben, 2 Künstler
  int _tab = 0;
  String? _artist;

  void _open(Album album) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => AlbumPage(albumId: album.id)));

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final layout = Layout.of(context);
    final edge = widget.edge;
    return FutureBuilder(
      future: _albums,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: EdgeInsets.all(edge),
            child: Text(errorText(context, snapshot.error!)),
          );
        }
        final albums = snapshot.data;
        if (albums == null) {
          return const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final newest = [...albums]
          ..sort((a, b) => b.addedAt.compareTo(a.addedAt));
        final artists = <String, int>{};
        for (final album in albums) {
          artists[album.artist] = (artists[album.artist] ?? 0) + 1;
        }
        final shown = _artist == null
            ? albums
            : albums.where((a) => a.artist == _artist).toList();
        final tabs = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (i, label) in [
                l.musicDiscover,
                l.musicAlbums,
                l.musicArtists,
              ].indexed)
                TextButton(
                  onPressed: () => setState(() {
                    _tab = i;
                    if (i != 1) _artist = null;
                  }),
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
              // Listen zum Selbstanlegen kommen später
              NotYet(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    l.musicPlaylists,
                    style: TextStyle(fontSize: 14, color: skin.muted),
                  ),
                ),
              ),
            ],
          ),
        );
        final Widget body;
        if (albums.isEmpty) {
          body = Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(l.musicEmpty, style: TextStyle(color: skin.muted)),
          );
        } else if (_tab == 1) {
          body = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_artist case final artist?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InputChip(
                    label: Text(artist),
                    onDeleted: () => setState(() => _artist = null),
                  ),
                ),
              _AlbumGrid(shown, onOpen: _open),
            ],
          );
        } else if (_tab == 2) {
          final names = artists.keys.toList()
            ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
          body = Column(
            children: [
              for (final name in names)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(l.musicAlbumCount(artists[name]!)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() {
                    _artist = name;
                    _tab = 1;
                  }),
                ),
            ],
          );
        } else {
          final discover = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RowHeading(l.musicMixes),
              const SizedBox(height: 14),
              // Mischungen brauchen erst eine Hörgeschichte
              NotYet(
                child: Row(
                  children: [
                    for (var i = 0; i < (layout == Layout.phone ? 2 : 4); i++)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: i == 0 ? 0 : 16),
                          child: const Blank(width: 400, height: 150),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              RowHeading(
                l.musicNew,
                trailing: TextButton(
                  onPressed: () => setState(() => _tab = 1),
                  child: Text(l.musicAllAlbums),
                ),
              ),
              const SizedBox(height: 14),
              _AlbumGrid(
                newest.take(layout == Layout.phone ? 4 : 6).toList(),
                onOpen: _open,
              ),
              const SizedBox(height: 28),
              const _UpNext(),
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
        return Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: EdgeInsets.fromLTRB(edge, 8, edge, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [tabs, const SizedBox(height: 12), body],
            ),
          ),
        );
      },
    );
  }
}

class _AlbumGrid extends StatelessWidget {
  const _AlbumGrid(this.albums, {required this.onOpen});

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
class _UpNext extends StatelessWidget {
  const _UpNext();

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
            RowHeading(context.l.statusNext),
            const SizedBox(height: 10),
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
