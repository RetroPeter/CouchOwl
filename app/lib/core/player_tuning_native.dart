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

/// Puffer für eine Datei auf dem Gerät. Der Speicher liefert weit schneller, als der Film
/// braucht; ein großer Puffer füllte sich in Sekunden, und iOS beendete die App an ihrer
/// Speichergrenze (4,5 GB auf dem iPad Pro). 256 MB sind auf dem iPad erprobt.
const _localBytes = 256 * 1024 * 1024;

/// Kleiner wird der Puffer im Arbeitsspeicher nie
const _leastBytes = 64 * 1024 * 1024;

/// Was der Puffer beim Streamen belegen darf: [memoryBytes] im Arbeitsspeicher, oder auf dem
/// Gerät [disk], falls dort Platz war.
typedef BufferPlan = ({int memoryBytes, ({String dir, int bytes})? disk});

/// [memoryBytes]: Puffer im Arbeitsspeicher, wie eingestellt.
/// [backBytes]: mpv hielte fürs Zurückspulen sonst noch einmal so viel vor wie voraus.
/// [wait]: So lange wartet mpv auf eine Antwort; der Server antwortet bei einer Umwandlung
/// erst, wenn `ffmpeg` das erste Stück fertig hat.
/// [resumeAfter]: Nach einem Aussetzer spielt mpv erst weiter, wenn so viel geladen ist
/// (oder der Puffer voll ist); so gibt es seltener eine Pause statt Ruckeln im Sekundentakt.
/// [diskBytes]: Puffer in einer Datei auf dem Gerät statt im Arbeitsspeicher. Reicht der
/// Platz nicht, wird er kleiner oder bleibt bei [memoryBytes].
/// Die Größe des Puffers setzt erst [applyBuffer] vor jeder Datei.
Future<BufferPlan> tunePlayer(
  Player player, {
  required int memoryBytes,
  required int backBytes,
  required Duration wait,
  required Duration resumeAfter,
  int? diskBytes,
}) async {
  ({String dir, int bytes})? disk;
  if (player.platform case final NativePlayer native) {
    if (diskBytes != null) {
      disk = await _diskBuffer(diskBytes);
      if (disk != null) {
        await native.setProperty('demuxer-cache-dir', disk.dir);
        // Die Datei verschwindet gleich nach dem Anlegen aus dem Ordner; ihr Platz wird frei,
        // sobald der Player sie schließt, auch wenn die App abstürzt
        await native.setProperty('demuxer-cache-unlink-files', 'immediate');
      }
    }
    await native.setProperty('demuxer-max-back-bytes', '$backBytes');
    await native.setProperty('network-timeout', '${wait.inSeconds}');
    await native.setProperty('cache-pause-wait', '${resumeAfter.inSeconds}');
    // mpv liest übers Netz sonst in Stücken zu 128 KB; größere halten den Strom gleichmäßiger
    await native.setProperty('stream-buffer-size', '${4 * 1024 * 1024}');
  }
  return (memoryBytes: memoryBytes, disk: disk);
}

/// Setzt den Puffer für die nächste Datei: klein für eine Datei auf dem Gerät, sonst wie in
/// [plan]. Muss vor `open` laufen; mpv liest `cache-on-disk` beim Öffnen.
Future<void> applyBuffer(
  Player player,
  BufferPlan plan, {
  required bool local,
}) async {
  if (player.platform case final NativePlayer native) {
    final disk = local ? null : plan.disk;
    final bytes = local
        ? _localBytes
        : disk?.bytes ?? await _inMemory(plan.memoryBytes);
    await native.setProperty('cache-on-disk', disk == null ? 'no' : 'yes');
    await native.setProperty('demuxer-max-bytes', '$bytes');
  }
}

/// Puffer im Arbeitsspeicher: höchstens ein Viertel dessen, was iOS der App gerade noch
/// zugesteht. Auf dem iPad Pro (6 GB) sind das rund 1 GB; so viel lief dort beim Streamen
/// stabil. Android kennt keine solche feste Grenze und meldet nichts; dann gilt [wanted].
Future<int> _inMemory(int wanted) async {
  try {
    final left = await _storage.invokeMethod<int>('availableMemory');
    if (left == null) return wanted;
    return min(wanted, max(_leastBytes, left ~/ 4));
  } on Object {
    return wanted;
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

/// Hat der Player keinen Decoder fürs Bild mehr? So steht es nach der Rückkehr aus dem
/// Hintergrund auf iOS: `hwdec-current` ist leer oder unbekannt. Entpackt der Prozessor,
/// steht dort „no“; das ist kein Verlust.
Future<bool> decoderLost(Player player) async {
  if (player.platform case final NativePlayer native) {
    try {
      return (await native.getProperty('hwdec-current')).isEmpty;
    } on Object {
      return true;
    }
  }
  return false;
}

typedef PlayerStats = ({int? speed, int? size, String? decoder, int? dropped});
const PlayerStats noStats = (
  speed: null,
  size: null,
  decoder: null,
  dropped: null,
);

/// Verschiebt Untertitel aus einer eigenen Datei: Ein umgewandelter Datenstrom beginnt bei
/// null, die Datei zählt ab Filmbeginn.
Future<void> subtitleDelay(Player player, Duration delay) async {
  if (player.platform case final NativePlayer native) {
    await native.setProperty('sub-delay', '${delay.inMilliseconds / 1000}');
  }
}
