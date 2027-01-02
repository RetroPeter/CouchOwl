import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:couchowl/core/app_info.dart';
import 'package:couchowl/core/app_settings.dart';
import 'package:couchowl/core/music.dart';
import 'package:couchowl/core/music_controls.dart';
import 'package:couchowl/core/playback.dart';
import 'package:couchowl/core/scope.dart';
import 'package:couchowl/widgets/ambient.dart' show PillTabs;
import 'package:couchowl/core/session.dart';
import 'package:couchowl/main.dart';
import 'package:couchowl/pages/now_playing.dart';
import 'package:couchowl/pages/now_playing_wide.dart';
import 'package:couchowl/pages/player_page.dart';
import 'package:couchowl/pages/trailer_sheet.dart';
import 'package:couchowl/widgets/setting_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ein echter kleiner Webserver in der Rolle unseres Servers, angemeldet als Verwalter.
/// Er merkt sich, was die App schickt.
class _Server {
  _Server._(this._http);
  final HttpServer _http;

  /// Methode, Pfad und Inhalt jeder ändernden Anfrage
  final sent = <(String, String, Object?)>[];

  /// Pfad und Angaben der Abfragen zum Abgleich und zur Bildauswahl des Films
  final asked = <(String, Map<String, String>)>[];
  List<Object> resume = [];
  bool favoriteFilm = false;

  /// Viele Darsteller für den Film: mehr, als die Übersicht zeigt
  int extraActors = 0;

  /// Schalter des Servers für den Knopf „Trailer“
  Map<String, Object?> trailers = {'youtube': true, 'local': true};
  Map<String, Object?>? personInfo = {
    'birthday': '1986-03-14',
    'deathday': '2021-10-09',
    'place': 'Sevilla, Spanien',
    'bio': 'Alba Ruiz wuchs in Sevilla auf.',
  };
  Map<String, Object?> loginPage = {
    'show_accounts': true,
    'show_wall': true,
    'wall_max_age': 12,
    'wall_min_titles': 10,
  };
  Map<String, Object?> preferences = {};
  Map<String, Object?> autoMatch = {
    'enabled': true,
    'by_id': true,
    'search': true,
    'tmdb': true,
    'tvdb': true,
    'omdb': true,
    'min_score': 80,
    'lead': 15,
    'fields': ['plot', 'cover'],
  };
  Set<String> locked = {'title'};

  /// Zusätzlich eine Musik-Bibliothek in der Liste
  bool music = false;
  Map<String, Object?> musicMatch = {
    'enabled': true,
    'by_id': true,
    'search': true,
    'musicbrainz': true,
    'audiodb': true,
    'fanart': true,
    'min_score': 80,
    'lead': 15,
    'fields': ['cover', 'year', 'genre', 'label', 'artist_info'],
  };

  /// Wie oft die Serie geladen wurde
  int showLoads = 0;

  /// Der Film hat ein Hintergrundbild: Dann sitzt sein Text auf Milchglas
  bool backdrop = false;

  /// Der Treffer beim Abgleich bringt ein Cover mit
  bool previewPoster = false;

  /// Umbenennen: Der Lauf ist gestartet bzw. wieder zurückgenommen
  bool renamed = false;
  bool renameUndone = false;

  /// Umbenennen: Sammelordner auflösen
  bool renameFlat = true;

  String get url => 'http://127.0.0.1:${_http.port}';

  static Future<_Server> start() async {
    final s = _Server._(await HttpServer.bind('127.0.0.1', 0));
    s._http.listen(s._answer);
    return s;
  }

  Future<void> close() => _http.close(force: true);

  Object? body(String method, String path) =>
      sent.lastWhere((s) => s.$1 == method && s.$2 == path).$3;

