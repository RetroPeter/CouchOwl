import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../core/scope.dart';
import '../core/api_exception.dart';
import '../core/music.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import 'album_page.dart';
import 'lyrics_sheet.dart';

/// „Jetzt läuft“ im Querformat nach dem Entwurf: das Cover links, rechts Titel, Leiste und
/// Bedienung, dahinter der Farbschein des Covers.
class NowPlayingWide extends StatelessWidget {
  const NowPlayingWide({super.key, required this.height});

  /// Platz in der Höhe; danach richtet sich das Cover
  final double height;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final player = MusicPlayer.instance;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final item = player.current;
        final cover = (height - 110).clamp(140.0, 320.0);
        Widget labelled(IconData icon, String label, {VoidCallback? onTap}) {
          final content = Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              Icon(icon, size: 22, color: skin.body),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: skin.body,
                ),
              ),
            ],
          );
          // Ohne Aufgabe bleibt es sichtbar, aber ohne Funktion
          return onTap == null
              ? NotYet(child: content)
              : Semantics(
                  button: true,
                  label: label,
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: content,
                    ),
                  ),
                );
        }

        return Stack(
          children: [
            if (item != null)
              Positioned.fill(
                child: ExcludeSemantics(
                  child: ClipRect(
                    child: Opacity(
                      opacity: .45,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox.square(
                            dimension: 200,
                            child: AlbumCover(item.album, radius: 0),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(40, 40, 40, 30),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: cover,
                    child: item == null
                        ? Blank(width: cover, height: cover, radius: 24)
                        : AlbumCover(item.album, radius: 24),
                  ),
                  const SizedBox(width: 40),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 14,
                        children: [
                          Row(
                            spacing: 12,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: 4,
                                  children: [
                                    Text(
                                      item?.track.title ?? l.musicNothing,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -.5,
                                      ),
                                    ),
                                    Text(
                                      item?.track.artist ?? l.musicPickAlbum,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        color: skin.body,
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
                                  active: player.favorites.contains(
                                    item.track.id,
                                  ),
                                  onTap: () => player.toggleFavorite(
                                    context.app.session.api,
                                    item.track.id,
                                  ),
                                ),
                            ],
                          ),
                          if (player.error case final error?)
                            Text(errorText(context, ApiException(error))),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SliderTheme(
                                data: SliderThemeData(
                                  trackHeight: 5,
                                  activeTrackColor: skin.text,
                                  inactiveTrackColor: skin.text.withValues(
                                    alpha: .2,
                                  ),
                                  thumbColor: skin.text,
                                  overlayShape: SliderComponentShape.noOverlay,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 6,
                                  ),
                                ),
                                child: Slider(
                                  value: player.progress,
                                  onChanged: item == null ? null : player.seek,
                                  semanticFormatterCallback: (v) =>
                                      '${(v * 100).round()} %',
                                ),
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  for (final (text, strong) in [
                                    (
                                      trackClock(
                                        player.position.inMilliseconds / 1000,
                                      ),
                                      false,
                                    ),
                                    (
                                      item?.track.codec?.toUpperCase() ?? '',
                                      true,
                                    ),
                                    (
                                      trackClock(
                                        player.duration.inMilliseconds / 1000,
                                      ),
                                      false,
                                    ),
                                  ])
                                    Text(
                                      text,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: strong
                                            ? FontWeight.w800
                                            : FontWeight.w400,
                                        color: strong ? skin.accent : skin.body,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                tooltip: l.musicShuffle,
                                isSelected: player.shuffle,
                                color: player.shuffle ? skin.accent : skin.body,
                                onPressed: player.toggleShuffle,
                                icon: const Icon(Icons.shuffle),
                              ),
                              IconButton(
                                tooltip: l.musicPrevious,
                                iconSize: 32,
                                onPressed: item == null
                                    ? null
                                    : player.previous,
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
                                      dimension: 76,
                                      child: Icon(
                                        player.playing
                                            ? Icons.pause
                                            : Icons.play_arrow,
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
                                onPressed: player.upNext.isEmpty
                                    ? null
                                    : player.next,
                                icon: const Icon(Icons.skip_next),
                              ),
                              IconButton(
                                tooltip: switch (player.repeat) {
                                  MusicRepeat.off => l.musicRepeat,
                                  MusicRepeat.all => l.musicRepeatAll,
                                  MusicRepeat.one => l.musicRepeatOne,
                                },
                                isSelected: player.repeat != MusicRepeat.off,
                                color: player.repeat == MusicRepeat.off
                                    ? skin.muted
                                    : skin.accent,
                                onPressed: player.cycleRepeat,
                                icon: Icon(
                                  player.repeat == MusicRepeat.one
                                      ? Icons.repeat_one
                                      : Icons.repeat,
                                ),
                              ),
                            ],
                          ),
                          // Songtext, Übertragen und die Liste kommen später
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                labelled(
                                  Icons.lyrics_outlined,
                                  l.musicLyrics,
                                  onTap: item == null
                                      ? null
                                      : () => showLyrics(context, item.track),
                                ),
                                labelled(Icons.speaker_outlined, l.musicCast),
                                labelled(Icons.queue_music, l.statusNext),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 12,
              top: 10,
              child: GhostCircle(
                icon: Icons.close,
                label: l.close,
                size: 44,
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        );
      },
    );
  }
}
