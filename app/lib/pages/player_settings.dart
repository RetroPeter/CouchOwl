import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/texts.dart';
import 'player_panels.dart';

/// Wie das Bild die Fläche füllt: ganz zu sehen, beschnitten oder verzerrt.
enum PlayerFit {
  auto(BoxFit.contain),
  fill(BoxFit.cover),
  stretch(BoxFit.fill);

  const PlayerFit(this.box);
  final BoxFit box;
}

/// Wählbare Geschwindigkeiten
const playerRates = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

/// „1×“, „1,25×“
String rateName(BuildContext context, double rate) {
  // Dezimalzeichen der Sprache: „1,25×“ auf Deutsch, „1.25×“ auf Englisch
  final number = NumberFormat.decimalPattern(
    Localizations.localeOf(context).toString(),
  ).format(rate);
  return '$number×';
}

String fitName(BuildContext context, PlayerFit fit) => switch (fit) {
  PlayerFit.auto => context.l.aspectAuto,
  PlayerFit.fill => context.l.aspectFill,
  PlayerFit.stretch => context.l.aspectStretch,
};

/// Das Menü „Einstellungen“ des Players: Seitenverhältnis, Geschwindigkeit, Qualität,
/// Wiederholen, Wiedergabeinformationen. Jede Zeile öffnet ihre eigene Auswahl an derselben
/// Stelle; fertig ist das Menü erst, wenn auch diese zu ist.
/// [quality] und [onQuality] fehlen, wenn der Server nicht umwandeln kann.
Future<void> showPlayerSettings(
  BuildContext context, {
  required PlayerFit fit,
  required double rate,
  required bool repeat,
  required String? quality,
  required ValueChanged<PlayerFit> onFit,
  required ValueChanged<double> onRate,
  required ValueChanged<bool> onRepeat,
  required Future<void> Function()? onQuality,
  required Future<List<(String, String)>> Function() info,
}) async {
  final l = context.l;
  // Die Auswahl, die nach dem Schließen dieses Menüs folgt
  Future<void> Function()? then;
  void next(BuildContext panel, Future<void> Function() open) {
    then = open;
    Navigator.of(panel).pop();
  }

  Future<void> choose<T extends Object>(
    String title,
    List<(T, String)> values,
    T current,
    ValueChanged<T> onPick,
  ) async {
    T? picked;
    await showPlayerPanel(
      context,
      (panel) => PlayerPanel(
        title: title,
        children: [
          for (final (value, name) in values)
            PlayerOption(
              title: name,
              selected: value == current,
              onTap: () {
                picked = value;
                Navigator.of(panel).pop();
              },
            ),
        ],
      ),
    );
    if (picked case final value?) onPick(value);
  }

  await showPlayerPanel(
    context,
    (panel) => PlayerPanel(
      title: l.settings,
      children: [
        PlayerOption(
          title: l.playerAspect,
          value: fitName(context, fit),
          onTap: () => next(
            panel,
            () => choose(
              l.playerAspect,
              [for (final f in PlayerFit.values) (f, fitName(context, f))],
              fit,
              onFit,
            ),
          ),
        ),
        PlayerOption(
          title: l.playerSpeed,
          value: rateName(context, rate),
          onTap: () => next(
            panel,
            () => choose(
              l.playerSpeed,
              [for (final r in playerRates) (r, rateName(context, r))],
              rate,
              onRate,
            ),
          ),
        ),
        if ((quality, onQuality) case (final quality?, final onQuality?))
          PlayerOption(
            title: l.playerQuality,
            value: quality,
            onTap: () => next(panel, onQuality),
          ),
        PlayerOption(
          title: l.playerRepeat,
          value: repeat ? l.repeatOn : l.repeatOff,
          onTap: () => next(
            panel,
            () => choose(
              l.playerRepeat,
              [(false, l.repeatOff), (true, l.repeatOn)],
              repeat,
              onRepeat,
            ),
          ),
        ),
        PlayerOption(
          title: l.playerInfo,
          value: '',
          onTap: () => next(panel, () async {
            final rows = await info();
            if (!context.mounted) return;
            await showPlayerPanel(
              context,
              (context) => PlayerPanel(
                title: l.playerInfo,
                note: l.infoSpeedNote,
                children: [
                  for (final (name, text) in rows)
                    PlayerOption(title: text, subtitle: name),
                ],
              ),
            );
          }),
        ),
      ],
    ),
  );
  await then?.call();
}
