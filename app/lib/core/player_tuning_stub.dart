import 'package:media_kit/media_kit.dart';

/// Im Browser nichts zu tun: Dort puffert und wartet der Browser selbst.
Future<void> tunePlayer(
  Player player, {
  required int backBytes,
  required Duration wait,
  required Duration resumeAfter,
}) async {}
