import 'package:media_kit/media_kit.dart';

/// [backBytes]: mpv hielte fürs Zurückspulen sonst noch einmal so viel vor wie voraus.
/// [wait]: So lange wartet mpv auf eine Antwort; der Server antwortet bei einer Umwandlung
/// erst, wenn `ffmpeg` das erste Stück fertig hat.
/// [resumeAfter]: Nach einem Aussetzer spielt mpv erst weiter, wenn so viel geladen ist
/// (oder der Puffer voll ist); so gibt es seltener eine Pause statt Ruckeln im Sekundentakt.
Future<void> tunePlayer(
  Player player, {
  required int backBytes,
  required Duration wait,
  required Duration resumeAfter,
}) async {
  if (player.platform case final NativePlayer native) {
    await native.setProperty('demuxer-max-back-bytes', '$backBytes');
    await native.setProperty('network-timeout', '${wait.inSeconds}');
    await native.setProperty('cache-pause-wait', '${resumeAfter.inSeconds}');
    // mpv liest übers Netz sonst in Stücken zu 128 KB; größere halten den Strom gleichmäßiger
    await native.setProperty('stream-buffer-size', '${4 * 1024 * 1024}');
  }
}

/// Messwerte von mpv für die Wiedergabeinformationen; `null`, wo mpv es nicht weiß.
/// [speed]: wie schnell gerade geladen wird (Bytes je Sekunde); [size]: Größe der Datei;
/// [decoder]: womit das Bild entpackt wird („no“ heißt mit dem Prozessor);
/// [dropped]: verworfene Bilder, beim Entpacken und bei der Ausgabe zusammen.
Future<PlayerStats> playerStats(Player player) async {
  if (player.platform case final NativePlayer native) {
    Future<String?> text(String name) async {
      try {
        return await native.getProperty(name);
      } on Object {
        return null;
      }
    }

    Future<int?> number(String name) async =>
        int.tryParse(await text(name) ?? '');
    final (decoderDrops, outputDrops) = (
      await number('decoder-frame-drop-count'),
      await number('frame-drop-count'),
    );
    return (
      speed: await number('cache-speed'),
      size: await number('file-size'),
      decoder: switch (await text('hwdec-current')) {
        null || '' => null,
        final name => name,
      },
      dropped: decoderDrops == null && outputDrops == null
          ? null
          : (decoderDrops ?? 0) + (outputDrops ?? 0),
    );
  }
  return noStats;
}

typedef PlayerStats = ({int? speed, int? size, String? decoder, int? dropped});
const PlayerStats noStats = (
  speed: null,
  size: null,
  decoder: null,
  dropped: null,
);
