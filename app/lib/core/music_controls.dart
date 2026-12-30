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

/// Was ein laufender Film den Tasten anbietet (`MusicControls.showVideo`)
class VideoRemote {
  VideoRemote({required this.play, required this.pause, required this.seek});

  final VoidCallback play;
  final VoidCallback pause;
  final void Function(Duration) seek;
}

/// Verbindet den Musik-Player mit Benachrichtigung, Sperrbildschirm, Kontrollzentrum und
/// Kopfhörertasten. Aufbau wie der Hörbuch-Player in Cartarium. Läuft ein Film, steuern
/// dieselben Tasten ihn; die Musik ist dann beendet.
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
      _instance = MusicControls._().._follow(player);

  @visibleForTesting
  void detach() {
    _player?.removeListener(_update);
    _player?.onOpen = null;
    _player = null;
    if (identical(_instance, this)) _instance = null;
  }

  MusicPlayer? _player;
  QueueItem? _shown;

  /// Der laufende Film; solange es ihn gibt, gehen die Tasten an ihn
  VideoRemote? _video;
  String? _videoTitle;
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

  /// Ein Film beginnt: Die Musik endet, Tasten und Kontrollzentrum gehören dem Film.
  static Future<void> showVideo(VideoRemote remote) async {
    await MusicPlayer.instance.end();
    final controls = _instance;
    if (controls == null) return;
    controls._video = remote;
    controls._videoTitle = null;
    controls._sentPlaying = null;
  }

  /// Stand des Films für das System; nur was sich geändert hat, geht hinaus.
  static void updateVideo(
    VideoRemote remote, {
    required String title,
    required String subtitle,
    required bool playing,
    required Duration position,
    required Duration duration,
  }) {
    final controls = _instance;
    if (controls == null || !identical(controls._video, remote)) return;
    final heading = '$title\n$subtitle';
    final changed = heading != controls._videoTitle;
    if (changed) {
      controls._videoTitle = heading;
      controls.mediaItem.add(
        MediaItem(
          id: 'video',
          title: title,
          artist: subtitle.isEmpty ? null : subtitle,
          duration: duration > Duration.zero ? duration : null,
        ),
      );
    }
    controls._send(
      playing: playing,
      position: position,
      changed: changed,
      // Vor und zurück springen im Film; die Musik hat dafür Stücke
      controls: [
        MediaControl.rewind,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.fastForward,
      ],
    );
  }

  /// Der Film ist zu Ende oder geschlossen: Tasten und Kontrollzentrum werden frei.
  static void hideVideo(VideoRemote remote) {
    final controls = _instance;
    if (controls == null || !identical(controls._video, remote)) return;
    controls._video = null;
    controls._videoTitle = null;
    controls._sentPlaying = null;
    controls.playbackState.add(PlaybackState());
  }

  void _update() {
    final player = _player;
    if (player == null || _video != null) return;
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
    _send(
      playing: player.playing,
      position: player.position,
      changed: changed,
      controls: [
        MediaControl.skipToPrevious,
        if (player.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
    );
  }

  /// Der Player meldet die Stelle mehrmals pro Sekunde; ans System geht nur, was sich
  /// geändert hat: anderes Stück, Pause oder Spielen, ein Sprung
  void _send({
    required bool playing,
    required Duration position,
    required bool changed,
    required List<MediaControl> controls,
  }) {
    final expected = playing && _sentPlaying == true
        ? _sentPosition + DateTime.now().difference(_sentAt)
        : _sentPosition;
    final jumped = (position - expected).abs() > const Duration(seconds: 2);
    if (!changed && playing == _sentPlaying && !jumped) return;
    _sentPlaying = playing;
    _sentPosition = position;
    _sentAt = DateTime.now();
    playbackState.add(
      PlaybackState(
        controls: controls,
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: AudioProcessingState.ready,
        playing: playing,
        updatePosition: position,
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
    if (_video case final video?) return video.play();
    if (_player?.playing == false) await _player?.toggle();
  }

  @override
  Future<void> pause() async {
    if (_video case final video?) return video.pause();
    if (_player?.playing == true) await _player?.toggle();
  }

  @override
  Future<void> stop() async {
    if (_video case final video?) return video.pause();
    // Das X der Benachrichtigung beendet die Musik wirklich
    await _player?.end();
  }

  @override
  Future<void> skipToNext() async => _player?.next();

  @override
  Future<void> skipToPrevious() async => _player?.previous();

  @override
  Future<void> fastForward() async => _jump(const Duration(seconds: 10));

  @override
  Future<void> rewind() async => _jump(const Duration(seconds: -10));

  void _jump(Duration step) {
    final video = _video;
    if (video == null) return;
    final at =
        _sentPosition +
        (_sentPlaying == true
            ? DateTime.now().difference(_sentAt)
            : Duration.zero);
    video.seek(at + step);
  }

  @override
  Future<void> seek(Duration position) async {
    if (_video case final video?) return video.seek(position);
    final player = _player;
    if (player == null || player.duration <= Duration.zero) return;
    await player.seek(position.inMilliseconds / player.duration.inMilliseconds);
  }
}
