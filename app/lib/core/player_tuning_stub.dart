import 'package:media_kit/media_kit.dart';

/// Im Browser nichts zu tun: Dort puffert und wartet der Browser selbst.
Future<void> tunePlayer(
  Player player, {
  required int backBytes,
  required Duration wait,
  required Duration resumeAfter,
  int? diskBytes,
}) async {}

/// Im Browser lädt der Abspielkern keine Untertitel-Dateien.
Future<void> subtitleDelay(Player player, Duration delay) async {}

/// Im Browser verrät der Abspielkern das nicht.
Future<PlayerStats> playerStats(Player player) async => noStats;

/// Im Browser entpackt der Browser selbst; da geht nichts verloren.
Future<bool> decoderLost(Player player) async => false;

typedef PlayerStats = ({int? speed, int? size, String? decoder, int? dropped});
const PlayerStats noStats = (
  speed: null,
  size: null,
  decoder: null,
  dropped: null,
);