  Future<void> _answer(HttpRequest r) async {
    final text = await utf8.decodeStream(r);
    final path = r.uri.path.replaceFirst('/api/v1', '');
    final data = text.isEmpty ? null : jsonDecode(text);
    if (r.method != 'GET') sent.add((r.method, path, data));
    void json(Object data, [int status = 200]) => r.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(data));
    switch ((r.method, path)) {
      case ('GET', '/system'):
        json({
          'name': 'CouchOwl',
          'id': 'x',
          'version': '0.0.2',
          'setup_required': false,
          'transcode': true,
        });
      case ('GET', '/system/login-page'):
        json({'accounts': <Object>[], 'wall': <Object>[]});
      case ('GET', '/me'):
        json({
          'id': 1,
          'username': 'peter',
          'display_name': 'Peter',
          'is_admin': true,
        });
      case ('GET', '/me/preferences'):
        json(preferences);
      case ('PATCH', '/me/preferences'):
        preferences = {
          ...preferences,
          ...(data as Map).cast<String, Object?>(),
        };
        r.response.statusCode = 204;
      case ('GET' || 'PUT', '/settings/login-page'):
        loginPage = {...loginPage, ...?(data as Map?)?.cast<String, Object?>()};
        json(loginPage);
      case ('GET', '/libraries'):
        json([
          {
            'id': 1,
            'name': 'Filme',
            'kind': 'movies',
            'path': 'Filme',
            'titles': 1,
            'multi_file': 1,
            'scan': {'running': false, 'finished': 1, 'unrecognized': 2},
          },
          if (music)
            {
              'id': 2,
              'name': 'Musik',
              'kind': 'music',
              'path': 'Musik',
              'titles': 0,
              'multi_file': 0,
              'scan': {'running': false, 'finished': 1, 'unrecognized': 0},
            },
        ]);
      case ('GET', '/libraries/1/multi-file'):
        json([
          {
            'id': 7,
            'title': 'Rostrot',
            'year': 2022,
            'files': ['Rostrot - 1080p.mkv', 'Rostrot - 4K.mkv'],
          },
        ]);
      case ('GET', '/libraries/1/skipped'):
        json([
          {'path': 'Gesperrt (2020)', 'reason': 'unreadable'},
          {'path': 'Sammlung/Scheibe', 'reason': 'disc'},
        ]);
      case ('GET', '/people'):
        json({
          'titles': [
            {
              'id': 7,
              'kind': 'movie',
              'title': 'Rostrot',
              'year': 2022,
              'job': 'actor',
              'role': 'Inés',
              'has_poster': false,
            },
            {
              'id': 8,
              'kind': 'movie',
              'title': 'Kupfermond',
              'year': 2021,
              'job': 'actor',
              'role': 'Lena',
              'has_poster': false,
            },
            {
              'id': 9,
              'kind': 'show',
              'title': 'Nordlicht',
              'year': 2023,
              'job': 'actor',
              'role': 'Ida',
              'episodes': 12,
              'has_poster': false,
            },
          ],
          'albums': [
            {'id': 4, 'name': 'Blaue Stunde', 'year': 2021, 'has_cover': false},
          ],
          if (personInfo != null) 'info': personInfo,
        });
      case ('GET', '/titles/9'):
        showLoads++;
        Map<String, Object?> episode(int id, {required bool seen}) => {
          'id': id,
          'episode': id % 10,
          'name': 'Folge $id',
          'plot': id == 22 ? 'Eine Nacht im Spiegelkabinett.' : null,
          'aired': null,
          'has_thumb': false,
          'files': [
            {
              'id': id,
              'name': '$id.mkv',
              'size': 1,
              'position_s': 0,
              'seen': seen,
              'media': null,
            },
          ],
        };
        json({
          ..._film,
          'id': 9,
          'kind': 'show',
          'title': 'Nordlicht',
          'poster_file': 'folder.jpg',
          'has_poster': true,
          'people': <Object>[],
          'extras': [
            {'id': 5, 'kind': 'extra', 'name': 'Am Set', 'size': 2000},
          ],
          'files': <Object>[],
          'seasons': [
            {
              'season': 1,
              'has_cover': false,
              'episodes': [episode(11, seen: true), episode(12, seen: true)],
            },
            {
              'season': 2,
              'has_cover': false,
              'episodes': [episode(21, seen: true), episode(22, seen: false)],
            },
          ],
        });
      case ('GET', '/titles/9/images'):
        json({
          'pictures': [
            {
              'source': 'tvdb',
              'url': 'https://img/s${r.uri.queryParameters['season']}.jpg',
              'preview': 'https://img/small.jpg',
              'language': 'de',
              'width': 1000,
              'height': 1500,
            },
          ],
          'errors': <Object>[],
        });
      case ('POST', '/titles/9/images'):
        r.response.statusCode = 204;
      case ('GET', '/titles/7/images'):
        asked.add((path, r.uri.queryParameters));
        json({
          'pictures': [
            for (final (name, language) in [('a', 'de'), ('b', null)])
              {
                'source': 'tmdb',
                'url': 'https://img/$name.jpg',
                'preview': 'https://img/small-$name.jpg',
                'language': language,
                'width': 2000,
                'height': 3000,
              },
          ],
          'errors': [
            {'source': 'tvdb', 'code': 'invalid_key'},
          ],
        });
      case ('POST', '/titles/7/images'):
        r.response.statusCode = 204;
      case ('GET', '/titles'):
        json([
          {..._film, 'favorite': favoriteFilm},
        ]);
      case ('GET', '/music/favorites'):
        json([
          {
            'id': 11,
            'title': 'Spiegelsee',
            'artist': 'Vektor 84',
            'album_id': 1,
            'album': 'Blaue Stunde',
            'duration_s': 239.0,
            'codec': 'flac',
          },
        ]);
      case ('PUT', '/tracks/11/favorite') || ('PUT', '/tracks/12/favorite'):
        r.response.statusCode = 204;
      case ('GET', '/music/playlists'):
        json([
          {'id': 5, 'name': 'Autofahrt', 'count': 1},
        ]);
      case ('GET', '/continue'):
        json(resume);
      case ('DELETE', '/continue/7'):
        resume = [];
        r.response.statusCode = 204;
      case ('GET', '/titles/7'):
        json({
          ..._film,
          'has_backdrop': backdrop,
          'plot': 'Ein Kopfgeld und eine Wüste.',
          'rating': 7.4,
          'ratings': {'tmdb': 7.4, 'imdb': 7.1, 'rt': 83.0},
          'studios': ['Kaltwerk Film'],
          'trailer': 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
          'youtube_trailers': trailers['youtube'],
          'folder': 'Filme/Rostrot (2022)',
          'local_trailers': trailers['local'],
          'locked': locked.toList(),
          'has_nfo': true,
          'matched': true,
          'tmdb_id': '603',
          'people': [
            {
              'kind': 'director',
              'name': 'Mara Holt',
              'role': null,
              'image': null,
            },
            {
              'kind': 'actor',
              'name': 'Jonas Kessler',
              'role': 'Cole',
              'image': null,
            },
            {
              'kind': 'actor',
              'name': 'Alba Ruiz',
              'role': 'Inés',
              'image': null,
            },
            for (var i = 1; i <= extraActors; i++)
              {
                'kind': 'actor',
                'name': 'Statist $i',
                'role': null,
                'image': null,
              },
          ],
          'extras': [
            {'id': 5, 'kind': 'trailer', 'name': 'Trailer', 'size': 1000},
            {'id': 6, 'kind': 'extra', 'name': 'Am Set', 'size': 2000},
          ],
          'files': [
            {
              'id': 3,
              'name': 'Rostrot.mkv',
              'size': 4000,
              'position_s': 0,
              'seen': false,
              'media': {
                'duration_s': 6720.0,
                'video': {'codec': 'hevc', 'width': 3840, 'height': 1600},
                'audio': [
                  {
                    'codec': 'eac3',
                    'channels': 6,
                    'language': 'de',
                    'default': true,
                  },
                  {'codec': 'ac3', 'channels': 6, 'language': 'en'},
                ],
                'subtitles': [
                  {'codec': 'subrip', 'language': 'de'},
                ],
                'chapters': [
                  {'start_s': 0.0, 'title': 'Aufbruch'},
                  {'start_s': 1230.0, 'title': null},
                ],
              },
            },
          ],
          'seasons': <Object>[],
        });
      case ('GET', '/settings/metadata'):
        json(_sources);
      case ('PUT', '/settings/metadata'):
        json({..._sources, 'omdb_key_set': true});
      case ('GET', '/settings/media-images'):
        json({'enabled': false});
      case ('GET', '/settings/media-images/preview'):
        json({'write': 4812, 'overwrite': 1730, 'delete': 612});
      case ('PUT', '/settings/media-images'):
        json({'enabled': true});
      case ('GET', '/maintenance/cleanup'):
        json([
          {
            'id': 'text',
            'count': 2,
            'bytes': 2048,
            'files': ['Filme/A/Info.txt', 'Filme/B/x.txt'],
          },
          {'id': 'web', 'count': 0, 'bytes': 0, 'files': <Object>[]},
          {
            'id': 'images',
            'count': 1,
            'bytes': 1048576,
            'files': ['Filme/A/banner.jpg'],
          },
        ]);
      case ('POST', '/maintenance/cleanup'):
        json(<String, Object>{}, 202);
      case ('GET', '/maintenance/cleanup/result'):
        json({
          'deleted': 2,
          'bytes': 2048,
          'failed': [
            {'path': 'Musik/A/desktop.ini', 'reason': 'no_permission'},
          ],
          'failed_count': 1,
        });
      case ('GET', '/tasks/log'):
        json([
          {
            'id': 3,
            'action': 'file_not_deleted',
            'detail': {'path': 'Musik/A/desktop.ini', 'reason': 'read_only'},
            'created_at': 1767340800,
          },
          {
            'id': 2,
            'action': 'task_failed',
            'detail': {
              'task': 'auto_match',
              'error': 'rate_limited:musicbrainz',
              'done': 4,
              'total': 9,
            },
            'created_at': 1767340700,
          },
          {
            'id': 1,
            'action': 'task_started',
            'detail': {'task': 'scan'},
            'created_at': 1767340600,
          },
        ]);
      case ('POST', '/settings/metadata/test'):
        json([
          {'source': 'tmdb', 'status': 'ok'},
          {'source': 'tvdb', 'status': 'ok'},
          {'source': 'omdb', 'status': 'invalid_key'},
        ]);
      case ('GET', '/titles/7/match'):
        asked.add((path, r.uri.queryParameters));
        json({
          'query': 'Rostrot',
          'candidates': [
            {
              'source': 'tmdb',
              'id': '603',
              'title': 'Rostrot',
              'year': 2022,
              'image': null,
            },
            {
              'source': 'omdb',
              'id': 'tt1',
              'title': 'Rostrot – Der Film',
              'year': 1998,
              'image': null,
            },
          ],
          'errors': <Object>[],
          'any_source': true,
        });
      case ('GET', '/titles/7/match/tmdb/603'):
        json({
          'source': 'tmdb',
          'id': '603',
          'tmdb_id': '603',
          if (previewPoster) 'poster': 'https://img/neu.jpg',
          'title': 'Rostrot – Drei Tage',
          'year': 2022,
          'plot': 'Drei Tage bis zur Grenze.',
          'genres': ['Western', 'Drama'],
          'studios': ['Kaltwerk Film'],
          'ratings': {'tmdb': 7.6},
          'people': <Object>[],
          'episodes': 0,
        });
      case ('POST', '/titles/7/match'):
        json({'file_written': true});
      case ('PATCH', '/titles/7'):
        locked = ((data as Map)['locked'] as List).cast<String>().toSet();
        json({'file_written': true});
      case ('GET', '/search'):
        json({
          'titles': [
            {
              'id': 7,
              'kind': 'movie',
              'title': 'Rostrot',
              'year': 2022,
              'has_poster': false,
            },
          ],
          'episodes': <Object>[],
          'people': [
            {
              'name': 'Jonas Kessler',
              'kind': 'actor',
              'titles': 1,
              'title_id': 7,
              'image': null,
            },
          ],
          'albums': <Object>[],
          'tracks': [
            {
              'id': 11,
              'album_id': 1,
              'title': 'Rost und Regen',
              'artist': 'Vektor 84',
              'album': 'Blaue Stunde',
              'has_cover': false,
            },
          ],
        });
      case ('GET', '/music/albums'):
        json([_album]);
      case ('GET', '/music/albums/1'):
        json({
          ..._album,
          'tracks_list': [
            {
              'id': 11,
              'title': 'Spiegelsee',
              'artist': 'Vektor 84',
              'disc_no': 1,
              'track_no': 1,
              'duration_s': 239.0,
              'codec': 'flac',
            },
            {
              'id': 12,
              'title': 'Neonfluss',
              'artist': 'Vektor 84',
              'disc_no': 1,
              'track_no': 2,
              'duration_s': 252.0,
              'codec': 'flac',
            },
          ],
        });
      case ('GET', '/music/albums/1/match'):
        json({
          'query': 'Blaue Stunde',
          'candidates': [
            {
              'source': 'musicbrainz',
              'id': 'mb1',
              'title': 'Blaue Stunde',
              'artist': 'Vektor 84',
              'year': 2024,
              'tracks': 2,
              'info': 'DE · Digital Media',
              'image': null,
              'score': 100,
            },
            {
              'source': 'audiodb',
              'id': '7',
              'title': 'Blaue Stunde Live',
              'artist': 'Vektor 84',
              'year': 2019,
              'tracks': null,
              'info': null,
              'image': null,
              'score': 45,
            },
          ],
          'errors': <Object>[],
          'any_source': true,
        });
      case ('GET', '/music/albums/1/match/musicbrainz/mb1'):
        json({
          'source': 'musicbrainz',
          'id': 'mb1',
          'title': 'Blaue Stunde',
          'artist': 'Vektor 84',
          'year': 2024,
          'genres': ['Synthwave'],
          'label': 'Nachtlabel',
          'cover': null,
          'tracks': [
            {
              'disc': 1,
              'number': 1,
              'title': 'Spiegelsee',
              'duration_s': 239.0,
            },
            {'disc': 1, 'number': 2, 'title': 'Neonfluss', 'duration_s': 252.0},
          ],
        });
      case ('POST', '/music/albums/1/match'):
        r.response.statusCode = 204;
      case ('GET', '/music/artist'):
        json({
          'name': 'Vektor 84',
          'info': {
            'country': 'Deutschland',
            'genre': 'Synthwave',
            'formed': 2019,
            'bio': 'Synthwave aus dem Norden.',
            'bio_source': 'TheAudioDB',
            'has_photo': false,
            'has_backdrop': false,
            'has_logo': false,
          },
          'albums': [_album],
        });
      case ('GET', '/tracks/11/lyrics'):
        json({
          'text': '[00:00.00]Aus dem Netz\n[09:00.00]Viel später',
          'synced': true,
          'source': 'lrclib',
        });
      case ('POST', '/tracks/11/ticket') || ('POST', '/tracks/12/ticket'):
        json({'ticket': 'karte', 'expires_in': 100});
      case ('GET', '/tasks'):
        json([
          {
            'id': 'scan',
            'running': false,
            'finished': 5,
            'done': 2,
            'total': 2,
            'skipped': 0,
          },
          {
            'id': 'files',
            'running': false,
            'done': 0,
            'total': 0,
            'skipped': 0,
          },
          {
            'id': 'auto_match',
            'running': false,
            'finished': 5,
            'done': 40,
            'total': 40,
            'skipped': 3,
          },
          {
            'id': 'ratings',
            'running': false,
            'finished': 5,
            'done': 1000,
            'total': 3800,
            'skipped': 0,
            'error': 'omdb_limit',
          },
          {
            'id': 'rename',
            'running': false,
            'finished': 5,
            'done': 409,
            'total': 409,
            'skipped': 0,
          },
          {
            'id': 'cleanup',
            'running': false,
            'finished': 6,
            'done': 7,
            'total': 7,
            'skipped': 0,
          },
          {
            'id': 'refresh',
            'running': false,
            'done': 0,
            'total': 0,
            'skipped': 0,
          },
        ]);
      case ('POST', '/tasks/files' || '/tasks/refresh'):
        r.response.statusCode = 202;
      case ('GET', '/rename'):
        json({
          'scan': {'running': false, 'done': 3, 'total': 3, 'error': null},
          // Nach einem Lauf ist die Vorschau verbraucht
          'plan': renamed
              ? null
              : {
                  'id': 'plan-1',
                  'titles': 4,
                  'files': 55,
                  'unmatched': 231,
                  'flat': renameFlat,
                  'collections': [
                    {
                      'path': 'Filme/Der Herr der Ringe Sammlung',
                      'titles': 2,
                      'left': <String>[],
                      'left_count': 0,
                    },
                    {
                      'path': 'Filme/Sammlung Lose',
                      'titles': 0,
                      'left': ['Anderer Film.mkv'],
                      'left_count': 1,
                    },
                  ],
                  'items': [
                    {
                      'id': 41,
                      'kind': 'movie',
                      'library': 'Filme',
                      'parent': '',
                      'old': 'Kevin allein zuhaus (1990)',
                      'new': 'Kevin - Allein zu Haus (1990)',
                      'files': 4,
                      'sample': {'old': 'kevin.mkv', 'new': 'Kevin.mkv'},
                    },
                    {
                      'id': 42,
                      'kind': 'movie',
                      'library': 'Filme',
                      'parent': 'Jean Paul Belmondo Sammlung',
                      'old': 'Belmondo - Der Profi',
                      'new': 'Der Profi (1981)',
                      'files': 1,
                      'sample': null,
                    },
                    {
                      'id': 43,
                      'kind': 'show',
                      'library': 'Serien',
                      'parent': '',
                      'old': 'Die Nachbarn',
                      'new': 'Die Nachbarn (2005 - )',
                      'files': 48,
                      'sample': {
                        'old': 'Season 1/die.nachbarn.s01e02.mkv',
                        'new': 'Staffel 01/S01E02 - Der Umzug.mkv',
                      },
                    },
                    {
                      'id': 44,
                      'kind': 'movie',
                      'library': 'Filme',
                      'parent': 'Der Herr der Ringe Sammlung',
                      'old': 'Der Herr der Ringe (1) - Die Gefährten (2001)',
                      'new': 'Der Herr der Ringe - Die Gefährten (2001)',
                      'files': 2,
                      'sample': null,
                      'merged': ['Die Gefährten (Regrade)'],
                      'into': null,
                      'leaves': true,
                      'loose': false,
                    },
                  ],
                  'skipped': [
                    {
                      'reason': 'same_name',
                      'title': 'Alien 1 (1979)',
                      'path': 'Filme/Alien (1979)',
                    },
                    {
                      'reason': 'playing',
                      'title': 'Baby Driver',
                      'path': 'Filme/Baby Driver (2017)',
                    },
                    {
                      'id': 51,
                      'reason': 'duplicate',
                      'title': 'Rio Bravo',
                      'path': 'Filme/Rio Bravo (1959)',
                      'other': 'Filme/Western Sammlung/Rio Bravo',
                    },
                    {
                      'id': 52,
                      'reason': 'episode_kept',
                      'title': 'Arielle',
                      'path':
                          'Serien/Arielle (1992)/Staffel 1/S01E01 [480p].mkv',
                    },
                  ],
                },
          'report': renameUndone
              ? {
                  'run': 7,
                  'undone': 1,
                  'skipped': ['Filme/Sammlung/Der Profi (1981)'],
                }
              : null,
        });
      case ('POST', '/rename/scan'):
        r.response.statusCode = 202;
      case ('GET', '/rename/options'):
        json({'flat': renameFlat});
      case ('PUT', '/rename/options'):
        renameFlat = false;
        json({'flat': false});
      case ('GET', '/rename/titles/41'):
        json({
          'rows': [
            {
              'old': 'Filme/Kevin allein zuhaus (1990)',
              'new': 'Filme/Kevin - Allein zu Haus (1990)',
            },
            {
              'old': 'Kevin.allein.zuhaus.1990.mkv',
              'new': 'Kevin - Allein zu Haus (1990).mkv',
            },
          ],
          'stay': ['poster.jpg', 'couchowl.json'],
        });
      case ('POST', '/rename/run'):
        renamed = true;
        r.response.statusCode = 202;
      case ('GET', '/rename/runs'):
        json([
          if (renamed)
            {
              'id': 7,
              'started_at': 1798818000,
              'finished_at': 1798818060,
              'user': 'Peter',
              'titles': 2,
              'files': 52,
              'skipped': 3,
              'undone_at': null,
              'open': renameUndone ? 1 : 2,
              'entries': 60,
              'rows': [
                {
                  'old': 'Filme/Kevin allein zuhaus (1990)',
                  'new': 'Filme/Kevin - Allein zu Haus (1990)',
                },
              ],
            },
          {
            'id': 5,
            'started_at': 1798300000,
            'finished_at': 1798300050,
            'user': 'Peter',
            'titles': 3,
            'files': 7,
            'skipped': 0,
            'undone_at': 1798300900,
            'open': 0,
            'entries': 0,
            'rows': <Object>[],
          },
        ]);
      case ('POST', '/rename/runs/7/undo'):
        renameUndone = true;
        r.response.statusCode = 202;
      case ('POST', '/backups/couchowl-1798560000.db/restore'):
        r.response.statusCode = 202;
      case ('GET', '/backups'):
        json([
          {
            'name': 'couchowl-1798560000.db',
            'created': 1798560000,
            'size': 3145728,
          },
        ]);
      case ('GET', '/users'):
        json([
          {
            'id': 1,
            'username': 'peter',
            'display_name': 'Peter',
            'is_admin': true,
          },
          {
            'id': 2,
            'username': 'kind',
            'display_name': 'Kind',
            'is_admin': false,
          },
        ]);
      case ('GET' || 'PUT', '/libraries/1/auto-match'):
        autoMatch = {...autoMatch, ...?(data as Map?)?.cast<String, Object?>()};
        json(autoMatch);
      case ('GET' || 'PUT', '/libraries/2/auto-match'):
        musicMatch = {
          ...musicMatch,
          ...?(data as Map?)?.cast<String, Object?>(),
        };
        json(musicMatch);
      case ('GET', '/auto-match/defaults'):
        json(r.uri.queryParameters['kind'] == 'music' ? musicMatch : autoMatch);
      case ('GET', '/libraries/folders'):
        json({
          'folders': ['Filme', 'Serien'],
        });
      case ('POST', '/libraries'):
        json({}, 201);
      case ('GET', '/auto-match/review'):
        json({
          'counts': {'unsure': 2, 'none': 0, 'never': 0},
          'open': [7],
          'open_albums': [1],
          'items': [
            {
              'id': 1,
              'kind': 'album',
              'title': 'Blaue Stunde',
              'year': 2024,
              'artist': 'Vektor 84',
              'tracks': 11,
              'library': 'Musik',
              'has_poster': false,
              'reason': 'close',
              'best': {
                'source': 'musicbrainz',
                'id': 'mb1',
                'title': 'Blaue Stunde',
                'artist': 'Vektor 84',
                'year': 2024,
                'tracks': 11,
                'image': null,
                'score': 88,
              },
              'second': {
                'source': 'musicbrainz',
                'id': 'mb2',
                'title': 'Blaue Stunde Live',
                'artist': 'Vektor 84',
                'year': 2019,
                'tracks': 12,
                'image': null,
                'score': 70,
              },
            },
            {
              'id': 7,
              'kind': 'movie',
              'title': 'Rostrot',
              'year': 2022,
              'folder': 'Rostrot (2022)',
              'library': 'Filme',
              'has_poster': true,
              'reason': 'close',
              'best': {
                'source': 'tmdb',
                'id': '7',
                'title': 'Rostrot',
                'year': 2022,
                'image': null,
                'score': 72,
                'runtime_min': 118,
                'seasons': null,
              },
              'second': null,
            },
          ],
        });
      case ('POST', '/auto-match/review/7/accept'):
        r.response.statusCode = 204;
      case ('POST', '/auto-match/review/albums/1/accept'):
        r.response.statusCode = 204;
      case ('PUT', '/music/albums/1/auto-never'):
        r.response.statusCode = 204;
      case ('GET', '/music/mixes'):
        json([
          {
            'kind': 'genre',
            'genre': 'Synthwave',
            'count': 12,
            'albums': [1],
            'color': '#3A6EA0',
          },
        ]);
      case ('GET', '/music/mixes/genre'):
        json([
          {
            'id': 11,
            'title': 'Spiegelsee',
            'artist': 'Vektor 84',
            'album_id': 1,
            'album': 'Blaue Stunde',
            'duration_s': 239.0,
            'codec': 'flac',
          },
        ]);
      default:
        json({'code': 'not_found'}, 404);
    }
    await r.response.close();
  }
}

