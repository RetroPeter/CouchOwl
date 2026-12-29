import 'dart:ui' show Color;

import 'models.dart';

/// Eine Bibliothek des Servers (`/libraries`).
class Library {
  Library.fromJson(Json j)
    : id = j['id'] as int,
      name = j['name'] as String,
      kind = j['kind'] as String,
      path = j['path'] as String,
      titles = j['titles'] as int,
      scan = ScanReport.fromJson(j['scan'] as Json);

  final int id;
  final String name;

  /// `movies` oder `shows`
  final String kind;

  /// Ordner im Medienordner des Servers
  final String path;
  final int titles;
  final ScanReport scan;
}

/// Stand des letzten Einlesens.
class ScanReport {
  ScanReport.fromJson(Json j)
    : running = j['running'] as bool? ?? false,
      finished = j['finished'] as int?,
      titles = j['titles'] as int? ?? 0,
      files = j['files'] as int? ?? 0,
      unrecognized = j['unrecognized'] as int? ?? 0,
      unrecognizedNames = (j['unrecognized_names'] as List? ?? const [])
          .cast<String>(),
      ffprobe = j['ffprobe'] as bool? ?? false,
      error = j['error'] as String?;

  final bool running;
  final int? finished;
  final int titles;
  final int files;
  final int unrecognized;
  final List<String> unrecognizedNames;
  final bool ffprobe;

  /// `library_not_found`, `library_empty` oder ein anderer Fehler
  final String? error;
}

/// Film oder Serie in einer Liste (`/titles`).
class TitleSummary {
  TitleSummary.fromJson(Json j)
    : id = j['id'] as int,
      libraryId = j['library_id'] as int,
      isShow = j['kind'] == 'show',
      title = j['title'] as String,
      year = j['year'] as int?,
      age = j['age'] as int?,
      runtimeMin = j['runtime_min'] as int?,
      color = _color(j['color'] as String?),
      genres = (j['genres'] as List? ?? const []).cast<String>(),
      addedAt = j['added_at'] as int? ?? 0,
      hasPoster = j['has_poster'] as bool,
      hasBackdrop = j['has_backdrop'] as bool,
      hasPlot = j['has_plot'] as bool? ?? false,
      seen = j['seen'] as bool? ?? false,
      watchlist = j['watchlist'] as bool? ?? false,
      _videoWidth = j['video_width'] as int?,
      _videoHeight = j['video_height'] as int?;

  final int id;
  final int libraryId;
  final bool isShow;
  final String title;
  final int? year;

  /// Altersfreigabe in Jahren
  final int? age;
  final int? runtimeMin;

  /// Kräftigste Farbe des Plakats; danach färbt sich die Seite des Titels
  final Color? color;
  final List<String> genres;

  /// Seit wann der Server den Titel kennt (Sekunden seit 1970)
  final int addedAt;
  final bool hasPoster;
  final bool hasBackdrop;

  /// Ohne Beschreibung gilt der Titel als „ohne Metadaten“
  final bool hasPlot;

  /// Für das angemeldete Konto: Film gesehen, bei Serien alle Folgen
  final bool seen;
  final bool watchlist;
  final int? _videoWidth;
  final int? _videoHeight;

  /// Marke auf dem Plakat: „4K“, „HD“ oder keine (klein oder noch nicht gelesen).
  /// Breitbildfilme sind niedriger als 2160 Zeilen, deshalb zählt die Breite mit.
  String? get quality {
    final (width, height) = (_videoWidth ?? 0, _videoHeight ?? 0);
    if (width >= 3800 || height >= 2000) return '4K';
    if (width >= 1260 || height >= 700) return 'HD';
    return null;
  }

  /// „#RRGGBB“ vom Server; alles andere gilt als keine Farbe
  static Color? _color(String? hex) {
    final rgb = hex != null && hex.length == 7 && hex.startsWith('#')
        ? int.tryParse(hex.substring(1), radix: 16)
        : null;
    return rgb == null ? null : Color(0xFF000000 | rgb);
  }

  String get posterPath => '/titles/$id/poster';
  String get backdropPath => '/titles/$id/backdrop';
}

/// Alles zu einem Titel (`/titles/<id>`).
class TitleDetail extends TitleSummary {
  TitleDetail.fromJson(super.j)
    : originalTitle = j['original_title'] as String?,
      plot = j['plot'] as String?,
      tagline = j['tagline'] as String?,
      rating = (j['rating'] as num?)?.toDouble(),
      files = [
        for (final f in j['files'] as List) MediaFile.fromJson(f as Json),
      ],
      seasons = [
        for (final s in j['seasons'] as List) Season.fromJson(s as Json),
      ],
      super.fromJson();

  final String? originalTitle;
  final String? plot;
  final String? tagline;
  final double? rating;

  /// Fassungen eines Films; bei Serien leer
  final List<MediaFile> files;
  final List<Season> seasons;
}

class Season {
  Season.fromJson(Json j)
    : number = j['season'] as int,
      episodes = [
        for (final e in j['episodes'] as List) Episode.fromJson(e as Json),
      ];

  /// 0 = Specials
  final int number;
  final List<Episode> episodes;
}

class Episode {
  Episode.fromJson(Json j)
    : id = j['id'] as int,
      number = j['episode'] as int,
      name = j['name'] as String?,
      plot = j['plot'] as String?,
      aired = j['aired'] as String?,
      hasThumb = j['has_thumb'] as bool,
      files = [
        for (final f in j['files'] as List) MediaFile.fromJson(f as Json),
      ];

  final int id;
  final int number;
  final String? name;
  final String? plot;
  final String? aired;
  final bool hasThumb;
  final List<MediaFile> files;

