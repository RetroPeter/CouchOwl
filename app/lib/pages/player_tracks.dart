import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import '../core/app_settings.dart';
import '../core/media.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../core/transcode.dart';
import '../theme/skin.dart';

String _trackName(
  BuildContext context,
  String id,
  String? title,
  String? language,
  int number,
) {
  final l = context.l;
  return switch (id) {
    'auto' => l.trackAuto,
    'no' => l.subtitlesOff,
    _ => switch ([?MediaInfo.languageName(language), ?title].join(' · ')) {
      '' => l.trackNumber(number),
      final name => name,
    },
  };
}

/// Das Blatt „Ton und Untertitel“ des Players, dazu die Qualität. In den Apps schaltet der
/// Abspielkern die Spuren selbst um. Im Browser ([fromFile]) stehen sie in den Daten der
/// Datei, und eine Wahl bestellt beim Server einen neuen Datenstrom: [onAudio], [onBurn]
/// und [onQuality] melden sie.
Future<void> showTrackSheet(
  BuildContext context, {
  required Player player,
  required Tracks tracks,
  required MediaInfo? media,
  required bool fromFile,
  required bool converts,
  required int? audio,
  required int? burn,
  required void Function(int index) onAudio,
  required void Function(int? index) onBurn,
  required VoidCallback onQuality,
}) {
  final l = context.l;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.skin.panel,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => StreamBuilder(
      // Die Auswahl zeigt sofort, was gewählt ist
      stream: player.stream.track,
      builder: (context, _) {
        final current = player.state.track;
        Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: context.skin.muted,
            ),
          ),
        );
        Widget choice(String name, bool selected, VoidCallback onTap) =>
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              trailing: selected
                  ? Icon(Icons.check, color: context.skin.accent)
                  : null,
              onTap: onTap,
            );
        // „Automatisch“ und „keine“ führt media_kit als eigene Einträge
        final tracksAudio = tracks.audio.where((t) => t.id != 'no').toList();
        final subtitles = tracks.subtitle.where((t) => t.id != 'auto').toList();
        void pick(VoidCallback change) {
          Navigator.of(context).pop();
          change();
        }

        final settings = context.app.settings;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .8,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                heading(l.mediaAudio),
                if (fromFile)
                  for (final (i, name) in media!.audio.indexed)
                    choice(
                      name,
                      (audio ?? media.mainAudioIndex) == i,
                      converts ? () => pick(() => onAudio(i)) : () {},
                    )
                else
                  for (final (i, t) in tracksAudio.indexed)
                    choice(
                      _trackName(context, t.id, t.title, t.language, i),
                      current.audio.id == t.id,
                      () => player.setAudioTrack(t),
                    ),
                heading(l.mediaSubtitles),
                if (fromFile) ...[
                  choice(
                    l.subtitlesOff,
                    burn == null,
                    () => pick(() => onBurn(null)),
                  ),
                  if (converts)
                    for (final (i, name) in media!.subtitles.indexed)
                      if (media.imageSubtitles[i])
                        choice(name, burn == i, () => pick(() => onBurn(i))),
                  if (media!.imageSubtitles.contains(false))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                      child: Text(
                        l.playerTextSubsWeb,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.skin.muted,
                        ),
                      ),
                    ),
                ] else
                  for (final (i, t) in subtitles.indexed)
                    choice(
                      _trackName(context, t.id, t.title, t.language, i),
                      current.subtitle.id == t.id,
                      () => player.setSubtitleTrack(t),
                    ),
                if (converts && media != null) ...[
                  heading(l.playerQuality),
                  for (final height in AppSettings.qualities)
                    if (height == 0 || height < media.videoHeight)
                      choice(
                        height == 0 ? l.playerQualityOriginal : '${height}p',
                        (settings.maxHeight ?? 0) == height,
                        () {
                          settings.setMaxHeight(height == 0 ? null : height);
                          pick(onQuality);
                        },
                      ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Schildchen oben rechts im Player: wie die Datei zum Gerät kommt.
class PlanChip extends StatelessWidget {
  const PlanChip(
    this.plan, {
    super.key,
    required this.quality,
    required this.sourceHeight,
  });

  final StreamPlan plan;

  /// Auflösung und HDR der Datei, z. B. „4K Dolby Vision“
  final String quality;
  final int? sourceHeight;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: ShapeDecoration(
        color: Colors.black.withValues(alpha: .45),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: context.skin.accent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            [
              if (plan.direct)
                l.playerDirect
              else if (plan.newPicture)
                l.playerConverted
              else if (plan.audioCopy)
                l.playerRepacked
              else
                l.playerAudioConverted,
              // Neu kodiert wird nie größer als die Datei
              if (plan.newPicture)
                if (plan.height ?? sourceHeight case final known?)
                  '${min(known, sourceHeight ?? known)}p'
                else
                  ...const <String>[]
              else if (quality.isNotEmpty)
                quality,
            ].join(' · '),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
