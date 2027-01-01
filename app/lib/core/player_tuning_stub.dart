import 'package:media_kit/media_kit.dart';

typedef BufferPlan = ({int memoryBytes, ({String dir, int bytes})? disk});

/// Im Browser nichts zu tun: Dort puffert und wartet der Browser selbst.
Future<BufferPlan> tunePlayer(
  Player player, {
  required int memoryBytes,
  required int backBytes,
  required Duration wait,
  required Duration resumeAfter,
  int? diskBytes,
}) async => (memoryBytes: memoryBytes, disk: null);

/// Im Browser bestimmt der Browser den Puffer.
Future<void> applyBuffer(
  Player player,
  BufferPlan plan, {
  required bool local,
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
