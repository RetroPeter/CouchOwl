import 'dart:ui' show Color;

import 'package:flutter/widgets.dart' show StringCharacters;

import 'models.dart';

/// Eine Bibliothek des Servers (`/libraries`).
/// „#RRGGBB“ vom Server; alles andere gilt als keine Farbe
Color? colorFromHex(String? hex) {
  final rgb = hex != null && hex.length == 7 && hex.startsWith('#')
      ? int.tryParse(hex.substring(1), radix: 16)
      : null;
  return rgb == null ? null : Color(0xFF000000 | rgb);
}

class Library {
  Library.fromJson(Json j)
    : id = j['id'] as int,
      name = j['name'] as String,
      kind = j['kind'] as String,
      path = j['path'] as String,
      titles = j['titles'] as int,
      showPoster = j['show_poster'] as bool? ?? true,
      multiFile = j['multi_file'] as int? ?? 0,
      waitingFor = j['waiting_for'] as String?,
      scan = ScanReport.fromJson(j['scan'] as Json);

  final int id;
  final String name;

  /// `movies` oder `shows`
  final String kind;

  /// Ordner im Medienordner des Servers
  final String path;
  final int titles;

  /// Cover auf der Titelseite zeigen
  final bool showPoster;

  /// Filme mit mehr als einer Datei
  final int multiFile;

  /// Solange sie wartet: die Bibliothek, die gerade einliest
  final String? waitingFor;
  final ScanReport scan;
}

/// Stand des letzten Einlesens.
class ScanReport {
  ScanReport.fromJson(Json j)
    : running = j['running'] as bool? ?? false,
      waiting = j['waiting'] as bool? ?? false,
      finished = j['finished'] as int?,
      titles = j['titles'] as int? ?? 0,
      files = j['files'] as int? ?? 0,
      unrecognized = j['unrecognized'] as int? ?? 0,
      ffprobe = j['ffprobe'] as bool? ?? false,
      error = j['error'] as String?;

  final bool running;

  /// Angestoßen, aber eine andere Bibliothek liest gerade ein
  final bool waiting;
  final int? finished;
  final int titles;
  final int files;

  /// Übergangene Ordner und Dateien; die Liste holt [SkippedDialog]
  final int unrecognized;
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
      sortTitle = j['sort_title'] as String?,
      year = j['year'] as int?,
      age = j['age'] as int?,
      runtimeMin = j['runtime_min'] as int?,
      color = colorFromHex(j['color'] as String?),
      genres = (j['genres'] as List? ?? const []).cast<String>(),
      addedAt = j['added_at'] as int? ?? 0,
      hasPoster = j['has_poster'] as bool,
      hasBackdrop = j['has_backdrop'] as bool,
      hasPlot = j['has_plot'] as bool? ?? false,
      seen = j['seen'] as bool? ?? false,
      watchlist = j['watchlist'] as bool? ?? false,
      favorite = j['favorite'] as bool? ?? false,
      _videoWidth = j['video_width'] as int?,
      _videoHeight = j['video_height'] as int?;

  final int id;
  final int libraryId;
  final bool isShow;
  final String title;

  /// Danach sortiert die Bibliothek; fehlt er, gilt [title]
  final String? sortTitle;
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
  final bool favorite;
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
      premiered = j['premiered'] as String?,
      tmdbId = j['tmdb_id'] as String?,
      imdbId = j['imdb_id'] as String?,
      tvdbId = j['tvdb_id'] as String?,
      ratings = {
        for (final e in (j['ratings'] as Map? ?? const {}).entries)
          e.key as String: (e.value as num).toDouble(),
      },
      studios = (j['studios'] as List? ?? const []).cast<String>(),
      trailer = j['trailer'] as String?,
      locked = (j['locked'] as List? ?? const []).cast<String>().toSet(),
      posterFile = j['poster_file'] as String?,
      backdropFile = j['backdrop_file'] as String?,
      hasLogo = j['has_logo'] as bool? ?? false,
      youtubeTrailers = j['youtube_trailers'] as bool? ?? false,
      localTrailers = j['local_trailers'] as bool? ?? false,
      logoFile = j['logo_file'] as String?,
      autoNever = j['auto_never'] as bool? ?? false,
      folder = j['folder'] as String?,
      showPoster = j['show_poster'] as bool? ?? true,
      hasNfo = j['has_nfo'] as bool? ?? false,
      matched = j['matched'] as bool? ?? false,
      people = [
        for (final p in j['people'] as List? ?? const [])
          Person.fromJson(p as Json),
      ],
      extras = [
        for (final e in j['extras'] as List? ?? const [])
          Extra.fromJson(e as Json),
      ],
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
  final String? premiered;
  final String? tmdbId;
  final String? imdbId;
  final String? tvdbId;

