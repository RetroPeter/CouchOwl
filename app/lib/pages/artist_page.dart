import 'dart:math';

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/music.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'music_page.dart' show AlbumGrid;
import 'album_page.dart';

/// Öffnet die Seite eines Künstlers.
void openArtist(BuildContext context, String name) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => ArtistPage(name: name)));

/// Ein Künstler nach dem Entwurf: Foto und Biografie (TheAudioDB), Hintergrund
/// (fanart.tv), darunter seine Alben. Ohne Angaben aus dem Netz bleibt es beim Namen und
/// den Alben.
class ArtistPage extends StatefulWidget {
  const ArtistPage({super.key, required this.name});

  final String name;

  @override
  State<ArtistPage> createState() => _ArtistPageState();
}

class _ArtistPageState extends State<ArtistPage> {
  late final Future<Json> _artist = context.app.session.api.get<Json>(
    '/music/artist?name=${Uri.encodeQueryComponent(widget.name)}',
  );

  String _image(String kind) =>
      '/music/artist/image?name=${Uri.encodeQueryComponent(widget.name)}&kind=$kind';

  void _open(Album album) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => AlbumPage(albumId: album.id)));

  /// Alle Stücke aller Alben, auf Wunsch gemischt
  Future<void> _play(List<Album> albums, {required bool shuffle}) async {
    final api = context.app.session.api;
    final items = <QueueItem>[];
    for (final album in albums) {
      final j = await api.get<Json>('/music/albums/${album.id}');
      for (final t in j['tracks_list'] as List) {
        items.add(QueueItem(Track.fromJson(t as Json), album));
      }
    }
    if (items.isEmpty) return;
    if (shuffle) items.shuffle(Random());
    await MusicPlayer.instance.playQueue(api, items, start: 0);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final phone = Layout.of(context) == Layout.phone;
    final under = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: GlowBackground(
        child: FutureBuilder(
          future: _artist,
          builder: (context, snapshot) {
            final data = snapshot.data;
            if (data == null) {
              return SafeArea(
                child: Center(
                  child: snapshot.hasError
                      ? Text(errorText(context, snapshot.error!))
                      : const CircularProgressIndicator(),
                ),
              );
            }
            final name = data['name'] as String;
            final info = data['info'] as Json?;
            final albums = [
              for (final a in data['albums'] as List) Album.fromJson(a as Json),
            ];
            final tracks = albums.fold(0, (sum, a) => sum + a.tracks);
            final photoSize = phone ? 140.0 : 220.0;
            final initial = Container(
              color: skin.accent,
              alignment: Alignment.center,
              child: Text(
                name.characters.first.toUpperCase(),
                style: TextStyle(
                  fontSize: photoSize * .3,
                  fontWeight: FontWeight.w800,
                  color: skin.background,
                ),
              ),
            );
            final photo = Container(
              width: photoSize,
              height: photoSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: skin.text.withValues(alpha: .15),
                  width: 4,
                ),
              ),
              child: ClipOval(
                child: info?['has_photo'] == true
                    ? ApiImage(_image('photo'), fallback: initial)
                    : initial,
              ),
            );
            final facts = [
              ?info?['genre'] as String?,
              ?info?['country'] as String?,
              if (info?['formed'] case final int year) l.artistSince(year),
              l.musicAlbumCount(albums.length),
              l.musicTrackCount(tracks),
            ].join(' · ');
            final head = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l.artistLabel.toUpperCase(),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                    color: skin.accent,
                  ),
                ),
                Text(
                  name,
                  style: TextStyle(
                    fontSize: phone ? 34 : 56,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.5,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 6),
                Text(facts, style: TextStyle(fontSize: 14, color: skin.body)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    PlayButton(
                      height: 46,
                      label: l.artistPlayAll,
                      onTap: () => _play(albums, shuffle: false),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _play(albums, shuffle: true),
                      icon: const Icon(Icons.shuffle, size: 18),
                      label: Text(l.artistShuffle),
                    ),
                  ],
                ),
              ],
            );
            final bio = info?['bio'] as String?;
            final about = bio == null
                ? null
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.artistAbout(name),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SelectableText(
                        bio,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.65,
                          color: skin.body,
                        ),
                      ),
                      if (info?['bio_source'] case final String source)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            l.artistSource(source),
                            style: TextStyle(fontSize: 12, color: skin.muted),
                          ),
                        ),
                    ],
                  );
            final list = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.artistAlbums,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                AlbumGrid(albums, onOpen: _open),
              ],
            );
            final edge = phone ? 20.0 : 40.0;
            return Stack(
              children: [
                if (info?['has_backdrop'] == true)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: phone ? 300 : 430,
                    child: ExcludeSemantics(
                      child: ShaderMask(
                        shaderCallback: (rect) => const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x99000000), Color(0x00000000)],
                        ).createShader(rect),
                        blendMode: BlendMode.dstIn,
                        child: ApiImage(_image('backdrop')),
                      ),
                    ),
                  ),
                SafeArea(
                  bottom: false,
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(edge, 8, edge, 24 + under),
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: l.back,
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: const Icon(Icons.chevron_left),
                            ),
                            const Spacer(),
                            if (info?['has_backdrop'] == true)
                              Text(
                                l.artistBackdropSource,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: skin.muted,
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: phone ? 24 : 60),
                        if (phone) ...[
                          photo,
                          const SizedBox(height: 18),
                          head,
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              photo,
                              const SizedBox(width: 30),
                              Flexible(child: head),
                            ],
                          ),
                        const SizedBox(height: 40),
                        if (phone || about == null) ...[
                          ?about,
                          if (about != null) const SizedBox(height: 32),
                          list,
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(width: 420, child: about),
                              const SizedBox(width: 40),
                              Expanded(child: list),
                            ],
                          ),
                        // Platz für die schwebende Musikleiste
                        SizedBox(height: 16 + under),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
