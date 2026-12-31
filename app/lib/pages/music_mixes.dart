import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/models.dart';
import '../core/music.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';

/// „Für dich gemischt“: die Mischungen des Servers als Kacheln. Ohne Mischung (zu wenig
/// Musik) fehlt der ganze Abschnitt.
class MusicMixes extends StatefulWidget {
  const MusicMixes({super.key});

  @override
  State<MusicMixes> createState() => _MusicMixesState();
}

class _MusicMixesState extends State<MusicMixes> {
  late final Future<List<Json>> _mixes = context.app.session.api
      .get<List<dynamic>>('/music/mixes')
      .then((list) => list.cast<Json>());

  Future<void> _play(Json mix) async {
    final api = context.app.session.api;
    try {
      final list = await api.get<List<dynamic>>('/music/mixes/${mix['kind']}');
      await MusicPlayer.instance.playQueue(api, [
        for (final t in list) QueueItem.fromList(t as Json),
      ]);
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorText(context, e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final phone = Layout.of(context) == Layout.phone;
    return FutureBuilder(
      future: _mixes,
      builder: (context, snapshot) {
        final mixes = snapshot.data ?? const <Json>[];
        if (mixes.isEmpty) return const SizedBox.shrink();
        final tiles = [
          for (final mix in mixes)
            _MixTile(mix, phone: phone, onTap: () => _play(mix)),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RowHeading(
              l.musicMixes,
              trailing: Text(
                l.mixesDaily,
                style: TextStyle(fontSize: 13, color: skin.muted),
              ),
            ),
            const SizedBox(height: 14),
            if (phone)
              for (final tile in tiles)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: tile)
            else
              for (var i = 0; i < tiles.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      Expanded(child: tiles[i]),
                      const SizedBox(width: 16),
                      Expanded(
                        child: i + 1 < tiles.length
                            ? tiles[i + 1]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 12),
          ],
        );
      },
    );
  }
}

class _MixTile extends StatelessWidget {
  const _MixTile(this.mix, {required this.phone, required this.onTap});

  final Json mix;
  final bool phone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final count = mix['count'] as int;
    final (kicker, title, sub) = switch (mix['kind']) {
      'genre' => (
        l.mixGenreKicker,
        l.mixGenreTitle(mix['genre'] as String? ?? ''),
        l.mixGenreSub(count),
      ),
      'often' => (l.mixOftenKicker, l.mixOftenTitle, l.mixOftenSub(count)),
      'old' => (l.mixOldKicker, l.mixOldTitle, l.mixOldSub(count)),
      _ => (l.mixNewKicker, l.mixNewTitle, l.mixNewSub(count)),
    };
    // Getönt in der Farbe des ersten Covers, sonst in der Akzentfarbe
    final tint = colorFromHex(mix['color'] as String?) ?? skin.accent;
    final albums = (mix['albums'] as List).cast<int>();
    final height = phone ? 110.0 : 150.0;
    final side = height - 28;
    return Semantics(
      button: true,
      label: '$title, $sub',
      child: Material(
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Ink(
            height: height,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tint.withValues(alpha: .55),
                  skin.text.withValues(alpha: .04),
                ],
              ),
            ),
            child: Stack(
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox.square(
                        dimension: side,
                        child: _Mosaic(albums),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            kicker.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .9,
                              color: skin.text.withValues(alpha: .7),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: phone ? 16 : 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            sub,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: skin.text.withValues(alpha: .7),
                            ),
                          ),
                          // Platz für den Abspielknopf unten rechts
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ],
                ),
                const Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(
                    radius: 19,
                    backgroundColor: Color(0xFFF3F4F6),
                    foregroundColor: Color(0xFF111214),
                    child: Icon(Icons.play_arrow, size: 22),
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

/// Bis zu vier Cover im Quadrat; mit weniger füllt das erste die Fläche
class _Mosaic extends StatelessWidget {
  const _Mosaic(this.albums);

  final List<int> albums;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    Widget cover(int id) => ApiImage(
      '/music/albums/$id/cover',
      fallback: ColoredBox(color: skin.text.withValues(alpha: .1)),
    );
    if (albums.length < 4) {
      return albums.isEmpty
          ? ColoredBox(color: skin.text.withValues(alpha: .1))
          : cover(albums.first);
    }
    return Column(
      children: [
        for (final row in [albums.sublist(0, 2), albums.sublist(2, 4)])
          Expanded(
            child: Row(
              children: [for (final id in row) Expanded(child: cover(id))],
            ),
          ),
      ],
    );
  }
}