  /// Bewertungen je Quelle: `tmdb`, `imdb`, `rt`, `metacritic`, `tvdb`
  final Map<String, double> ratings;
  final List<String> studios;

  /// Adresse des Trailers im Netz
  final String? trailer;

  /// Felder, die ein Abgleich nicht ändert
  final Set<String> locked;

  /// Name der Bilddatei neben dem Titel, wenn sie gerade als Cover oder Hintergrundbild gilt
  final String? posterFile;
  final String? backdropFile;

  /// Es gibt ein Logo (Schriftzug mit durchsichtigem Hintergrund)
  final bool hasLogo;

  /// Der Knopf „Trailer“ darf [trailer] aus dem Netz zeigen
  final bool youtubeTrailers;

  /// Der Knopf „Trailer“ darf Trailer-Dateien aus dem Ordner abspielen
  final bool localTrailers;
  final String? logoFile;

  /// Der automatische Abgleich lässt den Titel aus
  final bool autoNever;

  /// Nur für Admins: Ordner ab dem Medienordner, z. B. `Filme/Alien (1979)`
  final String? folder;

  /// Die Bibliothek zeigt das Cover auf der Titelseite
  final bool showPoster;
  final bool hasNfo;

  /// Schon einmal mit einer Quelle abgeglichen
  final bool matched;
  final List<Person> people;

  String get logoPath => '/titles/$id/logo';

  /// Trailer und Zusatzmaterial neben den Dateien
  final List<Extra> extras;

  List<Person> get cast => people.where((p) => p.kind == 'actor').toList();

  /// Regie, bei Serien die Erfinder
  String get directors => people
      .where((p) => p.kind == 'director' || p.kind == 'creator')
      .map((p) => p.name)
      .join(', ');

  /// Woher die Angaben stammen, z. B. „TMDB · OMDb · NFO“
  String get sourceNames => [
    if (tmdbId != null && matched) 'TMDB',
    if (tvdbId != null && matched && tmdbId == null) 'TheTVDB',
    if (ratings.keys.any(const {'imdb', 'rt', 'metacritic'}.contains)) 'OMDb',
    if (hasNfo) 'NFO',
  ].join(' · ');

  /// Fassungen eines Films; bei Serien leer
  final List<MediaFile> files;
  final List<Season> seasons;
}

/// Ein Mensch vor oder hinter der Kamera.
class Person {
  Person.fromJson(Json j)
    : kind = j['kind'] as String,
      name = j['name'] as String,
      role = j['role'] as String?,
      image = j['image'] as String?,
      episodes = j['episodes'] as int?;

  /// `actor`, `director`, `writer` oder `creator`
  final String kind;
  final String name;
  final String? role;

  /// Bei Serien: in so vielen Folgen dabei
  final int? episodes;

  /// Name des Bilds auf dem Server
  final String? image;

  String? get imagePath => image == null ? null : '/images/$image';

  /// „KR“ für Keanu Reeves, für den Kreis ohne Bild
  String get initials => name
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part.characters.first.toUpperCase())
      .join();
}

/// Trailer oder Zusatzmaterial neben einem Titel.
class Extra {
  Extra.fromJson(Json j)
    : id = j['id'] as int,
      isTrailer = j['kind'] == 'trailer',
      name = j['name'] as String,
      size = j['size'] as int;

  final int id;
  final bool isTrailer;
  final String name;
  final int size;
}

class Chapter {
  Chapter.fromJson(Json j)
    : startS = (j['start_s'] as num).toDouble(),
      title = j['title'] as String?;

  final double startS;
  final String? title;
}

class Season {
  Season.fromJson(Json j)
    : number = j['season'] as int,
      hasCover = j['has_cover'] as bool? ?? false,
      coverFile = j['cover_file'] as String?,
      episodes = [
        for (final e in j['episodes'] as List) Episode.fromJson(e as Json),
      ];

  /// 0 = Specials
  final int number;

  /// Die Staffel hat ein Cover: gewählt, im Ordner oder vom Abgleich geholt
  final bool hasCover;

  /// Name der Bilddatei im Ordner, wenn sie gerade als Cover gilt
  final String? coverFile;
  final List<Episode> episodes;

  String coverPath(int titleId) => '/titles/$titleId/seasons/$number/cover';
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
      isExtra = false,
      intro = switch (j['intro']) {
        [final num from, final num to] => (
          from: _seconds(from),
          to: _seconds(to),
        ),
        _ => null,
      },
      credits = switch (j['credits']) {
        final num at => _seconds(at),
        _ => null,
      },
      media = j['media'] == null
          ? null
          : MediaInfo.fromJson(j['media'] as Json);

