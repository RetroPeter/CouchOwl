import 'package:flutter/foundation.dart';

import 'downloads_stub.dart' if (dart.library.io) 'downloads_native.dart';

/// Zustand eines Downloads
enum DownloadState { waiting, running, paused, done, failed }

/// Ein heruntergeladener oder ladender Titel. Was zum Abspielen ohne Server nötig ist,
/// steht hier: Name, Folge, Größe und der Ort der Datei.
class DownloadItem {
  const DownloadItem({
    required this.fileId,
    required this.titleId,
    required this.title,
    required this.isShow,
    required this.size,
    required this.name,
    this.season,
    this.episode,
    this.episodeName,
    this.state = DownloadState.waiting,
    this.progress = 0,
    this.speed = 0,
  });

  DownloadItem.fromJson(Map<String, dynamic> j)
    : fileId = j['file_id'] as int,
      titleId = j['title_id'] as int,
      title = j['title'] as String,
      isShow = j['show'] as bool? ?? false,
      size = j['size'] as int,
      name = j['name'] as String,
      season = j['season'] as int?,
      episode = j['episode'] as int?,
      episodeName = j['episode_name'] as String?,
      state = DownloadState.waiting,
      progress = 0,
      speed = 0;

  final int fileId;
  final int titleId;
  final String title;
  final bool isShow;
  final int size;

  /// Dateiname auf dem Server, für die Endung
  final String name;
  final int? season;
  final int? episode;
  final String? episodeName;
  final DownloadState state;

  /// 0 bis 1
  final double progress;

  /// Bytes je Sekunde, solange er lädt
  final double speed;

  Map<String, dynamic> toJson() => {
    'file_id': fileId,
    'title_id': titleId,
    'title': title,
    'show': isShow,
    'size': size,
    'name': name,
    'season': ?season,
    'episode': ?episode,
    'episode_name': ?episodeName,
  };

  DownloadItem copyWith({
    DownloadState? state,
    double? progress,
    double? speed,
  }) => DownloadItem(
    fileId: fileId,
    titleId: titleId,
    title: title,
    isShow: isShow,
    size: size,
    name: name,
    season: season,
    episode: episode,
    episodeName: episodeName,
    state: state ?? this.state,
    progress: progress ?? this.progress,
    speed: speed ?? this.speed,
  );
}

/// Downloads auf das Gerät. Nur in den Apps; im Browser gibt es nichts herunterzuladen.
abstract class Downloads extends ChangeNotifier {
  static final Downloads instance = createDownloads();

  /// Kann dieses Gerät herunterladen?
  bool get supported;

  /// Alle Downloads, neueste zuerst
  List<DownloadItem> get items;

  DownloadItem? of(int fileId) {
    for (final item in items) {
      if (item.fileId == fileId) return item;
    }
    return null;
  }

  /// Belegt auf dem Gerät (fertige und angefangene Downloads)
  int get usedBytes => items.fold(
    0,
    (sum, i) =>
        sum +
        (i.state == DownloadState.done
            ? i.size
            : (i.size * i.progress).round()),
  );

  /// Freier Platz auf dem Gerät; `null`, wenn das Gerät es nicht sagt
  Future<int?> freeBytes();

  /// Liest die bekannten Downloads und nimmt laufende wieder auf.
  Future<void> start();

  /// Nur im WLAN laden; Grenze in GB (0 = keine)
  Future<void> configure({required bool wifiOnly, required int limitGb});

  /// Beginnt einen Download über den signierten Link `url` (vollständige Adresse).
  Future<void> add(DownloadItem item, String url);

  /// Setzt einen pausierten Download dort fort, wo er stand
  Future<void> resume(int fileId);

  Future<void> remove(int fileId);
  Future<void> removeAll();

  /// Ort der fertigen Datei auf dem Gerät; `null`, wenn sie (noch) nicht da ist
  Future<String?> localPath(int fileId);
}
