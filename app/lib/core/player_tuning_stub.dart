import 'package:media_kit/media_kit.dart';

/// Im Browser nichts zu tun: Dort puffert und wartet der Browser selbst.
Future<void> tunePlayer(
  Player player, {
  required int backBytes,
  required Duration wait,
  required Duration resumeAfter,
  int? diskBytes,
}) async {}

/// Im Browser verrät der Abspielkern das nicht.
Future<PlayerStats> playerStats(Player player) async => noStats;

/// Im Browser entpackt der Browser selbst; da gibt es nichts zurückzuholen.
Future<bool> decodesInHardware(Player player) async => false;
Future<bool> reviveHardwareDecoder(Player player) async => true;

typedef PlayerStats = ({int? speed, int? size, String? decoder, int? dropped});
const PlayerStats noStats = (
  speed: null,
  size: null,
  decoder: null,
  dropped: null,
);