  static Duration _seconds(num s) => Duration(milliseconds: (s * 1000).round());

  /// Ein Trailer oder Zusatzmaterial: spielt wie eine Datei, merkt sich aber keinen Stand.
  MediaFile.extra(Extra extra)
    : id = extra.id,
      name = extra.name,
      size = extra.size,
      positionS = 0,
      seen = false,
      isExtra = true,
      intro = null,
      credits = null,
      media = null;

  /// Vom Server erkannt: Intro von–bis und Beginn des Abspanns
  final ({Duration from, Duration to})? intro;
  final Duration? credits;

  final bool isExtra;

  /// Pfad auf dem Server, unter dem Karte, Datei und Stand liegen
  String get apiPath => isExtra ? '/extras/$id' : '/files/$id';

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
      container = j['container'] as String?,
      imageSubtitles = [
        for (final s in (j['subtitles'] as List).cast<Json>())
          const {
            'hdmv_pgs_subtitle',
            'dvd_subtitle',
            'dvb_subtitle',
          }.contains(s['codec']),
      ],
      _video = j['video'] as Json?,
      _audio = (j['audio'] as List).cast<Json>(),
      chapters = [
        for (final c in j['chapters'] as List? ?? const [])
          Chapter.fromJson(c as Json),
      ],
      externalSubtitles = [
        for (final s in (j['subtitles'] as List).cast<Json>())
          s['external'] == true,
      ],
      subtitles = [
        for (final s in (j['subtitles'] as List).cast<Json>())
          [
            languageName(s['language'] as String?) ?? s['title'] ?? s['codec'],
            if (s['forced'] == true) 'forced',
            if (s['sdh'] == true) 'SDH',
          ].join(' '),
      ];

  final double? durationS;

  /// Verpackung, wie ffprobe sie nennt: „matroska“, „mov“ …
  final String? container;
  final Json? _video;
  final List<Json> _audio;
  final List<String> subtitles;

  /// Je Untertitel: liegt er als Bild vor (Blu-ray, DVD)? Nur solche lassen sich einbrennen.
  final List<bool> imageSubtitles;

  /// Je Untertitel: eigene Datei neben dem Video statt Spur der Datei. Sie stehen hinter
  /// den Spuren; der Abspielkern sieht sie nicht im Datenstrom.
  final List<bool> externalSubtitles;
  final List<Chapter> chapters;

  /// Name des Bildformats, wie die Datei ihn nennt: „h264“, „hevc“ …
  String? get videoCodecId => _video?['codec'] as String?;
  int get videoHeight => _video?['height'] as int? ?? 0;

  /// Nummer der Spur, mit der die Datei startet; `null` ohne Ton
  int? get mainAudioIndex {
    if (_audio.isEmpty) return null;
    final marked = _audio.indexWhere((a) => a['default'] == true);
    return marked < 0 ? 0 : marked;
  }

  String? audioCodec(int index) =>
      index < _audio.length ? _audio[index]['codec'] as String? : null;

  /// Erste Tonspur in dieser Sprache (wie die Dateien sie nennen); `null`: keine
  int? audioIn(String language) {
    if (language.isEmpty) return null;
    final wanted = languageName(language);
    final i = _audio.indexWhere(
      (a) => languageName(a['language'] as String?) == wanted,
    );
    return i < 0 ? null : i;
  }

  /// Nummer (ab 1) und Kapitel an dieser Stelle; `null` ohne Kapitel
  (int, Chapter)? chapterAt(double seconds) {
    final index = chapters.lastIndexWhere((c) => c.startS <= seconds);
    return index < 0 ? null : (index + 1, chapters[index]);
  }

  /// „4K“, „1080p“, „720p“ oder „SD“. Breitbildfilme sind niedriger als
  /// 2160 Zeilen, deshalb zählt die Breite mit.
  String? get resolution {
    final v = _video;
    if (v == null) return null;
    final (width, height) = (v['width'] as int, v['height'] as int);
    if (width >= 3800 || height >= 2000) return '4K';
    if (width >= 1900 || height >= 1000) return '1080p';
    if (width >= 1260 || height >= 700) return '720p';
    return 'SD';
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

  /// je Spur z. B. „Deutsch · AC3 5.1“, so wie [mainAudio]
  List<String> get audioLines => [
    for (final a in _audio)
      [?languageName(a['language'] as String?), _codecChannels(a)].join(' · '),
  ];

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
