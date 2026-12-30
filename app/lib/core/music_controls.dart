import 'dart:async';
import 'dart:io' show File;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:dio/dio.dart' show ResponseType;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'music.dart';

/// Verbindet den Musik-Player mit Benachrichtigung, Sperrbildschirm, Kontrollzentrum und
/// Kopfhörertasten. Aufbau wie der Hörbuch-Player in Cartarium.
class MusicControls extends BaseAudioHandler {
  MusicControls._();

  static MusicControls? _instance;
  static const _system = MethodChannel('couchowl/system');
  static const _batteryAskedKey = 'music_battery_asked';

  /// Einmal beim Start der App. In Tests bleibt es aus: Dort gibt es kein Gerät.
  static Future<void> init() async {
    _instance = await AudioService.init(
      builder: MusicControls._,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'de.retropeter.couchowl.music',
        androidNotificationChannelName: 'CouchOwl',
        androidNotificationOngoing: true,
      ),
    );
    _instance!._follow(MusicPlayer.instance);
  }

  /// Für Tests: dieselbe Verbindung ohne den Dienst des Geräts
  @visibleForTesting
  factory MusicControls.following(MusicPlayer player) =>
      MusicControls._().._follow(player);

  @visibleForTesting
  void detach() {
    _player?.removeListener(_update);
    _player?.onOpen = null;
    _player = null;
  }

  MusicPlayer? _player;
  QueueItem? _shown;
  Api? _api;

  /// Was zuletzt ans System ging; das System rechnet die Stelle beim Spielen selbst weiter
  bool? _sentPlaying;
  Duration _sentPosition = Duration.zero;
  DateTime _sentAt = DateTime.now();
  bool _prepared = false;

  void _follow(MusicPlayer player) {
    _player = player;
    player.addListener(_update);
    player.onOpen = _prepare;
  }

  /// Vor dem ersten Stück: Audio-Sitzung für Musik und, unter Android, die Freigaben
  Future<void> _prepare(Api api) async {
    _api = api;
    if (_prepared) return;
    _prepared = true;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } on Object {
      // Ohne Sitzung spielt es trotzdem, nur nicht bei gesperrtem Bildschirm
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await _ask('notifications');
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_batteryAskedKey) ?? false) return;
    await prefs.setBool(_batteryAskedKey, true);
    await _ask('battery');
  }

  Future<void> _ask(String what) async {
    try {
      await _system.invokeMethod<void>(what);
    } on PlatformException {
      // Ohne Erlaubnis läuft die Musik trotzdem, nur ohne Steuerung außerhalb der App
    } on MissingPluginException {
      // Ältere Hauptseite der App ohne diesen Kanal
    }
  }

  void _update() {
    final player = _player;
    if (player == null) return;
    final item = player.current;
    if (item == null) {
      _shown = null;
      _sentPlaying = null;
      playbackState.add(PlaybackState());
      return;
    }
    final changed = !identical(item, _shown);
    if (changed) {
      _shown = item;
      unawaited(_showItem(item));
    }
    // Der Player meldet die Stelle mehrmals pro Sekunde; ans System geht nur, was sich
    // geändert hat: anderes Stück, Pause oder Spielen, ein Sprung
    final expected = player.playing && _sentPlaying == true
        ? _sentPosition + DateTime.now().difference(_sentAt)
        : _sentPosition;
    final jumped =
        (player.position - expected).abs() > const Duration(seconds: 2);
    if (!changed && player.playing == _sentPlaying && !jumped) return;
    _sentPlaying = player.playing;
    _sentPosition = player.position;
    _sentAt = DateTime.now();
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (player.playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: AudioProcessingState.ready,
        playing: player.playing,
        updatePosition: player.position,
      ),
    );
  }

  Future<void> _showItem(QueueItem item) async {
    final duration = item.track.durationS;
    MediaItem shown({Uri? art}) => MediaItem(
      id: 'track-${item.track.id}',
      title: item.track.title,
      artist: item.track.artist,
      album: item.album.name,
      duration: duration == null
          ? null
          : Duration(milliseconds: (duration * 1000).round()),
      artUri: art,
    );
    mediaItem.add(shown());
    final art = await _cover(item);
    // Inzwischen läuft schon ein anderes Stück
    if (art != null && identical(item, _shown)) mediaItem.add(shown(art: art));
  }

  /// Das Cover braucht die Anmeldung; das System lädt es deshalb aus einer Datei.
  Future<Uri?> _cover(QueueItem item) async {
    final api = _api;
    if (api == null || !item.album.hasCover || kIsWeb) return null;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/album-${item.album.id}.img');
      if (!await file.exists()) {
        final bytes = await api.request<List<int>>(
          'GET',
          item.album.coverPath,
          type: ResponseType.bytes,
        );
        await file.writeAsBytes(bytes, flush: true);
      }
      return file.uri;
    } on Object {
      return null; // ohne Cover spielt es trotzdem
    }
  }

  @override
  Future<void> play() async {
    if (_player?.playing == false) await _player?.toggle();
  }

  @override
  Future<void> pause() async {
    if (_player?.playing == true) await _player?.toggle();
  }

  @override
  Future<void> stop() => pause();

  @override
  Future<void> skipToNext() async => _player?.next();

  @override
  Future<void> skipToPrevious() async => _player?.previous();

  @override
  Future<void> seek(Duration position) async {
    final player = _player;
    if (player == null || player.duration <= Duration.zero) return;
    await player.seek(position.inMilliseconds / player.duration.inMilliseconds);
  }
}
