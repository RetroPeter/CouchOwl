import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'api.dart';
import 'app_settings.dart' show Normalize;
import 'models.dart';

/// Ein Album der Musikbibliothek (`/music/albums`).
class Album {
  Album.fromJson(Json j)
    : id = j['id'] as int,
      name = j['name'] as String,
      artist = j['artist'] as String,
      year = j['year'] as int?,
      hasCover = j['has_cover'] as bool? ?? false,
      tracks = j['tracks'] as int? ?? 0,
      addedAt = j['added_at'] as int? ?? 0;

  final int id;
  final String name;
  final String artist;
  final int? year;
  final bool hasCover;
  final int tracks;
  final int addedAt;

  String get coverPath => '/music/albums/$id/cover';
}

class Track {
  Track.fromJson(Json j)
    : id = j['id'] as int,
      title = j['title'] as String,
      artist = j['artist'] as String,
      discNo = j['disc_no'] as int? ?? 1,
      trackNo = j['track_no'] as int?,
      durationS = (j['duration_s'] as num?)?.toDouble(),
      codec = j['codec'] as String?,
      trackGain = (j['track_gain'] as num?)?.toDouble(),
      albumGain = (j['album_gain'] as num?)?.toDouble();

  final int id;
  final String title;
  final String artist;
  final int discNo;
  final int? trackNo;
  final double? durationS;
  final String? codec;

  /// ReplayGain aus den Tags in dB
  final double? trackGain;
  final double? albumGain;

  /// Lautstärke 0 bis 1 nach ReplayGain. Lauter als die Vorlage geht nicht: just_audio
  /// kann nur leiser machen, leise Stücke bleiben also, wie sie sind.
  double volume(Normalize mode) {
    final gain = switch (mode) {
      Normalize.off => null,
      Normalize.track => trackGain ?? albumGain,
      Normalize.album => albumGain ?? trackGain,
    };
    return gain == null ? 1 : min(1, pow(10, gain / 20).toDouble());
  }
}

/// „3:59“
String trackClock(double? seconds) {
  if (seconds == null) return '';
  final total = seconds.round();
  return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
}

/// Ein Stück in der Warteschlange, mit seinem Album für Bild und Namen.
class QueueItem {
  const QueueItem(this.track, this.album);

  /// Ein Stück aus einer Liste (Playlist, Lieblingslieder): Das Album kennt nur Name und
  /// Nummer, das Cover holt die App wie sonst über die Nummer.
  QueueItem.fromList(Json j)
    : track = Track.fromJson(j),
      album = Album.fromJson({
        'id': j['album_id'],
        'name': j['album'],
        'artist': j['artist'],
        'has_cover': true,
      });

  final Track track;
  final Album album;
}

/// Wiederholen: aus, die ganze Warteschlange oder nur das laufende Stück
enum MusicRepeat { off, all, one }

/// Was den Ton tatsächlich abspielt. Tests setzen eine Attrappe ein: Der echte Kern
/// braucht das Gerät.
abstract class AudioEngine {
  Stream<Duration> get position;
  Stream<Duration> get duration;
  Stream<bool> get playing;
  Stream<bool> get completed;
  Future<void> open(String url, Map<String, String>? headers);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> setVolume(double volume);
  Future<void> dispose();
}

/// Musik läuft über just_audio wie die Hörbücher in Cartarium: Damit spielt sie auch bei
/// gesperrtem Bildschirm weiter. Filme bleiben bei media_kit.
// shortcut: iOS spielt mit just_audio kein OGG und kein Opus; solche Stücke bleiben dort
// stumm, bis der Server sie umwandelt
class _JustAudioEngine implements AudioEngine {
  final _player = AudioPlayer();

  @override
  Stream<Duration> get position => _player.positionStream;
  @override
  Stream<Duration> get duration =>
      _player.durationStream.map((d) => d ?? Duration.zero);
  @override
  Stream<bool> get playing => _player.playingStream;
  @override
  Stream<bool> get completed => _player.processingStateStream.map(
    (state) => state == ProcessingState.completed,
  );
  @override
  Future<void> open(String url, Map<String, String>? headers) =>
      _player.setAudioSource(AudioSource.uri(Uri.parse(url), headers: headers));
  // play() von just_audio endet erst mit dem Anhalten; der Player wartet nicht darauf
  @override
  Future<void> play() async => unawaited(_player.play());
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> seek(Duration to) => _player.seek(to);
  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);
  @override
  Future<void> dispose() => _player.dispose();
}

AudioEngine Function() audioEngineBuilder = _JustAudioEngine.new;

