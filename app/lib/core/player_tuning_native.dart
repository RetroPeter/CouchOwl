import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';

const _storage = MethodChannel('couchowl/storage');

/// So viel bleibt auf dem Gerät immer frei
const _reserve = 2 * 1024 * 1024 * 1024;

/// Kleiner lohnt der Puffer auf dem Gerät nicht; dann bleibt er im Arbeitsspeicher
const _smallest = 1024 * 1024 * 1024;

/// Ordner und Größe für den Puffer auf dem Gerät: höchstens [wanted], und es bleiben 2 GB
/// frei. `null`: zu wenig Platz, oder das Gerät sagt nicht, wie viel frei ist.
Future<({String dir, int bytes})?> _diskBuffer(int wanted) async {
  try {
    final dir = Directory('${(await getTemporaryDirectory()).path}/puffer');
    await dir.create(recursive: true);
    final free = await _storage.invokeMethod<int>('freeBytes', dir.path);
    if (free == null) return null;
    final bytes = min(wanted, free - _reserve);
    return bytes < _smallest ? null : (dir: dir.path, bytes: bytes);
  } on Object {
    return null;
  }
}

/// [backBytes]: mpv hielte fürs Zurückspulen sonst noch einmal so viel vor wie voraus.
/// [wait]: So lange wartet mpv auf eine Antwort; der Server antwortet bei einer Umwandlung
/// erst, wenn `ffmpeg` das erste Stück fertig hat.
/// [resumeAfter]: Nach einem Aussetzer spielt mpv erst weiter, wenn so viel geladen ist
/// (oder der Puffer voll ist); so gibt es seltener eine Pause statt Ruckeln im Sekundentakt.
/// [diskBytes]: Puffer in einer Datei auf dem Gerät statt im Arbeitsspeicher. Reicht der
/// Platz nicht, wird er kleiner oder bleibt bei dem, was der Player schon hat.
Future<void> tunePlayer(
  Player player, {
  required int backBytes,
  required Duration wait,
  required Duration resumeAfter,
  int? diskBytes,
}) async {
  if (player.platform case final NativePlayer native) {
    if (diskBytes != null) {
      if (await _diskBuffer(diskBytes) case final disk?) {
        await native.setProperty('demuxer-cache-dir', disk.dir);
        // Die Datei verschwindet gleich nach dem Anlegen aus dem Ordner; ihr Platz wird frei,
        // sobald der Player sie schließt, auch wenn die App abstürzt
        await native.setProperty('demuxer-cache-unlink-files', 'immediate');
        await native.setProperty('cache-on-disk', 'yes');
        await native.setProperty('demuxer-max-bytes', '${disk.bytes}');
      }
    }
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

/// Ob mpv das Bild mit dem Grafikchip entpackt (`hwdec-current`: Name des Decoders, „no“ für
/// den Prozessor, leer oder unbekannt, wenn er keinen mehr hat).
Future<bool> decodesInHardware(Player player) async {
  if (player.platform case final NativePlayer native) {
    try {
      final name = await native.getProperty('hwdec-current');
      return name.isNotEmpty && name != 'no';
    } on Object {
      return false;
    }
  }
  return false;
}

/// iOS nimmt einer App im Hintergrund den Grafikchip, und mpv holt ihn nicht von selbst
/// zurück. Ein Wechsel von `hwdec` auf „no“ und zurück baut den Decoder neu auf, ohne die
/// Datei neu zu öffnen. `true`: Der Grafikchip entpackt danach wieder.
Future<bool> reviveHardwareDecoder(Player player) async {
  if (player.platform case final NativePlayer native) {
    if (await decodesInHardware(player)) return true;
    try {
      final wanted = await native.getProperty('hwdec');
      await native.setProperty('hwdec', 'no');
      await native.setProperty('hwdec', wanted.isEmpty ? 'auto' : wanted);
    } on Object {
      return false;
    }
    // Der neue Decoder meldet sich erst mit dem nächsten Bild
    await Future<void>.delayed(const Duration(seconds: 2));
    return decodesInHardware(player);
  }
  return true;
}

typedef PlayerStats = ({int? speed, int? size, String? decoder, int? dropped});
const PlayerStats noStats = (
  speed: null,
  size: null,
  decoder: null,
  dropped: null,
);