const _sources = {
  'tmdb_key_set': true,
  'omdb_key_set': false,
  'tvdb_key_set': false,
  'tvdb_builtin': true,
  'tvdb_pin_set': false,
  'language': 'de',
};

const _album = {
  'id': 1,
  'name': 'Blaue Stunde',
  'artist': 'Vektor 84',
  'year': 2024,
  'has_cover': false,
  'tracks': 2,
  'added_at': 10,
};

const _film = {
  'id': 7,
  'library_id': 1,
  'kind': 'movie',
  'title': 'Rostrot',
  'year': 2022,
  'age': 12,
  'runtime_min': 112,
  'color': null,
  'genres': ['Western'],
  'added_at': 0,
  'has_poster': false,
  'has_backdrop': false,
  'has_plot': true,
  'seen': false,
  'watchlist': false,
};

/// Spielt nichts ab, merkt sich aber, was es öffnen sollte.
class _FakeEngine implements AudioEngine {
  static final opened = <String>[];
  final _playing = StreamController<bool>.broadcast();
  final _completed = StreamController<bool>.broadcast();

  static _FakeEngine? last;
  _FakeEngine() {
    last = this;
  }

  void finish() => _completed.add(true);

  @override
  Stream<Duration> get position => const Stream.empty();
  @override
  Stream<Duration> get duration => const Stream.empty();
  @override
  Stream<bool> get playing => _playing.stream;
  @override
  Stream<bool> get completed => _completed.stream;
  @override
  Future<void> open(String url, Map<String, String>? headers) async {
    opened.add('$url ${headers?['x-stream-ticket']}');
  }

  @override
  Future<void> play() async => _playing.add(true);
  @override
  Future<void> pause() async => _playing.add(false);
  @override
  Future<void> seek(Duration to) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  late _Server server;

  setUpAll(() async {
    PackageInfo.setMockInitialValues(
      appName: appName,
      packageName: 'test',
      version: '0.0.2',
      buildNumber: '2',
      buildSignature: '',
    );
    await loadAppInfo();
    final font = File('assets/fonts/Manrope.ttf').readAsBytesSync();
    await (FontLoader(
      'Manrope',
    )..addFont(Future.value(ByteData.sublistView(font)))).load();
    audioEngineBuilder = _FakeEngine.new;
  });

  /// Startet die App angemeldet und wartet die echten Anfragen ab.
  Future<AppSettings> open(
    WidgetTester tester,
    Size size, {
    Map<String, Object?> preferences = const {},
    List<Object> resume = const [],
    bool favoriteFilm = false,
  }) async {
    HttpOverrides.global = null;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    server = (await tester.runAsync(_Server.start))!
      ..preferences = preferences
      ..resume = resume
      ..favoriteFilm = favoriteFilm;
    addTearDown(() => tester.runAsync(server.close));
    addTearDown(() => tester.runAsync(MusicPlayer.instance.stop));
    SharedPreferences.setMockInitialValues({
      'appearance': 'dark',
      'locale': 'de',
      'server_url': server.url,
    });
    FlutterSecureStorage.setMockInitialValues({
      'refresh_token': 'r',
      'access_token': 'a',
    });
    final (session, settings) = (await tester.runAsync(
      () async => (await Session.load(), await AppSettings.load()),
    ))!;
    await tester.pumpWidget(MediaApp(session: session, settings: settings));
    await settle(tester);
    await settle(tester);
    return settings;
  }

  Future<void> openFilm(WidgetTester tester) async {
    await tester.tap(find.text('Filme').first);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^Rostrot')).first);
    await settle(tester);
    await settle(tester);
  }