/// Der Musik-Player der App: eine Warteschlange, die über alle Seiten hinweg weiterläuft.
/// Benachrichtigung, Sperrbildschirm und Kontrollzentrum bedient [MusicControls].
class MusicPlayer extends ChangeNotifier {
  MusicPlayer._();

  static final instance = MusicPlayer._();

  AudioEngine? _engine;
  final _subscriptions = <StreamSubscription<Object?>>[];
  Api? _api;

  List<QueueItem> _queue = const [];
  int _index = 0;
  bool playing = false;
  bool shuffle = false;
  MusicRepeat repeat = MusicRepeat.off;

  /// Lautstärke angleichen; die App setzt das aus den Einstellungen
  Normalize normalize = Normalize.album;

  /// Nummern der Lieblingslieder des Kontos; [loadFavorites] füllt sie
  Set<int> favorites = {};
  bool _favoritesLoaded = false;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  String? error;

  /// Das laufende Stück ist dem Server schon als gehört gemeldet
  bool _heard = false;

  /// Vor jedem Stück: Die Steuerung außerhalb der App bereitet sich vor (Freigaben, Cover)
  Future<void> Function(Api api)? onOpen;

  List<QueueItem> get queue => _queue;
  QueueItem? get current => _index < _queue.length ? _queue[_index] : null;

  /// Was nach dem laufenden Stück kommt
  List<QueueItem> get upNext =>
      _index + 1 < _queue.length ? _queue.sublist(_index + 1) : const [];

  double get progress => duration > Duration.zero
      ? (position.inMilliseconds / duration.inMilliseconds).clamp(0, 1)
      : 0;

  AudioEngine _start() {
    final engine = audioEngineBuilder();
    void on<T>(Stream<T> stream, void Function(T) apply) => _subscriptions.add(
      stream.listen((value) {
        apply(value);
        notifyListeners();
      }),
    );
    on(engine.position, (v) {
      position = v;
      _reportHeard();
    });
    on(engine.duration, (v) => duration = v);
    on(engine.playing, (v) => playing = v);
    on(engine.completed, (done) {
      if (!done) return;
      if (repeat == MusicRepeat.one) {
        unawaited(engine.seek(Duration.zero).then((_) => engine.play()));
      } else {
        unawaited(next());
      }
    });
    return engine;
  }

  /// Spielt die Stücke ab [start]; ersetzt die Warteschlange.
  Future<void> playQueue(
    Api api,
    List<QueueItem> items, {
    int start = 0,
  }) async {
    if (items.isEmpty) return;
    _api = api;
    if (!_favoritesLoaded) {
      _favoritesLoaded = true;
      unawaited(loadFavorites(api));
    }
    _queue = List.of(items);
    if (shuffle) {
      final first = _queue.removeAt(start);
      _queue
        ..shuffle(Random())
        ..insert(0, first);
      start = 0;
    }
    _index = start;
    await _open();
  }

  Future<void> _open() async {
    final item = current;
    final api = _api;
    if (item == null || api == null) return;
    error = null;
    position = duration = Duration.zero;
    _heard = false;
    notifyListeners();
    try {
      await onOpen?.call(api);
      // Eine Karte nur für dieses Stück, wie beim Film
      final ticket =
          (await api.post<Json>('/tracks/${item.track.id}/ticket'))['ticket']
              as String;
      // Inzwischen ein anderes Stück gewählt
      if (!identical(current, item)) return;
      final url = '${api.baseUrl}/tracks/${item.track.id}/stream';
      final engine = _engine ??= _start();
      await engine.open(
        kIsWeb ? '$url?ticket=$ticket' : url,
        kIsWeb ? null : {'x-stream-ticket': ticket},
      );
      await engine.setVolume(item.track.volume(normalize));
      await engine.play();
    } on ApiException catch (e) {
      error = e.code;
      notifyListeners();
    }
  }

  /// Ab 30 Sekunden oder der Hälfte gilt ein Stück als gehört; daraus macht der Server
  /// „Für dich gemischt“. Geht die Meldung verloren, fehlt nur ein Eintrag.
  void _reportHeard() {
    final item = current;
    final api = _api;
    if (_heard || item == null || api == null || duration == Duration.zero) {
      return;
    }
    if (position >= const Duration(seconds: 30) || position * 2 >= duration) {
      _heard = true;
      unawaited(
        api
            .post<void>('/tracks/${item.track.id}/played')
            .then((_) {}, onError: (_) {}),
      );
    }
  }

