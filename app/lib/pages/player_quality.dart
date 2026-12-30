import 'package:flutter/material.dart';

import '../core/app_settings.dart';
import '../core/media.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../core/transcode.dart';
import '../theme/skin.dart';

/// Die wählbaren Bildhöhen für eine Datei: Original und alles, was kleiner ist als sie.
List<int> qualitiesFor(MediaInfo media) => [
  for (final height in AppSettings.qualities)
    if (height == 0 || height < media.videoHeight) height,
];

/// „Original“ oder „1080p“
String qualityName(BuildContext context, int height) =>
    height == 0 ? context.l.playerQualityOriginal : '${height}p';

/// Knopf unten rechts im Player: zeigt die gewählte Qualität und öffnet die Auswahl.
class QualityButton extends StatelessWidget {
  const QualityButton({super.key, required this.plan, required this.onTap});

  final StreamPlan plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final height = plan.newPicture ? plan.height ?? 0 : 0;
    return Semantics(
      button: true,
      label: l.playerQuality,
      child: Material(
        color: Colors.black.withValues(alpha: .35),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 40,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text.rich(
              TextSpan(
                text: qualityName(context, height),
                children: [
                  if (plan.newPicture)
                    TextSpan(
                      text: '  ${l.playerConvertedShort}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFC8CBD2),
                      ),
                    ),
                ],
              ),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Die Auswahl der Qualität als Fläche unten rechts über dem Knopf. Die Wahl gilt auf
/// diesem Gerät für alle Titel; [onPick] holt den Datenstrom neu.
Future<void> showQualityPanel(
  BuildContext context, {
  required MediaInfo media,
  required VoidCallback onPick,
}) => showDialog<void>(
  context: context,
  barrierColor: Colors.transparent,
  builder: (context) {
    final l = context.l;
    final settings = context.app.settings;
    final accent = context.skin.accent;
    final quality = [?media.resolution, ?media.hdr].join(' ');
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 32, 96),
          child: Material(
            color: const Color(0xE0121216),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Colors.white.withValues(alpha: .1)),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    Text(
                      l.playerQuality.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: Color(0xFFA6AAB3),
                      ),
                    ),
                    for (final height in qualitiesFor(media))
                      () {
                        final on = (settings.maxHeight ?? 0) == height;
                        return Material(
                          color: on
                              ? Colors.white.withValues(alpha: .05)
                              : Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: on
                                  ? accent
                                  : Colors.white.withValues(alpha: .08),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              Navigator.of(context).pop();
                              if (on) return;
                              settings.setMaxHeight(
                                height == 0 ? null : height,
                              );
                              onPick();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          qualityName(context, height),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                        Text(
                                          height == 0
                                              ? [
                                                  if (quality.isNotEmpty)
                                                    quality,
                                                  l.playerQualityDirect,
                                                ].join(' · ')
                                              : l.playerQualityConverted,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFFA6AAB3),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (on)
                                    Icon(Icons.check, size: 18, color: accent),
                                ],
                              ),
                            ),
                          ),
                        );
                      }(),
                    Text(
                      l.playerQualityNote,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: Color(0xFFA6AAB3),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  },
);
