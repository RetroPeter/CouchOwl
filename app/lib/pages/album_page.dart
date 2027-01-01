import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/music.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'album_match.dart';
import 'artist_page.dart';
import 'playlists_page.dart';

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

/// Ein Album mit seinen Stücken.
class AlbumPage extends StatefulWidget {
  const AlbumPage({super.key, required this.albumId});

  final int albumId;

  @override
  State<AlbumPage> createState() => _AlbumPageState();
}

class _AlbumPageState extends State<AlbumPage> {
  late Future<(Album, List<Track>)> _album = _load();

  Future<(Album, List<Track>)> _load() => context.app.session.api
      .get<Json>('/music/albums/${widget.albumId}')
      .then(
        (j) => (
          Album.fromJson(j),
          [for (final t in j['tracks_list'] as List) Track.fromJson(t as Json)],
        ),
      );

  Future<void> _match() async {
    if (await openAlbumMatch(context, widget.albumId) && mounted) {
      ApiImage.clear();
      setState(() {
        _album = _load();
      });
    }
  }

  Future<void> _play(Album album, List<Track> tracks, int start) =>
      MusicPlayer.instance.playQueue(context.app.session.api, [
        for (final track in tracks) QueueItem(track, album),
      ], start: start);

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final phone = Layout.of(context) == Layout.phone;
    final under = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          bottom: false,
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
                  Text.rich(
                    TextSpan(
                      children: [
                        // Ein Tipp auf den Künstler öffnet seine Seite
                        WidgetSpan(
                          alignment: PlaceholderAlignment.baseline,
                          baseline: TextBaseline.alphabetic,
                          child: InkWell(
                            onTap: () => openArtist(context, album.artist),
                            child: Text(
                              album.artist,
                              style: TextStyle(
                                fontSize: 15,
                                color: skin.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        TextSpan(
                          text: [
                            '',
                            ?album.year?.toString(),
                            l.musicTrackCount(tracks.length),
                          ].join(' · '),
                        ),
                      ],
                    ),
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
                    24 + under,
                  ),
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: l.back,
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        const Spacer(),
                        if (context.app.session.user?.isAdmin ?? false)
                          TextButton.icon(
                            onPressed: _match,
                            icon: const Icon(Icons.travel_explore, size: 18),
                            label: Text(l.albumMatch),
                          ),
                      ],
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
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              trackClock(track.durationS),
                              style: TextStyle(color: skin.muted),
                            ),
                            PopupMenuButton<VoidCallback>(
                              tooltip: l.moreActions,
                              onSelected: (action) => action(),
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: () => addToPlaylist(context, track),
                                  child: Text(l.playlistAddTo),
                                ),
                                PopupMenuItem(
                                  value: () =>
                                      MusicPlayer.instance.toggleFavorite(
                                        context.app.session.api,
                                        track.id,
                                      ),
                                  child: Text(
                                    MusicPlayer.instance.favorites.contains(
                                          track.id,
                                        )
                                        ? l.musicFavoriteRemove
                                        : l.musicFavoriteAdd,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        onTap: () => _play(album, tracks, i),
                      ),
                    // Platz für die schwebende Musikleiste
                    SizedBox(height: 16 + MediaQuery.paddingOf(context).bottom),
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
