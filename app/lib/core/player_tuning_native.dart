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
  }
}
