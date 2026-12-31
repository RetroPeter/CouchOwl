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

/// Titel, unter dem eine VobSub-Datei im Abspielkern steht; so taucht sie nicht doppelt auf.
const externalTrackTitle = 'CouchOwl-Datei';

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

/// Die Untertitel als Fläche unten rechts. Im Browser brennt der Server Bilduntertitel ein
/// ([onBurn]); Textuntertitel liefert er als WebVTT, die App zeigt sie selbst ([onText]).
Future<void> showSubtitlePanel(
  BuildContext context, {
  required Player player,
  required Tracks tracks,
  required MediaInfo? media,
  required bool fromFile,
  required bool converts,
  required int? burn,
  required void Function(int? index) onBurn,
  required int? text,
  required void Function(int? index) onText,
  required int? image,
  required void Function(int? index) onImage,
}) => showPlayerPanel(
  context,
  (context) => StreamBuilder(
    stream: player.stream.track,
    builder: (context, _) {
      final l = context.l;
      final current = player.state.track;
      // „Automatisch“ führt media_kit als eigenen Eintrag; eine geladene VobSub-Datei steht
      // unten bei den Dateien
      final choices = tracks.subtitle
          .where((t) => t.id != 'auto' && t.title != externalTrackTitle)
          .toList();
      final external = media?.externalSubtitles ?? const <bool>[];
      // Eigene Dateien: Text legt die App selbst über das Bild, VobSub lädt der Abspielkern
      final files = [
        for (final (i, name)
            in media?.subtitles.indexed ?? const <(int, String)>[])
          if (external[i]) (i, name, media!.imageSubtitles[i]),
      ];
      return PlayerPanel(
        title: l.mediaSubtitles,
        children: [
          if (fromFile) ...[
            PlayerOption(
              title: l.subtitlesOff,
              selected: burn == null && text == null,
              onTap: () => _pick(context, () {
                onText(null);
                if (burn != null) onBurn(null);
              }),
            ),
            // Textuntertitel liefert der Server als WebVTT, Bilduntertitel brennt er ein.
            // Bilduntertitel als eigene Datei kann er nicht einbrennen: nur in der App.
            if (converts)
              for (final (i, name) in media!.subtitles.indexed)
                if (media.imageSubtitles[i] && external[i])
                  PlayerOption(title: name, subtitle: context.l.subtitleAppOnly)
                else
                  PlayerOption(
                    title: name,
                    selected: media.imageSubtitles[i] ? burn == i : text == i,
                    onTap: () => _pick(context, () {
                      if (media.imageSubtitles[i]) {
                        onText(null);
                        onBurn(i);
                      } else {
                        onText(i);
                        if (burn != null) onBurn(null);
                      }
                    }),
                  ),
          ] else ...[
            for (final (i, t) in choices.indexed)
              PlayerOption(
                title: _trackName(context, t.id, t.title, t.language, i),
                selected:
                    text == null &&
                    image == null &&
                    current.subtitle.id == t.id,
                onTap: () => _pick(context, () {
                  onText(null);
                  onImage(null);
                  player.setSubtitleTrack(t);
                }),
              ),
            for (final (i, name, isImage) in files)
              PlayerOption(
                title: name,
                selected: isImage ? image == i : text == i,
                onTap: () => _pick(context, () {
                  if (isImage) {
                    onText(null);
                    onImage(i);
                  } else {
                    onImage(null);
                    player.setSubtitleTrack(SubtitleTrack.no());
                    onText(i);
                  }
                }),
              ),
          ],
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
