// Der Abspielkern im Browser kennt keine Einstellungen von mpv; dort bleibt es bei Puffer
// und Wartezeit des Browsers.
export 'player_tuning_stub.dart'
    if (dart.library.io) 'player_tuning_native.dart';
