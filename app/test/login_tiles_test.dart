import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:couchowl/core/api.dart';
import 'package:couchowl/core/app_info.dart';
import 'package:couchowl/core/app_settings.dart';
import 'package:couchowl/core/session.dart';
import 'package:couchowl/core/playback.dart';
import 'package:couchowl/main.dart';
import 'package:couchowl/pages/player_page.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kleiner echter Webserver in der Rolle unseres Servers im Heimnetz.
class _Server {
  _Server._(this._http);
  final HttpServer _http;

  List<String> accounts = ['Mara', 'Jonas', 'Kinder', 'Gast'];

  /// Bilder der Plakatwand, unter `/wall/<Nummer>`
  List<List<int>> posters = [];
  final logins = <Object?>[];

  /// Stand des Kontos beim Film
  double position = 0;
  bool seen = false;
  bool watchlist = false;

  Map<String, Object?> get film => {
    ..._film,
    'seen': seen,
    'watchlist': watchlist,
  };

  String get url => 'http://127.0.0.1:${_http.port}';

  static Future<_Server> start() async {
    final s = _Server._(await HttpServer.bind('127.0.0.1', 0));
    s._http.listen(s._answer);
    return s;
  }

  Future<void> close() => _http.close(force: true);

  Future<void> _answer(HttpRequest r) async {
    final body = await utf8.decodeStream(r);
    void json(Object data, [int status = 200]) => r.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(data));
    switch (r.uri.path) {
      case '/api/v1/system':
        json({
          'name': Api.serverName,
          'id': 'S1',
          'version': '0.1.0',
          'setup_required': false,
        });
      case '/api/v1/system/login-page':
        json({
          'accounts': [
            for (final name in accounts)
              {'username': name.toLowerCase(), 'display_name': name},
          ],
          'wall': [for (var i = 0; i < posters.length; i++) '/wall/$i'],
        });
      case '/api/v1/auth/login':
        final login = jsonDecode(body) as Map;
        logins.add('${login['username']}:${login['password']}');
        login['password'] == 'richtig'
            ? json({'access_token': 'a', 'refresh_token': 'r'})
            : json({'code': 'invalid_credentials'}, 401);
      case '/api/v1/me':
        json({
          'id': 1,
          'username': 'jonas',
          'display_name': 'Jonas',
          'is_admin': false,
        });
      case '/api/v1/libraries':
        json([
          {
            'id': 1,
            'name': 'Filme',
            'kind': 'movies',
            'path': 'Filme',
            'titles': 1,
            'scan': {'running': false, 'finished': 1, 'titles': 1, 'files': 1},
          },
        ]);
      case '/api/v1/titles':
        json([film]);
      case '/api/v1/continue':
        json([
          if (position > 0)
            {
              'file_id': 3,
              'title_id': 7,
              'position_s': position,
              'duration_s': 6720.0,
              'has_thumb': false,
            },
        ]);
      case '/api/v1/titles/7/watchlist':
        watchlist = (jsonDecode(body) as Map)['on'] as bool;
        r.response.statusCode = 204;
      case '/api/v1/titles/7/seen':
        seen = (jsonDecode(body) as Map)['seen'] as bool;
        r.response.statusCode = 204;
      case '/api/v1/titles/7':
        json({
          ...film,
          'original_title': 'Rust Red',
          'plot': 'Ein Kopfgeld, eine Wüste und ein Pferd.',
          'tagline': null,
          'rating': 7.4,
          'premiered': '2022-03-01',
          'files': [
            {
              'id': 3,
              'name': 'Rostrot (2022).mkv',
              'size': 41016516608,
              'position_s': position,
              'seen': seen,
              'media': {
                'duration_s': 6720.0,
                'container': 'matroska',
                'video': {
                  'codec': 'hevc',
                  'width': 3840,
                  'height': 1600,
                  'hdr': 'hdr10',
                },
                'audio': [
                  {
                    'codec': 'eac3',
                    'channels': 6,
                    'language': 'ger',
                    'title': null,
                    'default': true,
                  },
                ],
                'subtitles': <Object>[],
              },
            },
          ],
          'seasons': <Object>[],
        });
      case final path when path.startsWith('/wall/'):
        r.response
          ..headers.contentType = ContentType('image', 'png')
          ..add(posters[int.parse(path.substring(6))]);
      default:
        json({'code': 'not_found'}, 404);
    }
    await r.response.close();
  }
}

