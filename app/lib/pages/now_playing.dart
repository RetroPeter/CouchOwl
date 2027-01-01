import 'dart:async';

import 'package:flutter/material.dart';

import '../core/scope.dart';
import '../core/api.dart';
import '../core/music.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import 'album_page.dart';
import 'artist_page.dart';
import 'now_playing_wide.dart';
import 'lyrics_sheet.dart';

/// Über diesen Schlüssel öffnet die schwebende Musikleiste ihr Blatt; sie selbst sitzt
/// über dem Navigator.
final appNavigator = GlobalKey<NavigatorState>();

/// Legt die Musikleiste über jede Seite, fest am unteren Rand. Die Seite darunter erfährt
/// über den unteren Rand, wie viel Platz die Leiste braucht.
class MusicBarHost extends StatelessWidget {
  const MusicBarHost({super.key, required this.child});

  final Widget child;

  /// Seiten, die die Leiste ausblenden (der Videoplayer); zählt mit, falls mehrere offen sind
  static final hidden = ValueNotifier<int>(0);
  static const _height = 66.0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([MusicPlayer.instance, hidden]),
    builder: (context, _) {
      if (MusicPlayer.instance.current == null || hidden.value > 0)
        return child;
      final media = MediaQuery.of(context);
      final bottom = media.padding.bottom + _height + 16;
      return Stack(
        children: [
          MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(bottom: bottom),
              viewPadding: media.viewPadding.copyWith(bottom: bottom),
            ),
            child: child,
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: media.padding.bottom + 8,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: const MiniPlayer(),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Öffnet „Jetzt läuft“ als Blatt: quer das Bild links und die Bedienung rechts, hochkant
/// das Bild oben und die Bedienung darunter.
void showNowPlaying(BuildContext context) {
  // Die schwebende Leiste läge sonst über der Bedienung des Blatts
  MusicBarHost.hidden.value++;
  _nowPlayingSheet(context).whenComplete(() => MusicBarHost.hidden.value--);
}

Future<void> _nowPlayingSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.skin.panel,
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxWidth: 900),
      builder: (context) {
        final size = MediaQuery.sizeOf(context);
        final wide = size.width > size.height && size.width >= 640;
        return Stack(
          children: [
            if (wide)
              NowPlayingWide(height: size.height)
            else
              Padding(
                // Oben Platz für „Musik beenden“
                padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
                child: SingleChildScrollView(
                  child: NowPlaying(coverMax: size.height * .42),
                ),
              ),
            const Positioned(left: 12, top: 10, child: _EndMusic()),
          ],
        );
      },
    );

/// Canvas „Musik beenden“ C: beendet die Musik und schließt „Jetzt läuft“
class _EndMusic extends StatelessWidget {
  const _EndMusic();

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Material(
      color: skin.text.withValues(alpha: .08),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          unawaited(MusicPlayer.instance.end());
          Navigator.of(context).pop();
        },
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.stop_rounded, size: 18),
                const SizedBox(width: 8),
                Text(
                  context.l.musicEnd,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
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

class _NowCover extends StatelessWidget {
  const _NowCover();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: MusicPlayer.instance,
    builder: (context, _) => switch (MusicPlayer.instance.current) {
      final item? => AlbumCover(item.album, radius: 24),
      null => const Blank(width: 400, height: 400, radius: 24),
    },
  );
}

/// „Jetzt läuft“: großes Bild, Titel, Leiste und die Knöpfe.
class NowPlaying extends StatelessWidget {
  const NowPlaying({super.key, this.coverMax});

  /// Größte Kante des Bilds, damit die Bedienung darunter sichtbar bleibt
  final double? coverMax;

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
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: coverMax ?? double.infinity,
                ),
                child: const AspectRatio(aspectRatio: 1, child: _NowCover()),
              ),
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
                        // Ein Tipp öffnet die Seite des Albumkünstlers
                        InkWell(
                          onTap: () => openArtist(context, item.album.artist),
                          child: Text(
                            '${item.track.artist} · ${item.album.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 16, color: skin.body),
                          ),
                        ),
                    ],
                  ),
                ),
                if (item != null)
                  GhostCircle(
                    icon: player.favorites.contains(item.track.id)
                        ? Icons.favorite
                        : Icons.favorite_border,
                    label: l.musicFavorite,
                    size: 44,
                    active: player.favorites.contains(item.track.id),
                    onTap: () => player.toggleFavorite(
                      context.app.session.api,
                      item.track.id,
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
                IconButton(
                  tooltip: l.musicLyrics,
                  onPressed: item == null
                      ? null
                      : () => showLyrics(context, item.track),
                  icon: const Icon(Icons.lyrics_outlined),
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
          // Deckend, weil die Leiste über dem Inhalt schwebt
          color: Color.alphaBlend(skin.text.withValues(alpha: .08), skin.panel),
          elevation: 8,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showNowPlaying(appNavigator.currentContext ?? context),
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
                      // Über dem Navigator gibt es keine Fläche für Tooltips; die
                      // Beschriftung für Vorleseprogramme bleibt
                      IconButton(
                        onPressed: player.toggle,
                        icon: Icon(
                          player.playing ? Icons.pause : Icons.play_arrow,
                          semanticLabel: player.playing ? l.pause : l.play,
                        ),
                      ),
                      IconButton(
                        onPressed: player.upNext.isEmpty ? null : player.next,
                        icon: Icon(Icons.skip_next, semanticLabel: l.musicNext),
                      ),
                      // Canvas „Musik beenden“ A: beendet die Musik, die Leiste geht
                      IconButton(
                        onPressed: player.end,
                        color: skin.muted,
                        icon: Icon(
                          Icons.close,
                          size: 20,
                          semanticLabel: l.musicEnd,
                        ),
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
