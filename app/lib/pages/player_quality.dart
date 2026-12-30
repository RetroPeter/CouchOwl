import 'package:flutter/material.dart';

import '../core/app_settings.dart';
import '../core/media.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import 'player_panels.dart';

/// Die wählbaren Bildhöhen für eine Datei: Original und alles, was kleiner ist als sie.
List<int> qualitiesFor(MediaInfo media) => [
  for (final height in AppSettings.qualities)
    if (height == 0 || height < media.videoHeight) height,
];

/// „Original“ oder „1080p“
String qualityName(BuildContext context, int height) =>
    height == 0 ? context.l.playerQualityOriginal : '${height}p';

/// Die Auswahl der Qualität als Fläche unten rechts. Die Wahl gilt auf diesem Gerät für
/// alle Titel; [onPick] holt den Datenstrom neu.
Future<void> showQualityPanel(
  BuildContext context, {
  required MediaInfo media,
  required VoidCallback onPick,
}) => showPlayerPanel(context, (context) {
  final l = context.l;
  final settings = context.app.settings;
  final quality = [?media.resolution, ?media.hdr].join(' ');
  return PlayerPanel(
    title: l.playerQuality,
    note: l.playerQualityNote,
    children: [
      for (final height in qualitiesFor(media))
        PlayerOption(
          title: qualityName(context, height),
          subtitle: height == 0
              ? [
                  if (quality.isNotEmpty) quality,
                  l.playerQualityDirect,
                ].join(' · ')
              : l.playerQualityConverted,
          selected: (settings.maxHeight ?? 0) == height,
          onTap: () {
            Navigator.of(context).pop();
            if ((settings.maxHeight ?? 0) == height) return;
            settings.setMaxHeight(height == 0 ? null : height);
            onPick();
          },
        ),
    ],
  );
});