const _film = {
  'id': 7,
  'library_id': 1,
  'kind': 'movie',
  'title': 'Rostrot',
  'year': 2022,
  'age': 12,
  'runtime_min': 112,
  'color': '#1E9E6B',
  'genres': ['Western'],
  'added_at': 0,
  'has_poster': false,
  'has_backdrop': false,
  'has_plot': true,
  'video_width': 3840,
  'video_height': 1600,
};

void main() {
  late _Server server;

  setUpAll(() async {
    PackageInfo.setMockInitialValues(
      appName: appName,
      packageName: 'test',
      version: '0.1.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await loadAppInfo();
    final font = File('assets/fonts/Manrope.ttf').readAsBytesSync();
    await (FontLoader(
      'Manrope',
    )..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  /// Startet die App mit gemerkter Server-Adresse und wartet die echten Anfragen ab.
  Future<void> open(
    WidgetTester tester,
    Size size, {
    String appearance = 'dark',
    String? lastUser,
    List<String>? accounts,
    List<List<int>> posters = const [],
  }) async {
    // Echte Verbindungen zum Testserver zulassen
    HttpOverrides.global = null;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    server = (await tester.runAsync(_Server.start))!
      ..accounts = accounts ?? ['Mara', 'Jonas', 'Kinder', 'Gast']
      ..posters = posters;
    addTearDown(() => tester.runAsync(server.close));
    SharedPreferences.setMockInitialValues({
      'appearance': appearance,
      'locale': 'de',
      'server_url': server.url,
      'last_username': ?lastUser,
    });
    FlutterSecureStorage.setMockInitialValues({});
    final (session, settings) = (await tester.runAsync(
      () async => (await Session.load(), await AppSettings.load()),
    ))!;
    await tester.pumpWidget(MediaApp(session: session, settings: settings));
    await settle(tester);
  }

  for (final appearance in ['dark', 'oled', 'light']) {
    appTest('Kacheln auf dem kleinen Handy, Darstellung $appearance', (
      tester,
    ) async {
      // Ein Überlauf ließe den Test scheitern
      await open(tester, const Size(360, 640), appearance: appearance);
      expect(find.text('Wer schaut heute?'), findsOneWidget);
      for (final name in ['Mara', 'Jonas', 'Kinder', 'Gast']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Benutzername'), findsNothing);
    });
  }

  appTest('Anmelden über eine Kachel', (tester) async {
    await open(tester, const Size(1440, 900), lastUser: 'Kinder');
    // Vorgewählt ist, wer sich hier zuletzt angemeldet hat
    expect(find.text('Passwort für Kinder'), findsOneWidget);

    // Ohne Passwort geht keine Anfrage hinaus
    await tester.tap(find.text('Los'));
    await settle(tester);
    expect(find.text('Bitte ausfüllen'), findsOneWidget);
    expect(server.logins, isEmpty);

    await tester.tap(find.text('J'));
    await settle(tester);
    expect(find.text('Passwort für Jonas'), findsOneWidget);
    expect(find.text('Bitte ausfüllen'), findsNothing);

    await tester.enterText(find.byType(TextField), 'falsch');
    await tester.tap(find.text('Los'));
    await settle(tester);
    expect(find.text('Benutzername oder Passwort ist falsch.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'richtig');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await settle(tester);
    expect(server.logins, ['jonas:falsch', 'jonas:richtig']);

    // Startseite nach Entwurf: Reiter, „Heute für dich“ und die Reihen
    await settle(tester);
    expect(find.text('Heute für dich'), findsOneWidget);
    // Angefangen ist noch nichts
    expect(find.text('Weiterschauen'), findsNothing);
    expect(find.text('Merkliste'), findsOneWidget);

    // Titelseite: Angaben als Marken, Wiedergabe aus der Datei
    await tester.tap(find.text('Rostrot').first);
    await settle(tester);
    await settle(tester);
    expect(find.text('Western · 2022 · 1 Std. 52 Min.'), findsOneWidget);
    for (final tag in ['FSK 12', '4K', 'HDR10', '5.1']) {
      expect(find.text(tag), findsOneWidget);
    }
    expect(find.text('7,4 NFO', findRichText: true), findsOneWidget);
    // Oben gekürzt, in der Übersicht unter „Handlung“ ganz
    expect(
      find.text('Ein Kopfgeld, eine Wüste und ein Pferd.'),
      findsNWidgets(2),
    );
    expect(find.text('Handlung'), findsOneWidget);
    // Ohne Kapitel und Extras gibt es diese Reiter nicht
    expect(find.text('Übersicht'), findsOneWidget);
    expect(find.text('Kapitel'), findsNothing);
    expect(find.text('Extras'), findsNothing);
    // Breitbild in 4K (3840 × 1600) zählt als 4K
    expect(find.text('4K HDR10 · 38,2 GB'), findsOneWidget);
    expect(find.text('Deutsch · EAC3 5.1'), findsOneWidget);
    expect(find.text('Abspielen'), findsOneWidget);
    // Die Seite trägt die Farbe des Plakats (grün), die Startseite die feste (orange)
    Color fill(String on) =>
        Theme.of(tester.element(find.text(on))).colorScheme.primary;
    expect(HSLColor.fromColor(fill('Abspielen')).hue, closeTo(156, 1));

    // Zurück zur Startseite: Sie lädt neu, ohne Fehler
    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle(tester);
    await settle(tester);
    expect(find.text('Heute für dich'), findsOneWidget);
    expect(fill('Heute für dich'), const Color(0xFFEE8A3C));
    expect(tester.takeException(), isNull);

    // Reiter „Filme“: Bibliothek mit Filtern; die Marke „4K“ steht auf dem Plakat
    await tester.tap(find.text('Filme'));
    await settle(tester);
    // Filme beginnen mit A–Z
    expect(find.text('Sortieren: Titel A–Z'), findsOneWidget);
    expect(find.text('2022'), findsOneWidget);
    // Der Film hat eine Beschreibung, also bleibt unter „Ohne Metadaten“ nichts übrig
    await tester.tap(find.text('Ohne Metadaten'));
    await settle(tester);
    expect(find.text('Kein Titel passt zu dieser Auswahl.'), findsOneWidget);
    await tester.tap(find.text('Alle'));
    await settle(tester);
    expect(find.text('2022'), findsOneWidget);
    // Buchstabenleiste: stellt auf A–Z um, auch nach einer anderen Sortierung
    await tester.tap(find.text('Sortieren: Titel A–Z'));
    await settle(tester);
    await tester.tap(find.text('zuletzt hinzugefügt').last);
    await settle(tester);
    expect(find.text('Sortieren: zuletzt hinzugefügt'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Springe zu R'));
    await settle(tester);
    expect(find.text('Sortieren: Titel A–Z'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('Handy: Leiste unten, Bühne, Filmseite, Bibliothek', (tester) async {
    await open(tester, const Size(390, 844), lastUser: 'Jonas');
    await tester.enterText(find.byType(TextField), 'richtig');
    await tester.tap(find.text('Los'));
    await settle(tester);
    await settle(tester);
    // Überschrift und gewählter Reiter der Leiste; die oberen Reiter gibt es hier nicht
    expect(find.text('Für dich'), findsNWidgets(2));
    expect(find.text('Merkliste'), findsNothing);
    expect(
      find.text('Western · 2022 · 1 Std. 52 Min. · 4K', findRichText: true),
      findsOneWidget,
    );

    await tester.tap(find.text('Rostrot').first);
    await settle(tester);
    await settle(tester);
    for (final label in ['Merken', 'Gesehen', 'Bearbeiten']) {
      expect(find.text(label), findsOneWidget);
    }
    // Der Film hat keinen Trailer: kein Knopf dafür
    expect(find.text('Trailer'), findsNothing);
    expect(find.text('4K HDR10 · Deutsch · EAC3 5.1 · UT aus'), findsOneWidget);
    expect(
      HSLColor.fromColor(
        Theme.of(tester.element(find.text('Merken'))).colorScheme.primary,
      ).hue,
      closeTo(156, 1),
    );
    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle(tester);
    await settle(tester);

    await tester.tap(find.bySemanticsLabel('Filme'));
    await settle(tester);
    expect(find.text('1 Film · Titel A–Z'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Springe zu R'));
    await settle(tester);
    expect(find.text('1 Film · Titel A–Z'), findsOneWidget);
    // Die Filterreihe läuft über den Rand hinaus
    await tester.ensureVisible(find.text('Ohne Metadaten'));
    await tester.tap(find.text('Ohne Metadaten'));
    await settle(tester);
    expect(find.text('Kein Titel passt zu dieser Auswahl.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('Abspielen, Fortsetzen, Merkliste, Gesehen', (tester) async {
    // Der echte Player braucht den Abspielkern des Geräts
    final real = playerBuilder;
    addTearDown(() => playerBuilder = real);
    PlayRequest? played;
    playerBuilder = (request) {
      played = request;
      return Scaffold(body: Text('Player: ${request.title}'));
    };
    await open(tester, const Size(1440, 900), lastUser: 'Jonas');
    await tester.enterText(find.byType(TextField), 'richtig');
    await tester.tap(find.text('Los'));
    await settle(tester);
    await settle(tester);
    await tester.tap(find.text('Filme'));
    await settle(tester);
    // Ohne Plakat steht der Name auch auf der Kachel; das Jahr gibt es nur einmal
    await tester.tap(find.text('2022'));
    await settle(tester);
    await settle(tester);

    await tester.tap(find.text('Abspielen'));
    await settle(tester);
    expect(find.text('Player: Rostrot'), findsOneWidget);
    expect((played!.items.single.file.id, played!.index), (3, 0));
    // Bis Minute 30 geschaut, dann zurück: Die Seite lädt den Stand neu
    server.position = 1800;
    Navigator.of(tester.element(find.text('Player: Rostrot'))).pop();
    await settle(tester);
    await settle(tester);
    expect(find.text('Fortsetzen'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Zur Merkliste'));
    await settle(tester);
    expect(server.watchlist, true);
    expect(find.bySemanticsLabel('Von der Merkliste nehmen'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Als gesehen markieren'));
    await settle(tester);
    expect(server.seen, true);
    expect(find.bySemanticsLabel('Als ungesehen markieren'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle(tester);
    await settle(tester);
    // Merkliste zeigt den Film; unter „Ungesehen“ fehlt er
    await tester.tap(find.text('Merkliste'));
    await settle(tester);
    expect(find.text('2022'), findsOneWidget);
    await tester.tap(find.text('Filme'));
    await settle(tester);
    await tester.tap(find.text('Ungesehen'));
    await settle(tester);
    expect(find.text('Kein Titel passt zu dieser Auswahl.'), findsOneWidget);
    // Startseite: die Reihe „Weiterschauen“ mit dem Rest des Films
    await tester.tap(find.text('Für dich'));
    await settle(tester);
    expect(find.text('Weiterschauen'), findsOneWidget);
    expect(find.text('noch 1 Std. 22 Min.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('Einstellungen ändern die Darstellung sofort', (tester) async {
    await open(tester, const Size(1440, 900));
    await tester.enterText(find.byType(TextField), 'richtig');
    await tester.tap(find.text('Los'));
    await settle(tester);
    await settle(tester);
    // Auf der Startseite stehen die Umschalter nicht mehr
    expect(find.text('OLED'), findsNothing);

    await tester.tap(find.byTooltip('Konto und Einstellungen'));
    await settle(tester);
    await tester.tap(find.text('Einstellungen'));
    await settle(tester);
    expect(find.text('Farbschema'), findsOneWidget);
    Color fill() =>
        Theme.of(tester.element(find.text('Farbschema'))).colorScheme.primary;
    expect(fill(), const Color(0xFFEE8A3C));

    await tester.tap(find.bySemanticsLabel('Akzentfarbe 2'));
    await settle(tester);
    expect(fill(), const Color(0xFF7EC8FF));

    // Hell: kräftigerer Ton, damit weiße Schrift auf Knöpfen lesbar bleibt
    await tester.tap(find.text('Hell'));
    await settle(tester);
    expect(fill(), const Color(0xFF2B7FBF));
    expect(
      Theme.of(tester.element(find.text('Farbschema'))).brightness,
      Brightness.light,
    );

    final prefs = await SharedPreferences.getInstance();
    expect(
      (prefs.getInt('accent'), prefs.getString('appearance')),
      (1, 'light'),
    );
    // „Farbe aus dem Titel“ ist an, bis man sie abschaltet
    expect(prefs.getBool('title_color'), isNull);
    await tester.tap(find.bySemanticsLabel('Farbe aus dem Titel').last);
    await settle(tester);
    expect(prefs.getBool('title_color'), false);
    // Was nur der Verwalter darf, sieht dieses Konto nicht
    expect(find.text('Sicherung'), findsNothing);
    expect(find.text('Metadaten-Quellen'), findsNothing);
    // Die eigenen Bereiche öffnen sich rechts
    await tester.tap(find.text('Wiedergabe'));
    await settle(tester);
    expect(find.text('Farbschema'), findsNothing);
    expect(find.text('Nächste Folge von selbst'), findsOneWidget);
  });

  appTest('Anderes Konto und zurück', (tester) async {
    await open(tester, const Size(1440, 900));
    await tester.enterText(find.byType(TextField), 'halb getippt');
    await tester.tap(find.text('Anderes Konto'));
    await settle(tester);
    expect(find.text('Benutzername'), findsOneWidget);
    expect(find.text('Wer schaut heute?'), findsNothing);
    // Das angefangene Passwort wandert nicht ins Formular
    expect(find.text('halb getippt'), findsNothing);

    await tester.tap(find.text('Zurück zu den Konten'));
    await settle(tester);
    expect(find.text('Wer schaut heute?'), findsOneWidget);
  });

  appTest('Ohne Konten vom Server: Formular mit Benutzername', (tester) async {
    // So antwortet der Server von außen oder mit ausgeschaltetem Schalter
    await open(tester, const Size(360, 640), accounts: []);
    expect(find.text('Wer schaut heute?'), findsNothing);
    expect(find.text('Benutzername'), findsOneWidget);
    expect(find.text('Zurück zu den Konten'), findsNothing);
  });

  appTest('Plakatwand hinter den Kacheln', (tester) async {
    await open(tester, const Size(360, 640), posters: [_pixel, _pixel]);
    expect(find.byType(Image), findsWidgets);
    expect(find.text('Wer schaut heute?'), findsOneWidget);
    // Ein Plakat, das nicht lädt, lässt die Seite stehen
    expect(tester.takeException(), isNull);
  });
}

/// Kleinstes gültiges Bild (PNG, ein Bildpunkt)
final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Wie `testWidgets`. Am Ende läuft die Testuhr weiter, bis die Verbindungen der App
/// ihre Wartezeit ohne Anfrage hinter sich haben (Bilder 15 Sekunden); sonst bliebe ein Timer offen.
void appTest(String name, Future<void> Function(WidgetTester) body) =>
    testWidgets(name, (tester) async {
      await body(tester);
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
