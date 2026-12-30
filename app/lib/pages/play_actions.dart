import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/playback.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import 'player_page.dart';

/// Was die Seiten rund um einen Titel auslösen können. Wer sie baut, lädt danach neu.
class TitleActions {
  const TitleActions({
    required this.play,
    required this.setSeen,
    required this.setWatchlist,
    required this.open,
    required this.edit,
    required this.match,
    required this.pictures,
    required this.trailer,
    required this.choice,
  });

  /// Fassung, Ton und Untertitel, wie sie auf der Seite vorgewählt sind
  final ValueNotifier<PlaybackChoice> choice;

  /// Spielt einen eigenen Auftrag: ein Kapitel, ein Extra
  final Future<void> Function(PlayRequest request) open;

  /// „Metadaten bearbeiten“ und „Online abgleichen“; nur für den Verwalter
  final Future<void> Function() edit;
  final Future<void> Function() match;

  /// „Bilder auswählen“: Cover und Hintergrundbild von Hand
  final Future<void> Function() pictures;

  /// Der Trailer neben dem Film, sonst der im Netz; `null`: Es gibt keinen
  final Future<void> Function()? trailer;

  /// Ohne Angabe geht es dort weiter, wo das Konto steht; [fromStart]: von vorn
  final Future<void> Function({int? fileId, bool random, bool fromStart}) play;

  /// Der ganze Titel, eine Staffel oder eine Datei (eine Folge)
  final Future<void> Function(bool seen, {int? season, int? fileId}) setSeen;
  final Future<void> Function(bool on) setWatchlist;
}

/// Zeigt einen Fehler des Servers kurz am unteren Rand.
void showError(BuildContext context, Object error) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(errorText(context, error))));
}

/// Lädt den Titel und spielt ihn ab. Für Stellen, die nur die Liste kennen.
Future<void> playTitle(
  BuildContext context,
  int titleId, {
  int? fileId,
  bool random = false,
}) async {
  try {
    final title = TitleDetail.fromJson(
      await context.app.session.api.get<Json>('/titles/$titleId'),
    );
    final request = requestFor(title, fileId: fileId, random: random);
    if (request == null || !context.mounted) return;
    await openPlayer(context, request);
  } on ApiException catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// Ändert etwas am Stand eines Titels (`seen`, `watchlist`); Fehler erscheinen am Rand.
Future<void> putTitleState(
  BuildContext context,
  int titleId,
  String what,
  Map<String, Object?> body,
) async {
  try {
    await context.app.session.api.put<void>('/titles/$titleId/$what', body);
  } on ApiException catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// Beschriftung des Abspielknopfs: „Abspielen“, „Fortsetzen“ oder „S2 F5 weiterschauen“.
String playLabel(BuildContext context, TitleDetail title) {
  final l = context.l;
  if (!title.isShow) {
    return title.files.any((f) => f.positionS > 5) ? l.resume : l.play;
  }
  final items = episodesOf(title);
  if (!items.any((i) => i.file.seen || i.file.positionS > 0)) return l.play;
  final next = items[nextIndex(items)];
  return l.continueEpisode(next.season ?? 0, next.episode?.number ?? 0);
}