  Future<void> toggle() async {
    final engine = _engine;
    if (engine == null) return;
    await (playing ? engine.pause() : engine.play());
  }

  Future<void> next() async {
    if (_index + 1 >= _queue.length) {
      // Am Ende von vorn, wenn alles wiederholt wird
      if (repeat == MusicRepeat.all && _queue.isNotEmpty) {
        _index = 0;
        return _open();
      }
      playing = false;
      notifyListeners();
      return;
    }
    _index++;
    await _open();
  }

  /// Zurück zum Anfang des Stücks; kurz nach dem Anfang zum Stück davor.
  Future<void> previous() async {
    if (position > const Duration(seconds: 3) || _index == 0) {
      await _engine?.seek(Duration.zero);
      return;
    }
    _index--;
    await _open();
  }

  Future<void> jumpTo(int queueIndex) async {
    if (queueIndex < 0 || queueIndex >= _queue.length) return;
    _index = queueIndex;
    await _open();
  }

  Future<void> seek(double fraction) async {
    await _engine?.seek(duration * fraction.clamp(0, 1));
  }

  /// Mischt, was nach dem laufenden Stück kommt, oder stellt nichts zurück: Die
  /// ursprüngliche Reihenfolge kennt nur das Album.
  void toggleShuffle() {
    shuffle = !shuffle;
    if (shuffle && _queue.length > _index + 2) {
      final rest = _queue.sublist(_index + 1)..shuffle(Random());
      _queue = [..._queue.sublist(0, _index + 1), ...rest];
    }
    notifyListeners();
  }

  /// Aus, alles, eins, aus …
  void cycleRepeat() {
    repeat = MusicRepeat.values[(repeat.index + 1) % MusicRepeat.values.length];
    notifyListeners();
  }

  /// Holt die Lieblingslieder des Kontos. Fehler lassen die bisherigen stehen.
  Future<void> loadFavorites(Api api) async {
    try {
      final list = await api.get<List<dynamic>>('/music/favorites');
      favorites = {for (final t in list) (t as Json)['id'] as int};
      notifyListeners();
    } on ApiException {
      // Das Herz zeigt dann den alten Stand
    }
  }

  /// Markiert ein Stück als Lieblingslied oder nimmt es heraus. Das Herz wechselt sofort;
  /// lehnt der Server ab, springt es zurück.
  Future<void> toggleFavorite(Api api, int trackId) async {
    final on = !favorites.contains(trackId);
    on ? favorites.add(trackId) : favorites.remove(trackId);
    notifyListeners();
    try {
      await api.put<void>('/tracks/$trackId/favorite', {'on': on});
    } on ApiException {
      on ? favorites.remove(trackId) : favorites.add(trackId);
      notifyListeners();
    }
  }

  /// Beendet die Musik ganz: Warteschlange leer, die Leiste verschwindet, Kopfhörertasten
  /// und Kontrollzentrum sind wieder frei (ein Film beginnt).
  Future<void> end() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    await _engine?.dispose();
    _engine = null;
    _queue = const [];
    _index = 0;
    playing = false;
    position = duration = Duration.zero;
    error = null;
    notifyListeners();
  }

  /// Beim Abmelden: nichts vom vorigen Konto läuft weiter.
  Future<void> stop() async {
    await end();
    _api = null;
    favorites = {};
    _favoritesLoaded = false;
    notifyListeners();
  }
}

/// Schlüssel eines Künstlernamens: ohne Groß/Klein, Leerzeichen und Satzzeichen. So sind
/// „a-ha“, „A-Ha“ und „A - HA“ ein Künstler; der Server fasst genauso zusammen.
String artistKey(String name) {
  final key = name.toLowerCase().replaceAll(
    RegExp(r'[^\p{L}\p{N}]', unicode: true),
    '',
  );
  return key.isEmpty ? name.trim().toLowerCase() : key;
}

/// Künstler der Alben mit der Zahl ihrer Alben, je unter der häufigsten Schreibweise
List<(String, int)> artistsOf(Iterable<Album> albums) {
  final spellings = <String, Map<String, int>>{};
  for (final album in albums) {
    final counts = spellings.putIfAbsent(artistKey(album.artist), () => {});
    counts[album.artist] = (counts[album.artist] ?? 0) + 1;
  }
  return [
    for (final counts in spellings.values)
      (
        counts.entries.reduce((a, b) => b.value > a.value ? b : a).key,
        counts.values.fold(0, (sum, n) => sum + n),
      ),
  ]..sort((a, b) => a.$1.toLowerCase().compareTo(b.$1.toLowerCase()));
}