  bool get seen => files.any((f) => f.seen);

  /// Die Datei, die abgespielt wird: eine angefangene, sonst die erste
  MediaFile? get file =>
      files.where((f) => f.positionS > 0).firstOrNull ?? files.firstOrNull;

  String get thumbPath => '/episodes/$id/thumb';
}

class MediaFile {
  MediaFile.fromJson(Json j)
    : id = j['id'] as int,
      name = j['name'] as String,
      size = j['size'] as int,
      positionS = (j['position_s'] as num?)?.toDouble() ?? 0,
      seen = j['seen'] as bool? ?? false,
      media = j['media'] == null
          ? null
          : MediaInfo.fromJson(j['media'] as Json);

  final int id;
  final String name;
  final int size;

  /// Stelle zum Fortsetzen in Sekunden; 0 = von vorn
  final double positionS;
  final bool seen;

  /// Anteil 0 bis 1, so weit die Länge bekannt ist
  double get progress {
    final length = media?.durationS ?? 0;
    return length > 0 ? (positionS / length).clamp(0, 1) : 0;
  }

  /// Fehlt, solange der Server die Datei noch nicht gelesen hat
  final MediaInfo? media;
}

/// Eine angefangene Datei für „Weiterschauen“ (`/continue`).
class Resume {
  Resume.fromJson(Json j)
    : fileId = j['file_id'] as int,
      titleId = j['title_id'] as int,
      positionS = (j['position_s'] as num).toDouble(),
      durationS = (j['duration_s'] as num?)?.toDouble(),
      episodeId = j['episode_id'] as int?,
      season = j['season'] as int?,
      episode = j['episode'] as int?,
      episodeName = j['episode_name'] as String?,
      hasThumb = j['has_thumb'] as bool? ?? false;

  final int fileId;
  final int titleId;
  final double positionS;
  final double? durationS;

  /// Bei Serien die Folge
  final int? episodeId;
  final int? season;
  final int? episode;
  final String? episodeName;
  final bool hasThumb;

  double get progress {
    final length = durationS ?? 0;
    return length > 0 ? (positionS / length).clamp(0, 1) : 0;
  }

  int? get minutesLeft => durationS == null
      ? null
      : ((durationS! - positionS) / 60).ceil().clamp(1, 100000);
}

/// Technische Daten einer Datei, kurz gefasst für die Anzeige.
class MediaInfo {
  MediaInfo.fromJson(Json j)
    : durationS = (j['duration_s'] as num?)?.toDouble(),
      _video = j['video'] as Json?,
      _audio = (j['audio'] as List).cast<Json>(),
      subtitles = [
        for (final s in (j['subtitles'] as List).cast<Json>())
          [
            languageName(s['language'] as String?) ?? s['title'] ?? s['codec'],
            if (s['forced'] == true) 'forced',
          ].join(' '),
      ];

  final double? durationS;
  final Json? _video;
  final List<Json> _audio;
  final List<String> subtitles;

  /// „4K“, „1080p“, „720p“ oder die Zeilenzahl. Breitbildfilme sind niedriger als
  /// 2160 Zeilen, deshalb zählt die Breite mit.
  String? get resolution {
    final v = _video;
    if (v == null) return null;
    final (width, height) = (v['width'] as int, v['height'] as int);
    if (width >= 3800 || height >= 2000) return '4K';
    if (width >= 1900 || height >= 1000) return '1080p';
    if (width >= 1260 || height >= 700) return '720p';
    return '${height}p';
  }

  String? get hdr => switch (_video?['hdr']) {
    'dolby_vision' => 'Dolby Vision',
    'hdr10' => 'HDR10',
    'hlg' => 'HLG',
    _ => null,
  };

  String? get videoCodec => (_video?['codec'] as String?)?.toUpperCase();

  /// z. B. „4K HEVC HDR10“
  String? get video =>
      _video == null ? null : [?resolution, ?videoCodec, ?hdr].join(' ');

  /// Die Spur, mit der die Datei startet
  Json? get _mainAudio => _audio.isEmpty
      ? null
      : _audio.firstWhere(
          (a) => a['default'] == true,
          orElse: () => _audio.first,
        );

  /// „5.1“, „Stereo“ … der Hauptspur
  String? get channels => switch (_mainAudio) {
    null => null,
    final a => _channels(a),
  };

  /// z. B. „Deutsch · EAC3 5.1“
  String? get mainAudio => switch (_mainAudio) {
    null => null,
    final a => [
      ?languageName(a['language'] as String?),
      _codecChannels(a),
    ].join(' · '),
  };

  /// je Spur z. B. „Deutsch AC3 5.1“
  List<String> get audio => [
    for (final a in _audio)
      [?languageName(a['language'] as String?), _codecChannels(a)].join(' '),
  ];

  static String _codecChannels(Json a) =>
      '${(a['codec'] as String).toUpperCase()} ${_channels(a)}';

  static String _channels(Json a) => switch (a['channels']) {
    1 => 'Mono',
    2 => 'Stereo',
    6 => '5.1',
    8 => '7.1',
    final n => '$n',
  };

  // shortcut: nur die häufigsten Sprachen ausgeschrieben, sonst das Kürzel der Datei.
  static String? languageName(String? code) => switch (code) {
    null => null,
    'ger' || 'deu' || 'de' => 'Deutsch',
    'eng' || 'en' => 'Englisch',
    'fre' || 'fra' || 'fr' => 'Französisch',
    'spa' || 'es' => 'Spanisch',
    'ita' || 'it' => 'Italienisch',
    'jpn' || 'ja' => 'Japanisch',
    final other => other,
  };
}
