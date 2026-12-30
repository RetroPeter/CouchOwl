import 'package:media_kit/media_kit.dart';

/// mpv hielte fürs Zurückspulen noch einmal so viel vor wie voraus.
Future<void> limitBackBuffer(Player player, int bytes) async {
  if (player.platform case final NativePlayer native) {
    await native.setProperty('demuxer-max-back-bytes', '$bytes');
  }
}
