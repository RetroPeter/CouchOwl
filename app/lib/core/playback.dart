import 'dart:math';
import 'dart:ui' show Color;

import 'media.dart';

/// Eine Datei in der Reihe des Players, mit dem, was er dazu anzeigt.
class PlayItem {
  const PlayItem(this.file, {this.season, this.episode});

  final MediaFile file;

  /// Bei Serien: Staffel und Folge
  final int? season;
  final Episode? episode;
}

/// Auf der Titelseite vorgewählt: Fassung, Tonspur und Untertitel. `null` heißt jeweils:
/// wie sonst (die angefangene Fassung, Spuren nach den Einstellungen).
class PlaybackChoice {
  const PlaybackChoice({this.fileId, this.audio, this.subtitle});

  final int? fileId;

  /// Nummer der Tonspur in der Datei
  final int? audio;

  /// Nummer des Untertitels in der Datei; [noSubtitle] heißt aus
  final int? subtitle;

  static const noSubtitle = -1;

  PlaybackChoice copyWith({int? fileId, int? audio, int? subtitle}) =>
      PlaybackChoice(
        fileId: fileId ?? this.fileId,
        audio: audio ?? this.audio,
        subtitle: subtitle ?? this.subtitle,
      );
}

/// Auftrag an den Player: ein Film oder die Folgen einer Serie ab [index].
class PlayRequest {
  const PlayRequest({
    required this.title,
    required this.plot,
    required this.color,
    required this.items,
    this.index = 0,
    this.startAt,
    this.audio,
    this.subtitle,
    this.titleId,
    this.favorite = false,
  });

  /// Der Titel, zu dem das Herz im Player gehört; fehlt bei Extras
  final int? titleId;
  final bool favorite;

  /// Vorgewählte Spuren für die erste Datei (siehe [PlaybackChoice])
  final int? audio;
  final int? subtitle;

  /// Die erste Datei beginnt hier statt an ihrer gemerkten Stelle (Sprung zu einem Kapitel)
  final Duration? startAt;

  /// Name des Films oder der Serie
  final String title;
  final String? plot;

  /// Farbe des Titels für den Player
  final Color? color;
  final List<PlayItem> items;
  final int index;
}

/// Alle Folgen einer Serie mit Datei, in Reihenfolge; Specials stehen am Ende.
List<PlayItem> episodesOf(TitleDetail title) => [
  for (final season in [
    ...title.seasons.where((s) => s.number > 0),
    ...title.seasons.where((s) => s.number == 0),
  ])
    for (final episode in season.episodes)
      if (episode.file case final file?)
        PlayItem(file, season: season.number, episode: episode),
];

/// Die Folge, mit der es weitergeht: eine angefangene, sonst die erste ungesehene nach
/// der zuletzt gesehenen, sonst die erste.
int nextIndex(List<PlayItem> items) {
  final started = items.indexWhere((i) => i.file.positionS > 0 && !i.file.seen);
  if (started >= 0) return started;
  final lastSeen = items.lastIndexWhere((i) => i.file.seen);
  final after = items.indexWhere((i) => !i.file.seen, lastSeen + 1);
  if (after >= 0) return after;
  return max(0, items.indexWhere((i) => !i.file.seen));
}

/// Der Auftrag für einen Titel. [fileId] wählt eine bestimmte Datei, [random] eine
/// zufällige Folge; sonst geht es dort weiter, wo das Konto steht. `null`: Es gibt
/// nichts abzuspielen.
PlayRequest? requestFor(
  TitleDetail title, {
  int? fileId,
  bool random = false,
  PlaybackChoice choice = const PlaybackChoice(),
  Duration? startAt,
}) {
  fileId ??= random ? null : choice.fileId;
  final items = title.isShow
      ? episodesOf(title)
      : [for (final file in title.files) PlayItem(file)];
  if (items.isEmpty) return null;
  final index = fileId != null
      ? items.indexWhere((i) => i.file.id == fileId)
      : random
      ? Random().nextInt(items.length)
      : title.isShow
      ? nextIndex(items)
      // Film mit mehreren Fassungen: die angefangene, sonst die erste
      : max(0, items.indexWhere((i) => i.file.positionS > 0));
  if (index < 0) return null;
  return PlayRequest(
    title: title.title,
    plot: title.plot,
    color: title.color,
    // Ein Film spielt nur die gewählte Fassung, eine Serie läuft zur nächsten Folge weiter
    items: title.isShow ? items : [items[index]],
    index: title.isShow ? index : 0,
    startAt: startAt,
    audio: choice.audio,
    subtitle: choice.subtitle,
    titleId: title.id,
    favorite: title.favorite,
  );
}
