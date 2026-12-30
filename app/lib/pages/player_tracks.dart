import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import '../core/media.dart';
import '../core/texts.dart';
import '../core/transcode.dart';
import '../theme/skin.dart';
import 'player_panels.dart';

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

/// Wählt eine Spur und schließt die Fläche.
void _pick(BuildContext context, VoidCallback change) {
  Navigator.of(context).pop();
  change();
}

/// Die Tonspuren als Fläche unten rechts. In den Apps schaltet der Abspielkern selbst um.
/// Im Browser ([fromFile]) stehen die Spuren in den Daten der Datei, und eine Wahl bestellt
/// beim Server einen neuen Datenstrom: [onAudio] meldet sie.
Future<void> showAudioPanel(
  BuildContext context, {
  required Player player,
  required Tracks tracks,
  required MediaInfo? media,
  required bool fromFile,
  required bool converts,
  required int? audio,
  required void Function(int index) onAudio,
}) => showPlayerPanel(
  context,
  (context) => StreamBuilder(
    // Die Auswahl zeigt sofort, was gewählt ist
    stream: player.stream.track,
    builder: (context, _) {
      final current = player.state.track;
      // „Keine“ führt media_kit als eigenen Eintrag
      final choices = tracks.audio.where((t) => t.id != 'no').toList();
      return PlayerPanel(
        title: context.l.mediaAudio,
        children: [
          if (fromFile)
            for (final (i, name) in media!.audio.indexed)
              PlayerOption(
                title: name,
                selected: (audio ?? media.mainAudioIndex) == i,
                onTap: converts ? () => _pick(context, () => onAudio(i)) : null,
              )
          else
            for (final (i, t) in choices.indexed)
              PlayerOption(
                title: _trackName(context, t.id, t.title, t.language, i),
                selected: current.audio.id == t.id,
                onTap: () => _pick(context, () => player.setAudioTrack(t)),
              ),
        ],
      );
    },
  ),
);

/// Die Untertitel als Fläche unten rechts. Im Browser lassen sich nur Bild-Untertitel
/// wählen; der Server brennt sie ein, [onBurn] meldet die Wahl.
Future<void> showSubtitlePanel(
  BuildContext context, {
  required Player player,
  required Tracks tracks,
  required MediaInfo? media,
  required bool fromFile,
  required bool converts,
  required int? burn,
  required void Function(int? index) onBurn,
}) => showPlayerPanel(
  context,
  (context) => StreamBuilder(
    stream: player.stream.track,
    builder: (context, _) {
      final l = context.l;
      final current = player.state.track;
      // „Automatisch“ führt media_kit als eigenen Eintrag
      final choices = tracks.subtitle.where((t) => t.id != 'auto').toList();
      return PlayerPanel(
        title: l.mediaSubtitles,
        note: fromFile && media!.imageSubtitles.contains(false)
            ? l.playerTextSubsWeb
            : null,
        children: [
          if (fromFile) ...[
            PlayerOption(
              title: l.subtitlesOff,
              selected: burn == null,
              onTap: () => _pick(context, () => onBurn(null)),
            ),
            if (converts)
              for (final (i, name) in media!.subtitles.indexed)
                if (media.imageSubtitles[i])
                  PlayerOption(
                    title: name,
                    selected: burn == i,
                    onTap: () => _pick(context, () => onBurn(i)),
                  ),
          ] else
            for (final (i, t) in choices.indexed)
              PlayerOption(
                title: _trackName(context, t.id, t.title, t.language, i),
                selected: current.subtitle.id == t.id,
                onTap: () => _pick(context, () => player.setSubtitleTrack(t)),
              ),
        ],
      );
    },
  ),
);

/// „Direkt abgespielt · 4K Dolby Vision“, „Umgewandelt · 1080p“ …: wie die Datei zum Gerät
/// kommt. Steht im Schildchen oben und in den Wiedergabeinformationen.
String planLabel(
  BuildContext context,
  StreamPlan plan, {
  required String quality,
  required int? sourceHeight,
}) {
  final l = context.l;
  return [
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
  ].join(' · ');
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
            planLabel(
              context,
              plan,
              quality: quality,
              sourceHeight: sourceHeight,
            ),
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
