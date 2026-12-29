import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/music.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';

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
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const MiniPlayer(),
                    const SizedBox(height: 16),
                    discover,
                  ],
                );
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

/// Quadratisches Bild eines Albums; ohne Bild eine Fläche mit Note.
class AlbumCover extends StatelessWidget {
  const AlbumCover(this.album, {super.key, this.radius = 14});

  final Album album;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final empty = ColoredBox(
      color: skin.text.withValues(alpha: .08),
      child: Center(child: Icon(Icons.album, color: skin.muted, size: 36)),
    );
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: album.hasCover
            ? ApiImage(album.coverPath, fallback: empty)
            : empty,
      ),
    );
  }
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

/// „Jetzt läuft“: großes Bild, Titel, Leiste und die Knöpfe.
class NowPlaying extends StatelessWidget {
  const NowPlaying({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final player = MusicPlayer.instance;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final item = player.current;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item != null)
              AlbumCover(item.album, radius: 24)
            else
              const AspectRatio(
                aspectRatio: 1,
                child: Blank(width: 400, height: 400, radius: 24),
              ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item == null
                            ? l.musicNothing
                            : [
                                l.musicNowPlaying,
                                ?item.track.codec?.toUpperCase(),
                              ].join(' · '),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: skin.accent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item?.track.title ?? l.musicPickAlbum,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.5,
                        ),
                      ),
                      if (item != null)
                        Text(
                          '${item.track.artist} · ${item.album.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 16, color: skin.body),
                        ),
                    ],
                  ),
                ),
                // Favoriten kommen später
                NotYet(
                  child: GhostCircle(
                    icon: Icons.favorite_border,
                    label: l.musicFavorite,
                    size: 44,
                  ),
                ),
              ],
            ),
            if (player.error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(errorText(context, ApiException(error))),
              ),
            const SizedBox(height: 8),
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 5,
                activeTrackColor: skin.text,
                inactiveTrackColor: skin.text.withValues(alpha: .18),
                thumbColor: skin.text,
                overlayShape: SliderComponentShape.noOverlay,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              ),
              child: Slider(
                value: player.progress,
                onChanged: item == null ? null : player.seek,
                semanticFormatterCallback: (v) => '${(v * 100).round()} %',
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  trackClock(player.position.inMilliseconds / 1000),
                  style: TextStyle(fontSize: 12, color: skin.muted),
                ),
                Text(
                  trackClock(player.duration.inMilliseconds / 1000),
                  style: TextStyle(fontSize: 12, color: skin.muted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: l.musicShuffle,
                  isSelected: player.shuffle,
                  color: player.shuffle ? skin.accent : skin.muted,
                  onPressed: player.toggleShuffle,
                  icon: const Icon(Icons.shuffle),
                ),
                IconButton(
                  tooltip: l.musicPrevious,
                  iconSize: 32,
                  onPressed: item == null ? null : player.previous,
                  icon: const Icon(Icons.skip_previous),
                ),
                Semantics(
                  button: true,
                  label: player.playing ? l.pause : l.play,
                  child: Material(
                    color: skin.text,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: item == null ? null : player.toggle,
                      child: SizedBox.square(
                        dimension: 72,
                        child: Icon(
                          player.playing ? Icons.pause : Icons.play_arrow,
                          size: 34,
                          color: skin.background,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l.musicNext,
                  iconSize: 32,
                  onPressed: player.upNext.isEmpty ? null : player.next,
                  icon: const Icon(Icons.skip_next),
                ),
                // Songtexte kommen später
                NotYet(
                  child: IconButton(
                    tooltip: l.musicLyrics,
                    onPressed: () {},
                    icon: const Icon(Icons.lyrics_outlined),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Schmale Leiste mit dem laufenden Stück; unsichtbar, solange nichts läuft.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final player = MusicPlayer.instance;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final item = player.current;
        if (item == null) return const SizedBox.shrink();
        return Material(
          color: skin.text.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: skin.panel,
              builder: (_) => const SafeArea(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(24),
                  child: NowPlaying(),
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 4, 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 46,
                        child: AlbumCover(item.album, radius: 8),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              item.track.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: skin.muted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: player.playing ? l.pause : l.play,
                        onPressed: player.toggle,
                        icon: Icon(
                          player.playing ? Icons.pause : Icons.play_arrow,
                        ),
                      ),
                      IconButton(
                        tooltip: l.musicNext,
                        onPressed: player.upNext.isEmpty ? null : player.next,
                        icon: const Icon(Icons.skip_next),
                      ),
                    ],
                  ),
                ),
                LinearProgressIndicator(
                  value: player.progress,
                  minHeight: 2,
                  color: skin.text,
                  backgroundColor: Colors.transparent,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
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

/// Ein Album mit seinen Stücken.
class AlbumPage extends StatefulWidget {
  const AlbumPage({super.key, required this.albumId});

  final int albumId;

  @override
  State<AlbumPage> createState() => _AlbumPageState();
}

class _AlbumPageState extends State<AlbumPage> {
  late final Future<(Album, List<Track>)> _album = context.app.session.api
      .get<Json>('/music/albums/${widget.albumId}')
      .then(
        (j) => (
          Album.fromJson(j),
          [for (final t in j['tracks_list'] as List) Track.fromJson(t as Json)],
        ),
      );

  Future<void> _play(Album album, List<Track> tracks, int start) =>
      MusicPlayer.instance.playQueue(context.app.session.api, [
        for (final track in tracks) QueueItem(track, album),
      ], start: start);

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final phone = Layout.of(context) == Layout.phone;
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: FutureBuilder(
            future: _album,
            builder: (context, snapshot) {
              final data = snapshot.data;
              if (data == null) {
                return Center(
                  child: snapshot.hasError
                      ? Text(errorText(context, snapshot.error!))
                      : const CircularProgressIndicator(),
                );
              }
              final (album, tracks) = data;
              final discs = tracks.map((t) => t.discNo).toSet().length > 1;
              final info = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    album.name,
                    style: TextStyle(
                      fontSize: phone ? 28 : 44,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    [
                      album.artist,
                      ?album.year?.toString(),
                      l.musicTrackCount(tracks.length),
                    ].join(' · '),
                    style: TextStyle(fontSize: 15, color: skin.body),
                  ),
                  const SizedBox(height: 16),
                  PlayButton(
                    height: 48,
                    label: l.play,
                    onTap: () => _play(album, tracks, 0),
                  ),
                ],
              );
              final head = [
                SizedBox(width: phone ? 200 : 260, child: AlbumCover(album)),
                SizedBox(width: phone ? 0 : 32, height: phone ? 16 : 0),
                phone ? info : Flexible(child: info),
              ];
              return Material(
                type: MaterialType.transparency,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    phone ? 20 : 48,
                    16,
                    phone ? 20 : 48,
                    24,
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
                    const SizedBox(height: 8),
                    if (phone)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: head,
                      )
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: head,
                      ),
                    const SizedBox(height: 24),
                    for (final (i, track) in tracks.indexed)
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                        ),
                        leading: SizedBox(
                          width: 36,
                          child: Text(
                            [
                              if (discs) '${track.discNo}.',
                              track.trackNo?.toString() ?? '${i + 1}',
                            ].join(),
                            textAlign: TextAlign.right,
                            style: TextStyle(color: skin.muted),
                          ),
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: track.artist == album.artist
                            ? null
                            : Text(track.artist),
                        trailing: Text(
                          trackClock(track.durationS),
                          style: TextStyle(color: skin.muted),
                        ),
                        onTap: () => _play(album, tracks, i),
                      ),
                    const SizedBox(height: 16),
                    const MiniPlayer(),
                  ],
                ),
              );
            },
          ),
        ),
      ),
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