  appTest('Titelseite: Bewertungen, Besetzung, Kapitel, Extras, Trailer', (
    tester,
  ) async {
    PlayRequest? played;
    playerBuilder = (request) {
      played = request;
      return const Scaffold(body: Text('Player'));
    };
    addTearDown(() => playerBuilder = PlayerPage.new);
    await open(tester, const Size(1440, 900));
    await openFilm(tester);

    // Jede Quelle mit ihrer Bewertung; Rotten Tomatoes in Prozent
    expect(find.text('7,4 TMDB', findRichText: true), findsOneWidget);
    expect(find.text('7,1 IMDb', findRichText: true), findsOneWidget);
    expect(
      find.text('83 % Rotten Tomatoes', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Jonas Kessler'), findsOneWidget);
    expect(find.text('Cole'), findsOneWidget);
    expect(find.text('Mara Holt'), findsOneWidget);
    expect(find.text('TMDB · OMDb · NFO'), findsOneWidget);

    // Der Trailer neben dem Film hat Vorrang vor dem im Netz
    await tester.tap(find.text('Trailer'));
    await settle(tester);
    expect(played!.items.single.file.isExtra, true);
    expect(played!.items.single.file.apiPath, '/extras/5');
    Navigator.of(tester.element(find.text('Player'))).pop();
    await settle(tester);
    await settle(tester);

    // Ein Kapitel startet den Film an seiner Stelle
    await tester.tap(find.text('Kapitel'));
    await settle(tester);
    expect(find.text('Aufbruch'), findsOneWidget);
    await tester.ensureVisible(find.text('Kapitel 2'));
    await tester.tap(find.text('Kapitel 2'));
    await settle(tester);
    expect(played!.startAt, const Duration(seconds: 1230));
    expect(played!.items.single.file.apiPath, '/files/3');
    Navigator.of(tester.element(find.text('Player'))).pop();
    await settle(tester);
    await settle(tester);

    await tester.tap(find.text('Extras'));
    await settle(tester);
    expect(find.text('Am Set'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('Trailer: YouTube im Fenster, erst beim Abspielen geladen', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    // Ohne lokale Trailer läuft der aus dem Netz
    server.trailers = {'youtube': true, 'local': false};
    await openFilm(tester);
    await tester.tap(find.text('Trailer'));
    await settle(tester);
    expect(find.text('TRAILER'), findsOneWidget);
    expect(find.text('Auf YouTube öffnen'), findsOneWidget);
    expect(find.bySemanticsLabel('Trailer abspielen'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Schließen').last);
    await settle(tester);
    expect(find.text('TRAILER'), findsNothing);
  });

  appTest('Trailer: ohne eingeschalteten Trailer kein Knopf', (tester) async {
    await open(tester, const Size(1440, 900));
    server.trailers = {'youtube': false, 'local': false};
    await openFilm(tester);
    expect(find.text('Trailer'), findsNothing);
  });

  test('YouTube-Adressen', () {
    for (final url in [
      'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      'https://youtu.be/dQw4w9WgXcQ?t=3',
      'https://m.youtube.com/embed/dQw4w9WgXcQ',
      'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ',
      'https://youtube.com/shorts/dQw4w9WgXcQ',
    ]) {
      expect(youtubeId(url), 'dQw4w9WgXcQ', reason: url);
    }
    for (final url in [
      'https://vimeo.com/12345',
      'https://www.youtube.com/watch?v=kurz',
      'https://www.youtube.com/watch?v=dQw4w9WgXc"<',
      'kein Link',
    ]) {
      expect(youtubeId(url), isNull, reason: url);
    }
  });

  appTest('Besetzung klappt auf, Bilder lassen sich wählen', (tester) async {
    await open(tester, const Size(1440, 900));
    server.backdrop = true;
    await openFilm(tester);

    // Ein Klick auf einen Kopf zeigt, wo er sonst noch vorkommt; der Film selbst fehlt dort
    await tester.tap(find.text('Alba Ruiz'));
    await settle(tester);
    await settle(tester);
    expect(
      find.text('spielt hier Inés · bei dir in 1 Film, 1 Serie und 1 Album'),
      findsOneWidget,
    );
    expect(find.text('Kupfermond'), findsOneWidget);
    expect(find.text('als Lena · 2021'), findsOneWidget);
    expect(find.text('Blaue Stunde'), findsOneWidget);
    expect(find.text('als Inés · 2022'), findsNothing);
    // Lebensdaten und Biografie von TMDB; bei Verstorbenen das Alter beim Tod
    expect(find.text('* 14. März 1986'), findsOneWidget);
    expect(find.text('† 9. Oktober 2021 · mit 35 Jahren'), findsOneWidget);
    expect(find.text('Sevilla, Spanien'), findsOneWidget);
    expect(find.text('Alba Ruiz wuchs in Sevilla auf.'), findsOneWidget);
    await tester.ensureVisible(find.text('Mehr lesen'));
    await tester.tap(find.text('Mehr lesen'));
    await settle(tester);
    expect(find.text('Weniger'), findsOneWidget);
    // Die Plakate im Kasten sind jetzt breiter; der Kopf kann aus dem Bild gerutscht sein
    await tester.ensureVisible(find.text('Alba Ruiz').first);
    await settle(tester);
    await tester.tap(find.text('Alba Ruiz').first);
    await settle(tester);
    expect(find.textContaining('spielt hier Inés'), findsNothing);

    await tester.ensureVisible(find.byTooltip('Mehr Aktionen'));
    await settle(tester);
    await tester.tap(find.byTooltip('Mehr Aktionen'));
    await settle(tester);
    await tester.tap(find.text('Bilder auswählen'));
    await settle(tester);
    await settle(tester);
    // Eine Quelle ohne gültigen Schlüssel meldet sich, die andere liefert
    expect(
      find.text('TheTVDB: Die Quelle lehnt den Schlüssel ab.'),
      findsOneWidget,
    );
    expect(find.text('Deutsch  1'), findsOneWidget);
    expect(find.text('Ohne Schrift  1'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('https://img/a.jpg')));
    await settle(tester);
    // Niedriges, schmales Fenster (iPad hochkant, kleiner Browser): Die Knöpfe bleiben
    // ohne Scrollen sichtbar, die Quellen rutschen unter die Filter
    final size = tester.view.physicalSize;
    final ratio = tester.view.devicePixelRatio;
    tester.view.physicalSize = Size(1000 * ratio, 560 * ratio);
    await settle(tester);
    expect(
      tester.getTopLeft(find.text('Quellen: TMDB, TheTVDB, fanart.tv')).dy,
      greaterThan(tester.getBottomLeft(find.text('Ohne Schrift  1')).dy),
    );
    expect(
      tester.getBottomLeft(find.text('Cover übernehmen')).dy,
      lessThan(560),
    );
    await tester.tap(find.text('Cover übernehmen'));
    await settle(tester);
    await settle(tester);
    tester.view.physicalSize = size;
    await settle(tester);
    expect(server.body('POST', '/titles/7/images'), {
      'kind': 'poster',
      'url': 'https://img/a.jpg',
    });
    // Das Blatt bleibt offen, zeigt das neue Bild als „Aktuell“ und wartet auf die nächste Wahl
    expect(find.text('Deine Auswahl'), findsOneWidget);
    expect(find.text('Aktuell'), findsOneWidget);
    expect(find.text('Wähle links ein Bild.'), findsOneWidget);
    await tester.tap(find.text('Fertig'));
    await settle(tester);
    await settle(tester);
    expect(find.text('Deine Auswahl'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  appTest('Filmseite: Qualität wählen zeigt den Hinweis auf die Umwandlung', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    await openFilm(tester);
    await tester.ensureVisible(find.text('Qualität'));
    expect(find.text('Original'), findsOneWidget);
    expect(find.textContaining('vom Server umgewandelt'), findsNothing);
    await tester.tap(find.text('Original'));
    await settle(tester);
    // Die Datei ist 1600 Zeilen hoch: 1080p, 720p und 480p stehen zur Wahl
    await tester.tap(find.text('1080p').last);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('1080p'), findsOneWidget);
    expect(find.textContaining('vom Server umgewandelt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('Serie: Reihe mit Staffel-Covern, Cover je Staffel wählen', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    await openFilm(tester);
    // Beim Darsteller steht für eine Serie die Zahl der Folgen statt des Jahrs
    await tester.tap(find.text('Alba Ruiz'));
    await settle(tester);
    await settle(tester);
    await tester.ensureVisible(find.text('als Ida · 12 Folgen'));
    await tester.tap(find.text('als Ida · 12 Folgen'));
    await settle(tester);
    await settle(tester);

    expect(find.text('Staffeln'), findsOneWidget);
    expect(find.text('2 Folgen · gesehen'), findsOneWidget);
    expect(find.text('2 Folgen · 1 gesehen'), findsOneWidget);
    expect(find.text('1 Video'), findsOneWidget);
    // Die erste Staffel ist gewählt; ein Klick auf die zweite zeigt deren Folgen
    expect(find.text('Folge 11'), findsOneWidget);
    await tester.ensureVisible(find.text('Staffel 2'));
    await tester.tap(find.text('Staffel 2'));
    await settle(tester);
    expect(find.text('Folge 11'), findsNothing);
    expect(find.text('Folge 22'), findsOneWidget);
    // Die Extras stehen als letzte Kachel dahinter
    await tester.tap(find.text('1 Video'));
    await settle(tester);
    expect(find.text('Am Set'), findsOneWidget);
    expect(find.text('Folge 22'), findsNothing);
    // Neben „Staffeln“ steht der Name der gewählten Staffel
    await tester.tap(find.text('Staffel 1').first);
    await settle(tester);
    expect(
      find.text('Staffel 1 · 2 von 2 Folgen gesehen', findRichText: true),
      findsOneWidget,
    );
    // Die Pille springt: „Extras“ zeigt bei den Staffeln die Extras
    expect(find.text('Über die Serie'), findsOneWidget);
    final extrasPill = find.descendant(
      of: find.byType(PillTabs),
      matching: find.text('Extras'),
    );
    await tester.ensureVisible(extrasPill);
    await tester.tap(extrasPill);
    await settle(tester);
    expect(find.text('Am Set'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Mehr Aktionen'));
    await tester.tap(find.byTooltip('Mehr Aktionen'));
    await settle(tester);
    await tester.tap(find.text('Bilder auswählen'));
    await settle(tester);
    await settle(tester);
    // Das Bild neben der Datei nennt seinen Namen
    expect(find.text('neben der Datei · folder.jpg'), findsOneWidget);
    await tester.tap(find.text('Staffeln  2'));
    await settle(tester);
    expect(find.text('Für'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Staffel 2'));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('https://img/s2.jpg')));
    await settle(tester);
    // Mit der Staffelwahl ist die Spalte höher als das Fenster
    await tester.ensureVisible(find.text('Cover übernehmen'));
    await settle(tester);
    await tester.tap(find.text('Cover übernehmen'));
    await settle(tester);
    await settle(tester);
    expect(server.body('POST', '/titles/9/images'), {
      'kind': 'season',
      'season': 2,
      'url': 'https://img/s2.jpg',
    });
    // Ohne das Blatt neu zu öffnen geht es mit der nächsten Staffel weiter
    await tester.tap(find.widgetWithText(ChoiceChip, 'Staffel 1'));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('https://img/s1.jpg')));
    await settle(tester);
    await tester.tap(find.text('Cover übernehmen'));
    await settle(tester);
    await settle(tester);
    expect(server.body('POST', '/titles/9/images'), {
      'kind': 'season',
      'season': 1,
      'url': 'https://img/s1.jpg',
    });
    // Auch mit einem Tipp neben das Blatt geschlossen lädt die Serie neu
    final loads = server.showLoads;
    await tester.tapAt(const Offset(4, 4));
    await settle(tester);
    await settle(tester);
    expect(find.text('Für'), findsNothing);
    expect(server.showLoads, greaterThan(loads));
    expect(tester.takeException(), isNull);
  });

  appTest('Abgleich: gesperrtes Feld bleibt, Auswahl geht an den Server', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    await openFilm(tester);
    await tester.tap(find.byTooltip('Mehr Aktionen'));
    await settle(tester);
    await tester.tap(find.text('Online abgleichen').last);
    await settle(tester);
    await settle(tester);

    expect(find.text('Titel + Jahr passen'), findsOneWidget);
    expect(find.text('nur Titel ähnlich'), findsOneWidget);
    // Der Ordner oben zeigt, ob der Treffer zum Film auf der Platte passt
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Filme/Rostrot (2022)'),
      ),
      findsOneWidget,
    );
    // Nur was sich ändern würde: Beschreibung, Genres, Bewertungen; der Titel ist gesperrt
    expect(find.text('Drei Tage bis zur Grenze.'), findsOneWidget);
    expect(find.text('gesperrt, wird nicht geändert'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Kaltwerk Film'),
      ),
      findsNothing,
      reason: 'gleich, also ausgeblendet',
    );
    expect(find.text('3 übernehmen & weiter'), findsOneWidget);

    // Genres abwählen
    // Kästchen der Reihe nach: alle zeigen, Titel (gesperrt), Beschreibung, Genres …
    await tester.tap(find.byType(Checkbox).at(3));
    await settle(tester);
    await tester.tap(find.text('2 übernehmen & weiter'));
    await settle(tester);
    await settle(tester);
    final sent = server.body('POST', '/titles/7/match') as Map;
    expect(
      (sent['source'], sent['id'], sent['write_file']),
      ('tmdb', '603', true),
    );
    expect((sent['fields'] as List).toSet(), {'plot', 'ratings'});
    // Der einzige Titel der Reihe: Der Dialog ist zu
    expect(find.text('Vergleich'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  appTest('Abgleich: Jahr geht getrennt mit, Bilder vom gewählten Treffer', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    server.previewPoster = true;
    await openFilm(tester);
    await tester.tap(find.byTooltip('Mehr Aktionen'));
    await settle(tester);
    await tester.tap(find.text('Online abgleichen').last);
    await settle(tester);
    await settle(tester);
    // Im Suchfeld steht nur der Titel, wie der Server ihn kennt: ohne Jahr dahinter
    final field = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(field.first).controller!.text, 'Rostrot');
    expect(server.asked.last.$2, isEmpty);
    await tester.enterText(field.first, 'Rostrot neu');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    await settle(tester);
    expect(server.asked.last.$1, '/titles/7/match');
    expect(server.asked.last.$2, {'q': 'Rostrot neu', 'year': '2022'});

    // Die Bildauswahl fragt mit der Nummer des gewählten Treffers, nicht der gespeicherten
    await tester.tap(
      find
          .descendant(
            of: find.byType(Dialog),
            matching: find.text('Bilder auswählen'),
          )
          .first,
    );
    await settle(tester);
    await settle(tester);
    final pictures = [
      for (final (path, query) in server.asked)
        if (path == '/titles/7/images') query,
    ];
    expect(pictures.first, {'kind': 'poster', 'tmdb_id': '603'});
    expect(pictures.every((query) => query['tmdb_id'] == '603'), isTrue);
    expect(tester.takeException(), isNull);
  });

  appTest('Ordner umbenennen: Vorschau, zweite Bestätigung, Protokoll, zurück', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Einstellungen'));
    await settle(tester);
    // Unter „Laufende Aufgaben“ steht der Lauf, aber ohne Knopf zum Starten
    await tester.ensureVisible(find.text('Laufende Aufgaben'));
    await settle(tester);
    await tester.tap(find.text('Laufende Aufgaben'));
    await settle(tester);
    expect(find.text('Ordner und Dateien umbenennen'), findsOneWidget);
    expect(find.text('Fertig: 409 erledigt'), findsOneWidget);
    // Umbenennen hat keinen, der Helfer „Alles neu laden“ einen eigenen; die Bewertungen
    // pausieren am Tageslimit und zeigen statt des Knopfs ein Schild
    expect(find.text('Starten'), findsNWidgets(4));
    expect(find.text('Pausiert'), findsOneWidget);
    expect(find.text('1 pausiert'), findsOneWidget);

    await tester.ensureVisible(find.text('Ordner umbenennen'));
    await settle(tester);
    await tester.tap(find.text('Ordner umbenennen'));
    await settle(tester);
    await settle(tester);
    expect(find.text('Titel (Jahr)/Titel (Jahr).mkv'), findsOneWidget);
    expect(
      find.textContaining(
        '4 Titel zu ändern · 55 Dateien · 1 Sammelordner wird leer',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      find.text('Titel (Jahr)/Titel (Jahr) - Extended.mkv'),
      findsOneWidget,
    );
    expect(find.text('Sammelordner auflösen'), findsOneWidget);
    // Fassungen werden einer; der Film verlässt seinen Sammelordner
    expect(
      find.text(
        'bisher: Der Herr der Ringe (1) - Die Gefährten (2001) · aus 2 Titeln '
        'wird einer mit 2 Fassungen · verlässt „Der Herr der Ringe Sammlung“',
      ),
      findsOneWidget,
    );
    expect(find.text('SAMMELORDNER (2)'), findsOneWidget);
    expect(
      find.text('Filme/Der Herr der Ringe Sammlung: danach leer'),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'Filme/Sammlung Lose: bleibt, weil „Anderer Film.mkv“',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '„Filme/Rio Bravo (1959)“ und „Filme/Western Sammlung/Rio Bravo“ sind '
        'beide auf „Rio Bravo“ abgeglichen',
      ),
      findsOneWidget,
    );
    expect(find.text('Selbst suchen'), findsOneWidget);
    expect(
      find.textContaining('Arielle: S01E01 [480p].mkv behält seinen Namen'),
      findsOneWidget,
    );
    // Sammelordner bleibt; bei der Serie zeigt ein Beispiel, was sich im Ordner ändert
    expect(
      find.textContaining(
        'Jean Paul Belmondo Sammlung/Der Profi (1981)',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      find.text('bisher: Belmondo - Der Profi · Sammelordner bleibt'),
      findsOneWidget,
    );
    expect(
      find.text(
        'bisher: Die Nachbarn · Season 1/die.nachbarn.s01e02.mkv → '
        'Staffel 01/S01E02 - Der Umzug.mkv',
      ),
      findsOneWidget,
    );
    expect(find.text('Serie · 48 Dateien'), findsOneWidget);
    expect(find.text('ÜBERSPRUNGEN (4)'), findsOneWidget);
    expect(
      find.text(
        'Alien 1 (1979): Filme/Alien (1979) gibt es schon, oder zwei Titel '
        'würden so heißen',
      ),
      findsOneWidget,
    );
    expect(find.text('Baby Driver wird abgespielt'), findsOneWidget);
    expect(find.text('231 Titel, siehe '), findsOneWidget);
    expect(find.text('4 von 4 angehakt'), findsOneWidget);

    // Aufklappen lädt die Zeilen des Titels
    await tester.tap(find.text('Aufklappen').first);
    await settle(tester);
    expect(find.text('Kevin.allein.zuhaus.1990.mkv'), findsOneWidget);
    expect(find.text('Kevin - Allein zu Haus (1990).mkv'), findsOneWidget);
    expect(find.text('Bleiben: poster.jpg, couchowl.json'), findsOneWidget);
    await tester.tap(find.text('Zuklappen'));
    await settle(tester);

    // Der Filter zeigt nur Serien; die Haken bleiben
    await tester.tap(find.widgetWithText(ChoiceChip, 'Serien'));
    await settle(tester);
    expect(find.text('Film · 4 Dateien'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Nur Änderungen'));
    await settle(tester);
    await tester.tap(
      find.bySemanticsLabel('Der Profi (1981) umbenennen').first,
    );
    await settle(tester);
    expect(find.text('3 von 4 angehakt'), findsOneWidget);

    // Zweite Bestätigung nennt Zahlen, Übersprungenes und den Hinweis auf andere Programme
    await tester.ensureVisible(find.text('Umbenennen …'));
    await tester.tap(find.text('Umbenennen …'));
    await settle(tester);
    expect(find.text('SCHRITT 2 VON 2'), findsOneWidget);
    expect(find.text('3 Titel wirklich umbenennen?'), findsOneWidget);
    expect(
      find.text('• 54 Dateien und 3 Ordner in „Filme“, „Serien“'),
      findsOneWidget,
    );
    expect(
      find.text(
        '• 1 Sammelordner wird aufgelöst, 1 davon danach gelöscht, weil leer',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '• 1 Film mit mehreren Fassungen wird zusammengelegt (aus 2 Titeln '
        'werden 1)',
      ),
      findsOneWidget,
    );
    expect(find.text('• 5 Titel werden übersprungen'), findsOneWidget);
    expect(
      find.textContaining('Beim Zurücknehmen entstehen gelöschte leere Ordner'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Andere Programme, die auf dieselben Ordner zeigen'),
      findsOneWidget,
    );
    await tester.tap(find.text('Abbrechen'));
    await settle(tester);
    expect(server.sent.where((s) => s.$2 == '/rename/run'), isEmpty);
    await tester.tap(find.text('Umbenennen …'));
    await settle(tester);
    await tester.tap(find.text('3 Titel umbenennen'));
    await settle(tester);
    await settle(tester);
    expect(server.body('POST', '/rename/run'), {
      'plan': 'plan-1',
      'except': [42],
    });

    // Danach das Protokoll: wer, wie viel, und was sich noch zurücknehmen lässt
    expect(find.text('Protokoll'), findsOneWidget);
    expect(
      find.textContaining(
        'Peter · 2 Titel, 52 Dateien · 3 übersprungen',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.text('Zurückgenommen'), findsOneWidget);
    expect(find.text('Zurücknehmen …'), findsOneWidget);
    await tester.tap(find.text('Aufklappen').first);
    await settle(tester);
    expect(find.text('Filme/Kevin - Allein zu Haus (1990)'), findsOneWidget);
    expect(find.text('… 59 weitere Einträge'), findsOneWidget);
    expect(find.text('Als Textdatei laden'), findsOneWidget);

    await tester.tap(find.text('Zurücknehmen …'));
    await settle(tester);
    expect(find.text('2 Titel zurücknehmen?'), findsOneWidget);
    await tester.tap(find.text('Zurücknehmen'));
    await settle(tester);
    await settle(tester);
    expect(server.sent.last.$2, '/rename/runs/7/undo');
    // Was nicht zurückging, steht beim Namen
    expect(find.text('1 Titel zurückgenommen.'), findsOneWidget);
    expect(find.text('Filme/Sammlung/Der Profi (1981)'), findsOneWidget);

    // Zurück zur Vorschau: Nach dem Lauf braucht es eine neue
    await tester.tap(find.text('Zur Vorschau'));
    await settle(tester);
    expect(
      find.text('Nach einem Lauf braucht es eine neue Vorschau.'),
      findsOneWidget,
    );

    // Der Schalter speichert die Einstellung und sucht neu
    await tester.tap(find.byType(Switch));
    await settle(tester);
    await settle(tester);
    expect(server.body('PUT', '/rename/options'), {'flat': false});
    final sent = server.sent.map((s) => s.$2).toList();
    expect(
      sent.lastIndexOf('/rename/scan'),
      greaterThan(sent.lastIndexOf('/rename/options')),
    );
    expect(find.textContaining('Aus: Sammelordner bleiben'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('Ordner umbenennen auf dem Handy: Liste und Protokoll passen', (
    tester,
  ) async {
    await open(tester, const Size(390, 844));
    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Einstellungen'));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('Ordner umbenennen'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Ordner umbenennen'));
    await settle(tester);
    await settle(tester);
    // Schmal: ohne die Muster, der Sammelordner steht in der Zeile darunter
    expect(find.text('Titel (Jahr)/Titel (Jahr).mkv'), findsNothing);
    expect(find.text('Der Profi (1981)'), findsOneWidget);
    expect(
      find.text(
        'bisher: Belmondo - Der Profi · in Jean Paul Belmondo Sammlung · '
        'Film · 1 Datei',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Aufklappen').first);
    await settle(tester);
    expect(find.text('Kevin - Allein zu Haus (1990).mkv'), findsOneWidget);
    await tester.ensureVisible(find.text('Protokoll'));
    await settle(tester);
    await tester.tap(find.text('Protokoll'));
    await settle(tester);
    await settle(tester);
    expect(find.text('Zurückgenommen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('Bearbeiten: Geändertes sperrt sich, Schloss lässt sich öffnen', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    await openFilm(tester);
    await tester.tap(find.bySemanticsLabel('Metadaten bearbeiten'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Jahr'), '2021');
    // Die Sperre des Titels von Hand aufheben
    await tester.tap(find.byTooltip('Sperre aufheben'));
    await tester.pump();
    await tester.tap(find.text('Speichern'));
    await settle(tester);
    await settle(tester);
    final sent = server.body('PATCH', '/titles/7') as Map;
    expect(sent['year'], 2021);
    expect(sent.containsKey('title'), false, reason: 'nicht geändert');
    expect((sent['locked'] as List).toSet(), {'year'});
    expect(tester.takeException(), isNull);
  });

  appTest('Suche über alles öffnet den Treffer', (tester) async {
    await open(tester, const Size(1440, 900));
    await tester.tap(find.bySemanticsLabel('Suche'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'rost');
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    expect(find.text('Bester Treffer · Film'), findsOneWidget);
    expect(find.text('1 Titel in deiner Bibliothek'), findsOneWidget);
    expect(find.text('Song · Vektor 84 · Blaue Stunde'), findsOneWidget);
    // Nur Personen
    await tester.tap(find.text('Personen').first);
    await settle(tester);
    expect(find.text('Bester Treffer · Film'), findsNothing);
    await tester.tap(find.text('Jonas Kessler'));
    await settle(tester);
    await settle(tester);
    expect(find.text('Ein Kopfgeld und eine Wüste.'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    appTest('Musik: Album abspielen und weiter, ${size.width.round()} breit', (
      tester,
    ) async {
      _FakeEngine.opened.clear();
      final controls = MusicControls.following(MusicPlayer.instance);
      addTearDown(controls.detach);
      await open(tester, size);
      await tester.tap(
        size.width > 600
            ? find.text('Musik').first
            : find.bySemanticsLabel('Musik'),
      );
      await settle(tester);
      await settle(tester);
      expect(find.text('Neu in der Sammlung'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Blaue Stunde, Vektor 84').first);
      await settle(tester);
      await settle(tester);
      expect(find.text('Vektor 84'), findsWidgets);
      expect(
        find.textContaining('2024 · 2 Stücke', findRichText: true),
        findsOneWidget,
      );
      await tester.tap(find.text('Spiegelsee'));
      await settle(tester);
      // Mit Karte, nie mit dem Zugriffstoken
      expect(
        _FakeEngine.opened.single,
        '${server.url}/api/v1/tracks/11/stream karte',
      );
      final player = MusicPlayer.instance;
      expect(
        (player.current!.track.title, player.playing),
        ('Spiegelsee', true),
      );
      expect(player.upNext.single.track.title, 'Neonfluss');
      // Sperrbildschirm und Kontrollzentrum zeigen das Stück und seinen Zustand
      expect(controls.mediaItem.value?.title, 'Spiegelsee');
      expect(controls.mediaItem.value?.artist, 'Vektor 84');
      expect(controls.playbackState.value.playing, isTrue);
      await tester.runAsync(controls.pause);
      await settle(tester);
      expect(player.playing, isFalse);
      expect(controls.playbackState.value.playing, isFalse);
      await tester.runAsync(controls.play);
      await settle(tester);
      expect(player.playing, isTrue);
      // Am Ende des Stücks läuft das nächste
      _FakeEngine.last!.finish();
      await settle(tester);
      expect(player.current!.track.title, 'Neonfluss');
      expect(controls.mediaItem.value?.title, 'Neonfluss');
      // Die Taste „Zurück“ am Sperrbildschirm geht zum Stück davor
      await tester.runAsync(controls.skipToPrevious);
      await settle(tester);
      expect(player.current!.track.title, 'Spiegelsee');
      await tester.runAsync(controls.skipToNext);
      await settle(tester);
      expect(player.current!.track.title, 'Neonfluss');
      expect(_FakeEngine.opened.last, contains('/tracks/12/stream'));
      expect(find.text('Neonfluss'), findsWidgets);
      expect(tester.takeException(), isNull);
      // Die schwebende Leiste klappt „Jetzt läuft“ auf: quer mit dem Cover links
      await tester.tap(find.byType(MiniPlayer));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byType(NowPlayingWide),
        size.width > size.height ? findsOneWidget : findsNothing,
      );
      // Solange „Jetzt läuft“ offen ist, liegt die Leiste nicht darüber
      expect(find.byType(MiniPlayer), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(MiniPlayer), findsOneWidget);
      // Ein Film beginnt: Die Musik endet, die Tasten steuern den Film
      var filmPlaying = true;
      Duration? filmAt;
      final film = VideoRemote(
        play: () => filmPlaying = true,
        pause: () => filmPlaying = false,
        seek: (to) => filmAt = to,
      );
      await tester.runAsync(() => MusicControls.showVideo(film));
      await settle(tester);
      expect(player.current, isNull);
      expect(find.byType(MiniPlayer), findsNothing);
      MusicControls.updateVideo(
        film,
        title: 'Akte X',
        subtitle: 'Staffel 1 · Folge 2',
        playing: true,
        position: const Duration(minutes: 5),
        duration: const Duration(minutes: 45),
      );
      expect(controls.mediaItem.value?.title, 'Akte X');
      expect(controls.playbackState.value.playing, isTrue);
      await tester.runAsync(controls.pause);
      expect(filmPlaying, isFalse);
      await tester.runAsync(controls.play);
      expect(filmPlaying, isTrue);
      await tester.runAsync(() => controls.seek(const Duration(minutes: 10)));
      expect(filmAt, const Duration(minutes: 10));
      // Film zu: Tasten und Kontrollzentrum werden frei
      MusicControls.hideVideo(film);
      expect(controls.playbackState.value.playing, isFalse);
      filmPlaying = false;
      await tester.runAsync(controls.play);
      expect(filmPlaying, isFalse);
      expect(player.current, isNull);
      expect(tester.takeException(), isNull);
    });
  }

  appTest('Musik: Album abgleichen, Künstlerseite, Songtext von LRCLIB', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    await tester.tap(find.text('Musik').first);
    await settle(tester);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Blaue Stunde, Vektor 84').first);
    await settle(tester);
    await settle(tester);
    await tester.tap(find.text('Album abgleichen'));
    await settle(tester);
    await settle(tester);
    // Der sichere Treffer ist gewählt; was schon stimmt, ist nicht angehakt
    expect(find.text('100'), findsOneWidget);
    expect(find.text('Titelliste'), findsOneWidget);
    expect(find.text('2 Stücke mit Namen und Reihenfolge'), findsOneWidget);
    await tester.tap(find.textContaining('übernehmen'));
    await settle(tester);
    await settle(tester);
    final sent = server.body('POST', '/music/albums/1/match')! as Map;
    expect(sent['source'], 'musicbrainz');
    expect((sent['fields'] as List).toSet(), {
      'genre',
      'label',
      'tracks',
      'artist_info',
    });
    expect(find.text('Album abgleichen'), findsOneWidget, reason: 'zu');

    // Ein Tipp auf den Künstler öffnet seine Seite
    await tester.tap(find.text('Vektor 84').first);
    await settle(tester);
    await settle(tester);
    expect(find.text('Über Vektor 84'), findsOneWidget);
    expect(find.text('Synthwave aus dem Norden.'), findsOneWidget);
    expect(find.text('Foto und Biografie: TheAudioDB'), findsOneWidget);
    expect(find.text('Alben bei dir'), findsOneWidget);
    await tester.tap(find.byTooltip('Zurück').first);
    await settle(tester);

    // Songtext: woher er kommt, die aktuelle Zeile zuerst
    await tester.tap(find.text('Spiegelsee'));
    await settle(tester);
    // Im Querformat öffnet die Leiste „Jetzt läuft“; der Songtext steht dann rechts
    await tester.tap(find.byType(MiniPlayer));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Songtext').first);
    await settle(tester);
    await settle(tester);
    expect(find.text('zeitgenau · LRCLIB'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Als Nächstes'), findsOneWidget);
    expect(find.text('Aus dem Netz'), findsOneWidget);
    expect(
      find.text('Tippen auf eine Zeile springt an die Stelle.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    // Aufräumen für die folgenden Tests: Blatt zu, Musik aus
    await tester.tap(find.bySemanticsLabel('Schließen').last);
    await settle(tester);
    await tester.runAsync(MusicPlayer.instance.stop);
    await settle(tester);
  });

  appTest('Metadaten-Dateien: Bilder-Schalter, Bibliothek aufräumen', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Metadaten-Dateien'));
    await settle(tester);
    expect(
      find.text(
        'Bereits vorhandene Bilder werden überschrieben oder gelöscht.',
      ),
      findsOneWidget,
    );
    // Einschalten fragt mit den Zahlen nach; Abbrechen lässt ihn aus
    await tester.tap(find.byType(Switch).first);
    await settle(tester);
    expect(find.text('Bilder in die Medienordner schreiben?'), findsOneWidget);
    expect(find.text('1730'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await settle(tester);
    expect(server.sent.where((s) => s.$2 == '/settings/media-images'), isEmpty);
    await tester.tap(find.byType(Switch).first);
    await settle(tester);
    await tester.tap(find.text('Einschalten und schreiben'));
    await settle(tester);
    expect(server.body('PUT', '/settings/media-images'), {'enabled': true});
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);

    // Aufräumen: nichts vorab angehakt, zwei Bestätigungen
    await tester.tap(find.text('Bibliothek aufräumen'));
    await settle(tester);
    expect(find.text('Textdateien (.txt)'), findsOneWidget);
    expect(find.textContaining('Webseiten'), findsNothing, reason: 'leer');
    expect(find.text('Nichts angehakt'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Textdateien (.txt)').first);
    await settle(tester);
    expect(find.text('1 Art angehakt'), findsOneWidget);
    await tester.tap(find.textContaining('2 Dateien löschen'));
    await settle(tester);
    expect(find.text('Schritt 1 von 2'), findsOneWidget);
    await tester.tap(find.text('Entfernen'));
    await settle(tester);
    expect(find.text('Schritt 2 von 2'), findsOneWidget);
    final delete = find.widgetWithText(FilledButton, 'Endgültig löschen');
    expect(tester.widget<FilledButton>(delete).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'LÖSCHEN');
    await settle(tester);
    await tester.tap(delete);
    // Das Löschen läuft als Aufgabe: Die Seite fragt nach dem Stand, dann nach dem Ergebnis
    await settle(tester);
    await settle(tester);
    expect(server.body('POST', '/maintenance/cleanup'), {
      'kinds': ['text'],
      'confirm': 'LÖSCHEN',
    });
    expect(find.textContaining('2 Dateien gelöscht'), findsOneWidget);
    expect(
      find.text('Musik/A/desktop.ini · keine Berechtigung'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  appTest('Musik beenden: X an der Leiste', (tester) async {
    final controls = MusicControls.following(MusicPlayer.instance);
    addTearDown(controls.detach);
    await open(tester, const Size(1440, 900));
    await tester.tap(find.text('Musik').first);
    await settle(tester);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Blaue Stunde, Vektor 84').first);
    await settle(tester);
    await settle(tester);
    await tester.tap(find.text('Spiegelsee'));
    await settle(tester);
    expect(find.byType(MiniPlayer), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Musik beenden'));
    await settle(tester);
    expect(MusicPlayer.instance.current, isNull);
    expect(find.byType(MiniPlayer), findsNothing);
    expect(controls.playbackState.value.playing, isFalse);
    expect(tester.takeException(), isNull);
  });

  appTest('Favoriten auf der Startseite, Lieblingslieder und Playlists', (
    tester,
  ) async {
    // Die Reihe „Favoriten“ ist von Haus aus aus; das Konto bringt seine Reihen mit
    await open(
      tester,
      const Size(1440, 900),
      favoriteFilm: true,
      preferences: {
        'sync': true,
        'home_rows': ['favorites', '-continueWatching'],
      },
    );
    // Der Film mit Herz steht in der Reihe „Favoriten“
    await tester.ensureVisible(find.text('Favoriten'));
    expect(find.bySemanticsLabel('Rostrot'), findsWidgets);
    await tester.tap(find.text('Musik').first);
    await settle(tester);
    await settle(tester);
    // Reiter Playlists: die Lieblingslieder und die eigenen Listen
    await tester.tap(find.text('Playlists'));
    await settle(tester);
    expect(find.text('Autofahrt'), findsOneWidget);
    await tester.tap(find.text('Lieblingslieder'));
    await settle(tester);
    await settle(tester);
    expect(find.text('Spiegelsee'), findsOneWidget);
    await tester.tap(find.text('Spiegelsee'));
    await settle(tester);
    final player = MusicPlayer.instance;
    expect(player.current!.track.title, 'Spiegelsee');
    // Die Lieblingslieder kennt der Player; das Herz nimmt das Stück heraus
    await settle(tester);
    expect(player.favorites, {11});
    await tester.runAsync(
      () => player.toggleFavorite(
        tester.element(find.text('Spiegelsee').first).app.session.api,
        11,
      ),
    );
    expect(player.favorites, isEmpty);
    expect(
      server.sent.any((s) => s.$1 == 'PUT' && s.$2 == '/tracks/11/favorite'),
      true,
    );
    // Wiederholen: am Ende der Liste von vorn
    player.cycleRepeat();
    expect(player.repeat, MusicRepeat.all);
    _FakeEngine.last!.finish();
    await settle(tester);
    expect(player.current!.track.title, 'Spiegelsee');
    expect(tester.takeException(), isNull);
  });

  appTest('Einstellungen: Quellen, Aufgaben, Sicherung, Benutzer', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Einstellungen'));
    await settle(tester);

    await tester.tap(find.text('Metadaten-Quellen'));
    await settle(tester);
    expect(
      find.text('Schlüssel eingetragen'),
      findsNWidgets(2),
      reason: 'TMDB und der mitgelieferte von TheTVDB',
    );
    // OMDb und fanart.tv
    expect(find.text('Kein Schlüssel'), findsNWidgets(2));
    // MusicBrainz, TheAudioDB und LRCLIB brauchen keinen
    expect(find.text('Eingeschaltet, ohne Schlüssel'), findsNWidgets(3));
    // Die Felder sind leer: Der Server gibt keinen Schlüssel heraus
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(
      fields.every((f) => f.controller!.text.isEmpty && f.obscureText),
      true,
    );
    await tester.enterText(find.byType(TextField).at(3), 'omdb-neu');
    await tester.ensureVisible(find.text('Speichern'));
    await tester.tap(find.text('Speichern'));
    await settle(tester);
    // Nur das ausgefüllte Feld geht mit
    expect(server.body('PUT', '/settings/metadata'), {'omdb_key': 'omdb-neu'});
    expect(find.text('Kein Schlüssel'), findsOneWidget, reason: 'fanart.tv');
    // Die Quellen ohne Schlüssel lassen sich ausschalten
    await tester.ensureVisible(find.byType(Switch).last);
    await tester.tap(find.byType(Switch).last);
    await settle(tester);
    expect(server.body('PUT', '/settings/metadata'), {'lrclib': false});
    // Lehnt eine Quelle den Schlüssel ab, steht dort ein rotes X statt des Hakens
    await tester.tap(find.text('Verbindung prüfen'));
    await settle(tester);
    expect(find.text('Die Quelle lehnt den Schlüssel ab.'), findsOneWidget);
    expect(find.byIcon(Icons.cancel), findsOneWidget);
    // TMDB, TheTVDB und die drei Musik-Quellen
    expect(find.byIcon(Icons.check_circle), findsNWidgets(5));

    await tester.ensureVisible(find.text('Laufende Aufgaben'));
    await settle(tester);
    await tester.tap(find.text('Laufende Aufgaben'));
    await settle(tester);
    expect(find.text('Fertig: 2 erledigt'), findsOneWidget);
    // Dateien prüfen und der Helfer sind noch nie gelaufen
    expect(find.text('Noch nicht gelaufen'), findsNWidgets(2));
    // Aufräumen hat keinen Knopf: Es startet nur auf seiner eigenen Seite
    expect(find.text('Fertig: 7 erledigt'), findsOneWidget);
    // Am Tageslimit pausiert die Runde der Bewertungen
    expect(find.text('Fertig: 40 erledigt, 3 übersprungen'), findsOneWidget);
    expect(find.text('Bewertungen aktualisieren'), findsOneWidget);
    expect(
      find.text(
        'Tageslimit von OMDb erreicht: 1000 von 3800. Weiter in der nächsten Nacht.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Starten').at(1));
    await settle(tester);
    expect(server.sent.last.$2, '/tasks/files');
    // Helfer stehen unten für sich; „Alles neu laden“ startet erst nach der Rückfrage
    await tester.scrollUntilVisible(
      find.text('Alles neu laden'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('HELFER'), findsOneWidget);
    await tester.tap(find.text('Starten').last);
    await settle(tester);
    expect(find.text('Alles neu laden?'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await settle(tester);
    expect(server.sent.last.$2, '/tasks/files');
    await tester.tap(find.text('Starten').last);
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Neu laden'));
    await settle(tester);
    expect(server.sent.last.$2, '/tasks/refresh');
    // Darunter das Protokoll, neueste zuerst, mit übersetzten Einträgen
    await tester.scrollUntilVisible(
      find.text('PROTOKOLL'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(
      find.text(
        'Nicht gelöscht: Musik/A/desktop.ini · Ordner nur lesbar eingehängt',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '„Automatisch abgleichen“ abgebrochen: MusicBrainz nimmt gerade keine '
        'Anfragen mehr an: Limit erreicht. Später noch einmal.',
      ),
      findsOneWidget,
    );
    expect(find.text('„Alle Bibliotheken einlesen“ gestartet'), findsOneWidget);
    expect(find.text('Ältere laden'), findsNothing, reason: 'unter 50');

    await tester.ensureVisible(find.text('Sicherung'));
    await tester.tap(find.text('Sicherung'));
    await settle(tester);
    expect(
      find.textContaining('couchowl-1798560000.db · 3,0 MB'),
      findsOneWidget,
    );
    // Zurückspielen erst nach der Rückfrage. Die Meldung vom Speichern vorhin weicht.
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
        .clearSnackBars();
    await tester.tap(find.byTooltip('Zurückspielen'));
    await settle(tester);
    expect(find.textContaining('Alles seit dieser Sicherung'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Zurückspielen'));
    await settle(tester);
    expect(server.sent.last.$2, '/backups/couchowl-1798560000.db/restore');
    expect(find.textContaining('startet neu'), findsOneWidget);

    await tester.tap(find.text('Benutzer'));
    await settle(tester);
    expect(find.text('kind · Benutzer'), findsOneWidget);
    // Das eigene Konto lässt sich nicht entfernen
    expect(find.byTooltip('Entfernen'), findsOneWidget);
    // Neues Konto ohne Passwort: Hinweis am Feld, nichts geht an den Server
    await tester.tap(find.text('Konto anlegen'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'claudia');
    await tester.tap(find.text('Speichern'));
    await settle(tester);
    expect(find.text('Bitte ein Passwort setzen.'), findsOneWidget);
    expect(server.sent.any((r) => r.$1 == 'POST' && r.$2 == '/users'), false);
    await tester.tap(find.text('Abbrechen'));
    await settle(tester);

    // Nur noch die Dateien; offene Titel stehen unter „Abgleich prüfen“
    await tester.ensureVisible(find.text('Metadaten-Dateien'));
    await tester.tap(find.text('Metadaten-Dateien'));
    await settle(tester);
    expect(find.text('Metadaten-Dateien schreiben'), findsOneWidget);
    expect(find.text('Alte NFO-Dateien aufräumen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('Auf allen Geräten gleich: Einstellungen wandern mit dem Konto', (
    tester,
  ) async {
    // Das Konto hat den Schalter an: Die App übernimmt beim Start, was dort liegt
    final settings = await open(
      tester,
      const Size(390, 844),
      preferences: {
        'sync': true,
        'appearance': 'light',
        'accent': 1,
        'glow_strength': 1,
      },
    );
    expect(
      (settings.appearance, settings.accent, settings.glow),
      (Appearance.light, 1, 1.0),
    );
    expect(settings.sameOnAllDevices, true);
    // Eine Änderung geht einzeln zum Server
    await tester.runAsync(() => settings.setAutoplayNext(false));
    expect(server.preferences['autoplay_next'], false);
    // Ausschalten: Der Server erfährt es, danach bleibt alles auf dem Gerät
    await tester.runAsync(() => settings.setSameOnAllDevices(false));
    expect(server.preferences['sync'], false);
    await tester.runAsync(() => settings.setAccent(2));
    expect(server.preferences['accent'], 1);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  appTest('Ohne den Schalter bleibt das Gerät bei seinen Einstellungen', (
    tester,
  ) async {
    final settings = await open(
      tester,
      const Size(390, 844),
      preferences: {'appearance': 'light'},
    );
    expect(settings.appearance, Appearance.dark);
    await tester.runAsync(() => settings.setAccent(2));
    expect(server.sent.where((s) => s.$2 == '/me/preferences'), isEmpty);
  });

  appTest(
    'Puffer und Warten: je Gerät wählbar, Unbekanntes fällt auf die Vorgabe',
    (tester) async {
      final settings = await open(tester, const Size(1440, 900));
      expect(settings.bufferMb, 256);
      await tester.tap(find.byTooltip('Konto und Einstellungen'));
      await settle(tester);
      await tester.tap(find.text('Einstellungen'));
      await settle(tester);
      await tester.tap(find.text('Wiedergabe').first);
      await settle(tester);
      await tester.ensureVisible(find.text('256 MB'));
      await tester.tap(find.text('256 MB'));
      await settle(tester);
      await tester.tap(find.text('1024 MB').last);
      await settle(tester);
      expect(settings.bufferMb, 1024);
      // Höchstens 1024 MB im Arbeitsspeicher, dazu auf dem Gerät (Vorgabe: aus)
      expect(settings.bufferOnDisk, false);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('1024 MB'));
      await settle(tester);
      expect(find.text('2048 MB'), findsNothing);
      await tester.tap(find.text('8 GB auf dem Gerät').last);
      await settle(tester);
      expect((settings.bufferMb, settings.bufferOnDisk), (8192, true));
      // Warten auf den Server: Vorgabe 2 Minuten, wählbar bis 10
      expect(settings.serverWaitMin, 2);
      await tester.tap(find.text('2 min'));
      await settle(tester);
      await tester.tap(find.text('10 min').last);
      await settle(tester);
      expect(settings.serverWaitMin, 10);
      // Der Testserver wandelt ohne Grafikeinheit um: Das steht unter den Einstellungen
      expect(find.textContaining('ohne Grafikeinheit'), findsOneWidget);
      // Bleibt beim Gerät, auch wenn die Einstellungen mit dem Konto wandern
      expect(server.sent.where((s) => s.$2 == '/me/preferences'), isEmpty);
      final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
      await tester.runAsync(() => prefs.setInt('buffer_mb', 2048));
      expect(settings.bufferMb, 256);
      await tester.runAsync(() => prefs.setInt('buffer_mb', 300));
      await tester.runAsync(() => prefs.setInt('server_wait_min', 3));
      expect((settings.bufferMb, settings.serverWaitMin), (256, 2));
      expect(tester.takeException(), isNull);
    },
  );

  appTest('Bibliotheken: Bereich der Einstellungen, auch aus dem Menü', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    // Das Menü der Startseite öffnet die Einstellungen mit dem Bereich daneben
    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Bibliotheken').last);
    await settle(tester);
    expect(find.text('Metadaten-Quellen'), findsOneWidget);
    expect(find.text('Filme · Filme'), findsOneWidget);
    await tester.tap(find.byTooltip('Neu einlesen'));
    await settle(tester);
    expect(
      server.sent.any((s) => s == ('POST', '/libraries/1/scan', null)),
      true,
    );
    expect(find.text('Bibliothek anlegen'), findsOneWidget);
    // Übergangenes steht vollständig mit Grund in einem Fenster
    await tester.tap(find.text('2 nicht eingelesen'));
    await settle(tester);
    expect(find.text('Gesperrt (2020)'), findsOneWidget);
    expect(
      find.text('Nicht lesbar – Leserechte des Benutzers prüfen'),
      findsOneWidget,
    );
    expect(
      find.text('DVD- oder Blu-ray-Ordner, kann nicht abgespielt werden'),
      findsOneWidget,
    );
    await tester.tap(find.text('Schließen').last);
    await settle(tester);
    // Mehr Dateien als Titel: welche Filme mehrere Fassungen haben
    await tester.tap(find.text('1 Titel mit mehreren Dateien'));
    await settle(tester);
    expect(find.text('Rostrot · 2022'), findsOneWidget);
    expect(find.text('Rostrot - 4K.mkv'), findsOneWidget);
    await tester.tap(find.text('Schließen').last);
    await settle(tester);

    // Anlegen mit allem aus „Bibliothek bearbeiten“, schon vor dem ersten Einlesen
    await tester.tap(find.text('Bibliothek anlegen'));
    await settle(tester);
    expect(
      find.text(
        'Alles hier lässt sich später unter „Bibliothek bearbeiten“ ändern.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await settle(tester);
    await tester.tap(find.text('Serien').last);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Cover auf der Titelseite').last);
    await settle(tester);
    await tester.tap(find.text('Automatischer Abgleich').last);
    await settle(tester);
    await tester.tap(
      find.bySemanticsLabel('Nach jedem Einlesen abgleichen').last,
    );
    await settle(tester);
    await tester.tap(find.text('Anlegen und einlesen'));
    await settle(tester);
    final sent = server.body('POST', '/libraries') as Map;
    expect(
      (sent['path'], sent['name'], sent['show_poster']),
      ('Serien', 'Serien', false),
    );
    expect((sent['auto_match'] as Map)['enabled'], false);
    await settle(tester);
    expect(find.text('Anlegen und einlesen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  appTest('Bibliothek anlegen: Musik mit eigenem automatischem Abgleich', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Bibliotheken').last);
    await settle(tester);
    await tester.tap(find.text('Bibliothek anlegen'));
    await settle(tester);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await settle(tester);
    await tester.tap(find.text('Serien').last);
    await settle(tester);
    await tester.tap(find.text('Musik').last);
    await settle(tester);
    await tester.tap(find.text('Automatischer Abgleich').last);
    await settle(tester);
    expect(find.text('1 · MusicBrainz'), findsOneWidget);
    expect(find.text('1 · TMDB'), findsNothing);
    await tester.tap(find.bySemanticsLabel('3 · fanart.tv').last);
    await settle(tester);
    await tester.tap(find.text('Anlegen und einlesen'));
    await settle(tester);
    final sent = server.body('POST', '/libraries') as Map;
    expect(sent['kind'], 'music');
    expect(sent.containsKey('show_poster'), false);
    final auto = sent['auto_match'] as Map;
    expect((auto['musicbrainz'], auto['fanart']), (true, false));
    expect(auto.containsKey('tmdb'), false);
    expect(tester.takeException(), isNull);
  });

  appTest('Kontomenü: klappt unter dem Profilbild auf, Esc schließt', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    final avatar = tester.getRect(find.byTooltip('Konto und Einstellungen'));
    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    // Unter dem Bild, die Leiste bleibt frei
    expect(
      tester.getRect(find.text('Einstellungen').last).top,
      greaterThan(avatar.bottom),
    );
    expect(find.text('Verwalter'), findsOneWidget);
    // Offen in „Abgleich prüfen“: ein Film und ein Album
    expect(find.text('2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.text('Verwalter'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  appTest('Automatischer Abgleich: Einstellung je Bibliothek', (tester) async {
    await open(tester, const Size(1440, 900));
    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Bibliotheken').last);
    await settle(tester);
    await tester.tap(find.byTooltip('Bearbeiten'));
    await settle(tester);
    expect(find.text('Bibliothek bearbeiten · Filme'), findsOneWidget);
    expect(find.text('So wird „passt zu“ gezählt'), findsOneWidget);
    expect(find.text('Nummer aus der NFO (TMDB, IMDb, TVDB)'), findsOneWidget);
    // Ein Schalter speichert sofort
    await tester.tap(find.bySemanticsLabel('Titel ohne Nummer suchen').last);
    await settle(tester);
    expect(
      (server.body('PUT', '/libraries/1/auto-match') as Map)['search'],
      false,
    );
    // Ein Kästchen ebenso
    await tester.ensureVisible(find.text('Logo'));
    await tester.tap(find.text('Logo'));
    await settle(tester);
    expect((server.body('PUT', '/libraries/1/auto-match') as Map)['fields'], [
      'plot',
      'cover',
      'logo',
    ]);
    expect(tester.takeException(), isNull);
  });

  appTest('Automatischer Abgleich: eigene Einstellungen für Musik', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    server.music = true;
    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Bibliotheken').last);
    await settle(tester);
    await tester.tap(find.byTooltip('Bearbeiten').last);
    await settle(tester);
    expect(find.text('Bibliothek bearbeiten · Musik'), findsOneWidget);
    expect(find.text('1 · MusicBrainz'), findsOneWidget);
    expect(find.text('2 · TheAudioDB'), findsOneWidget);
    expect(find.text('3 · fanart.tv'), findsOneWidget);
    expect(find.text('MusicBrainz-Nummer aus den Tags gleich'), findsOneWidget);
    expect(find.text('Handlung'), findsNothing);
    await tester.tap(find.bySemanticsLabel('2 · TheAudioDB').last);
    await settle(tester);
    expect(
      (server.body('PUT', '/libraries/2/auto-match') as Map)['audiodb'],
      false,
    );
    await tester.ensureVisible(find.text('Label'));
    await tester.tap(find.text('Label'));
    await settle(tester);
    expect((server.body('PUT', '/libraries/2/auto-match') as Map)['fields'], [
      'cover',
      'year',
      'genre',
      'artist_info',
    ]);
    await tester.ensureVisible(find.text('Allgemein'));
    await tester.tap(find.text('Allgemein'));
    await settle(tester);
    expect(find.text('Musik'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(1440, 900),
    const Size(1024, 1366),
    const Size(390, 844),
  ]) {
    appTest(
      'Abgleich prüfen: Liste, Poster groß, Passt, ${size.width.round()}',
      (tester) async {
        await open(tester, size);
        await tester.tap(find.byTooltip('Konto und Einstellungen'));
        await settle(tester);
        await tester.tap(find.text('Einstellungen').last);
        await settle(tester);
        await tester.ensureVisible(find.text('Abgleich prüfen').last);
        await tester.tap(find.text('Abgleich prüfen').last);
        await settle(tester);
        expect(find.text('Zwei Treffer dicht beieinander'), findsNWidgets(2));
        expect(find.text('72 %'), findsOneWidget);
        // Das eigene Plakat kurz groß; ein Tipp irgendwo schließt es
        await tester.tap(find.bySemanticsLabel('Rostrot').first);
        await settle(tester);
        expect(find.byType(ModalBarrier), findsWidgets);
        await tester.tapAt(const Offset(20, 20));
        await settle(tester);
        expect(find.text('Zwei Treffer dicht beieinander'), findsNWidgets(2));
        // Titel und Alben in einer Liste, mit Schild und Künstler
        expect(find.text('FILM'), findsOneWidget);
        expect(find.text('ALBUM'), findsOneWidget);
        expect(find.text('88 %'), findsOneWidget);
        expect(find.textContaining('Vektor 84 · 11 Stücke'), findsWidgets);
        await tester.ensureVisible(find.text('Passt').last);
        await tester.tap(find.text('Passt').last);
        await settle(tester);
        expect(
          server.sent.any(
            (s) => s == ('POST', '/auto-match/review/7/accept', null),
          ),
          true,
        );
        await tester.ensureVisible(find.text('Passt').first);
        await tester.tap(find.text('Passt').first);
        await settle(tester);
        expect(
          server.sent.any(
            (s) => s == ('POST', '/auto-match/review/albums/1/accept', null),
          ),
          true,
        );
        // Alles Offene der Reihe nach im Abgleich-Fenster
        expect(find.text('2 offen'), findsOneWidget);
        await tester.tap(find.text('Der Reihe nach abgleichen'));
        await settle(tester);
        await settle(tester);
        expect(find.text('Rostrot').last, findsOneWidget);
        expect(find.byIcon(Icons.close), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  }

  appTest('Für dich gemischt: Kachel spielt die Mischung', (tester) async {
    _FakeEngine.opened.clear();
    await open(tester, const Size(1440, 900));
    await tester.tap(find.text('Musik').first);
    await settle(tester);
    await settle(tester);
    expect(find.text('Mix: Synthwave'), findsOneWidget);
    expect(find.text('12 Stücke · dein Lieblingsgenre'), findsOneWidget);
    await tester.tap(find.text('Mix: Synthwave'));
    await settle(tester);
    expect(MusicPlayer.instance.current?.track.title, 'Spiegelsee');
    await tester.runAsync(MusicPlayer.instance.end);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  appTest(
    'Anmeldeseite: Bereich der Einstellungen, Schalter speichern sofort',
    (tester) async {
      await open(tester, const Size(1440, 900));
      await tester.tap(find.byTooltip('Konto und Einstellungen'));
      await settle(tester);
      await tester.tap(find.text('Anmeldeseite').last);
      await settle(tester);
      expect(find.text('Metadaten-Quellen'), findsOneWidget);
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is SettingSwitch && w.label == 'Plakatwand zeigen',
        ),
      );
      await settle(tester);
      expect(server.loginPage['show_wall'], false);
      expect(tester.takeException(), isNull);
    },
  );

  appTest(
    'Wiedergabe-Karte: Ton und Untertitel vorwählen, der Player bekommt sie',
    (tester) async {
      PlayRequest? played;
      playerBuilder = (request) {
        played = request;
        return const Scaffold(body: Text('Player'));
      };
      addTearDown(() => playerBuilder = PlayerPage.new);
      await open(tester, const Size(1440, 900));
      await openFilm(tester);
      expect(find.text('Deutsch · EAC3 5.1'), findsOneWidget);
      await tester.tap(find.byTooltip('Ton'));
      await settle(tester);
      await tester.tap(find.text('Englisch · AC3 5.1').last);
      await settle(tester);
      await tester.tap(find.byTooltip('Untertitel'));
      await settle(tester);
      await tester.tap(find.text('Deutsch').last);
      await settle(tester);
      await tester.tap(find.text('Abspielen').first);
      await settle(tester);
      expect((played!.audio, played!.subtitle), (1, 0));
      expect(tester.takeException(), isNull);
    },
  );

  appTest('Handy: „Alle“ bei Weiterschauen mit X zum Herausnehmen', (
    tester,
  ) async {
    await open(
      tester,
      const Size(390, 844),
      resume: [
        {'file_id': 3, 'title_id': 7, 'position_s': 600, 'duration_s': 6720},
      ],
    );
    await tester.ensureVisible(find.text('Alle'));
    await tester.tap(find.text('Alle'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Rostrot aus Weiterschauen nehmen'));
    await settle(tester);
    expect(
      server.sent.any((s) => s.$1 == 'DELETE' && s.$2 == '/continue/7'),
      true,
    );
    expect(find.byTooltip('Rostrot aus Weiterschauen nehmen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  appTest(
    'Übersicht: volle Handlung, Besetzung in zwei Zeilen, dann „Alle anzeigen“',
    (tester) async {
      await open(tester, const Size(1440, 900));
      server.extraActors = 20;
      await openFilm(tester);
      expect(find.text('Handlung'), findsOneWidget);
      // Höchstens zwei Zeilen; der Rest steht im Reiter „Besetzung“
      expect(find.text('Statist 1'), findsOneWidget);
      expect(find.text('Statist 20'), findsNothing);
      await tester.ensureVisible(find.text('Alle 22 anzeigen'));
      await tester.tap(find.text('Alle 22 anzeigen'));
      await settle(tester);
      expect(find.text('Statist 20'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  appTest('Handy: Serie mit Pille, voller Handlung und Besetzung', (
    tester,
  ) async {
    await open(tester, const Size(390, 844));
    await openFilm(tester);
    await tester.ensureVisible(find.text('Alba Ruiz'));
    await tester.tap(find.text('Alba Ruiz'));
    await settle(tester);
    await settle(tester);
    await tester.ensureVisible(find.text('als Ida · 12 Folgen'));
    await tester.tap(find.text('als Ida · 12 Folgen'));
    await settle(tester);
    await settle(tester);
    expect(find.byType(PillTabs), findsOneWidget);
    expect(find.text('Über die Serie'), findsOneWidget);
    // „Übersicht“ springt nach unten zur Handlung
    await tester.tap(
      find.descendant(
        of: find.byType(PillTabs),
        matching: find.text('Übersicht'),
      ),
    );
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getTopLeft(find.text('Über die Serie')).dy, lessThan(844));
    expect(tester.takeException(), isNull);
  });

  appTest('iPad hochkant: Suchfeld wird zum Knopf, alle Reiter sichtbar', (
    tester,
  ) async {
    await open(
      tester,
      const Size(1024, 1366),
      resume: [
        {
          'file_id': 3,
          'title_id': 7,
          'position_s': 600,
          'duration_s': 6720,
          'season': 1,
          'episode': 2,
        },
      ],
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Titel, Personen, Songs …'), findsNothing);
    expect(find.byIcon(Icons.search), findsOneWidget);
    final watchlist = tester.getRect(find.text('Merkliste').first);
    expect(watchlist.right, lessThan(1024));
    // Auf der Kachel steht Staffel und Folge ausgeschrieben
    expect(find.textContaining('Staffel 1 · Folge 2'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  appTest('Breitbild: Suchfeld neben den Reitern', (tester) async {
    await open(tester, const Size(1440, 900));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Titel, Personen, Songs …'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('Folge: Text öffnet die Beschreibung, gesehen je Folge', (
    tester,
  ) async {
    await open(tester, const Size(1440, 900));
    await openFilm(tester);
    await tester.tap(find.text('Alba Ruiz'));
    await settle(tester);
    await settle(tester);
    await tester.ensureVisible(find.text('als Ida · 12 Folgen'));
    await tester.tap(find.text('als Ida · 12 Folgen'));
    await settle(tester);
    await settle(tester);
    await tester.ensureVisible(find.text('Staffel 2').first);
    await tester.tap(find.text('Staffel 2').first);
    await settle(tester);
    await tester.ensureVisible(find.text('Folge 22'));
    await tester.tap(find.text('Folge 22'));
    await settle(tester);
    expect(find.text('Staffel 2 · Folge 2'), findsOneWidget);
    expect(find.text('Eine Nacht im Spiegelkabinett.'), findsOneWidget);
    await tester.tap(find.text('Als gesehen markieren'));
    await settle(tester);
    expect(server.sent.last.$2, '/titles/9/seen');
    expect(server.sent.last.$3, {'seen': true, 'file': 22});
    // Ohne Beschreibung ein Hinweis
    await tester.ensureVisible(find.text('Folge 21'));
    await tester.tap(find.text('Folge 21'));
    await settle(tester);
    expect(find.text('Keine Beschreibung vorhanden'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('Darsteller ohne Biografie: kurzer Hinweis', (tester) async {
    await open(tester, const Size(1440, 900));
    server.personInfo = {'birthday': '1986-03-14'};
    await openFilm(tester);
    await tester.tap(find.text('Alba Ruiz'));
    await settle(tester);
    await settle(tester);
    expect(find.textContaining('* 14. März 1986 · '), findsOneWidget);
    expect(find.text('Keine Biografie vorhanden'), findsOneWidget);
    expect(find.text('Mehr lesen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  appTest('Weiterschauen: Bearbeiten nimmt einen Titel per X heraus', (
    tester,
  ) async {
    await open(
      tester,
      const Size(1440, 900),
      resume: [
        {'file_id': 3, 'title_id': 7, 'position_s': 600, 'duration_s': 6720},
      ],
    );
    expect(find.text('Weiterschauen'), findsOneWidget);
    expect(find.byTooltip('Rostrot aus Weiterschauen nehmen'), findsNothing);
    await tester.ensureVisible(find.text('Bearbeiten'));
    await tester.tap(find.text('Bearbeiten'));
    await settle(tester);
    await tester.tap(find.byTooltip('Rostrot aus Weiterschauen nehmen'));
    await settle(tester);
    expect(
      server.sent.any((s) => s.$1 == 'DELETE' && s.$2 == '/continue/7'),
      true,
    );
    expect(find.text('Weiterschauen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  appTest('Handy: Bereiche der Einstellungen öffnen eigene Seiten', (
    tester,
  ) async {
    await open(tester, const Size(360, 640));
    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Einstellungen'));
    await settle(tester);
    for (final area in [
      'Konto',
      'Wiedergabe',
      'Startseite anpassen',
      'Bibliotheken',
      'Anmeldeseite',
      'Über',
    ]) {
      await tester.ensureVisible(find.text(area).first);
      await tester.tap(find.text(area).first);
      await settle(tester);
      // Erst wenn die neue Seite ganz da ist, liegt die alte nicht mehr darunter
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: area);
      await tester.tap(find.text('Zurück').first);
      await settle(tester);
      // Der Übergang zurück braucht länger als die Antworten des Servers
      await tester.pump(const Duration(milliseconds: 400));
    }
  });
}

void appTest(
  String name,
  Future<void> Function(WidgetTester) body,
) => testWidgets(name, (tester) async {
  await body(tester);
  // Antworten, die noch unterwegs sind, erst ankommen lassen: Sonst legt die Verbindung
  // ihren Zeitgeber nach dem letzten Vorspulen an, und der Test endet mit einem offenen
  await settle(tester);
  await tester.pump(const Duration(seconds: 16));
});

/// Echte Netzantworten kommen nur außerhalb der Testuhr an.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}
