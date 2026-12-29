import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:couchowl/core/api.dart';
import 'package:couchowl/core/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _Reply = (int status, ContentType type, String body);

_Reply _json(Object body, [int status = 200]) =>
    (status, ContentType.json, jsonEncode(body));

const _user = {
  'id': 1,
  'username': 'peter',
  'display_name': 'Peter',
  'is_admin': true,
  'can_change_password': true,
};

final _ours = _json({
  'name': Api.serverName,
  'id': 'S1',
  'version': '0.1.0',
  'setup_required': false,
});

/// Alles, was unter der Adresse antworten kann, aber nicht unser Server ist
final _foreign = <String, _Reply>{
  'fremder eigener Server': _json({
    'name': 'Cartarium Server',
    'version': '1.6.7',
    'setup_required': false,
  }),
  'ohne Kennung': _json({'version': '1.0.0', 'setup_required': false}),
  'JSON-Liste': _json([1, 2]),
  'HTML-Seite': (200, ContentType.html, '<html><body>Router</body></html>'),
  'HTML als JSON ausgegeben': (200, ContentType.json, '<html></html>'),
  'leere Antwort': (200, ContentType.text, ''),
  '404 als HTML': (404, ContentType.html, '<h1>404</h1>'),
  '404 als JSON': _json({'code': 'not_found'}, 404),
  'fremde Anmeldung': _json({'code': 'unauthorized'}, 401),
};

/// Echter kleiner Webserver, schreibt jede Anfrage samt Inhalt und Token mit
class _Server {
  _Server._(this._http);
  final HttpServer _http;

  _Reply system = _ours;
  String? redirect;
  final requests = <String>[];

  String get url => 'http://127.0.0.1:${_http.port}';
  int get port => _http.port;

  /// Alles außer den beiden Anfragen ohne Zugangsdaten: wer dort antwortet, und
  /// (erst danach) was die Anmeldeseite zeigen darf.
  Iterable<String> get withCredentials => requests.where(
    (r) =>
        r != 'GET /api/v1/system null ' &&
        r != 'GET /api/v1/system/login-page null ',
  );

  static Future<_Server> start() async {
    final s = _Server._(await HttpServer.bind('127.0.0.1', 0));
    s._http.listen(s._answer);
    return s;
  }

  Future<void> _answer(HttpRequest r) async {
    final body = await utf8.decodeStream(r);
    final auth = r.headers.value('authorization');
    requests.add('${r.method} ${r.uri.path} $auth $body');
    if (redirect case final to?) {
      r.response
        ..statusCode = 302
        ..headers.set('location', to);
      return r.response.close();
    }
    final (status, type, text) = switch (r.uri.path) {
      '/api/v1/system' => system,
      '/api/v1/auth/login' => _json({
        'access_token': 'a',
        'refresh_token': 'r',
      }),
      '/api/v1/me' when auth == 'Bearer a' => _json(_user),
      '/api/v1/auth/refresh' => _json({
        'access_token': 'a',
        'refresh_token': 'r2',
      }),
      _ => _json({'code': 'unauthorized'}, 401),
    };
    r.response
      ..statusCode = status
      ..headers.contentType = type
      ..write(text);
    await r.response.close();
  }

  Future<void> stop() => _http.close(force: true);
}

Matcher _fails(String code) =>
    throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

void main() {
  late _Server server;
  const secure = FlutterSecureStorage();

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Die Tests sprechen mit einem echten Webserver
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    server = await _Server.start();
  });
  tearDown(() => server.stop());

  /// Gespeicherte Anmeldung wie nach einem früheren Besuch
  void saved() {
    SharedPreferences.setMockInitialValues({'server_url': server.url});
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'a',
      'refresh_token': 'r',
    });
  }

  test('richtiger Server: verbinden, speichern, anmelden', () async {
    final s = await Session.load();
    await s.connect('127.0.0.1:${server.port}');
    expect(s.serverUrl, server.url);
    expect(server.withCredentials, isEmpty);
    await s.login('peter', 'geheim');
    expect(s.signedIn, isTrue);
    expect(s.user!.isAdmin, isTrue);

    // Beim nächsten Start geht es ohne Passwort weiter
    expect((await Session.load()).signedIn, isTrue);
  });

  test(
    'http zu einer öffentlichen Adresse und leere Eingabe: abgelehnt',
    () async {
      final s = await Session.load();
      for (final (input, code) in [
        ('http://example.org', 'http_not_local'),
        ('http://8.8.8.8:7070', 'http_not_local'),
        ('ftp://nas', 'http_not_local'),
        ('', 'invalid_server_url'),
      ]) {
        await expectLater(s.connect(input), _fails(code), reason: input);
      }
      expect(s.serverUrl, isNull);
    },
  );

  for (final MapEntry(key: name, value: reply) in _foreign.entries) {
    test('$name: abgelehnt, nichts gespeichert, nichts gesendet', () async {
      server.system = reply;
      final s = await Session.load();
      await expectLater(s.connect(server.url), _fails('wrong_server'));
      expect(s.serverUrl, isNull);
      expect(s.system, isNull);
      await expectLater(s.login('peter', 'geheim'), _fails('wrong_server'));
      expect(server.withCredentials, isEmpty);
    });
  }

  test('Weiterleitung zu einem echten Server zählt nicht', () async {
    final other = await _Server.start();
    addTearDown(other.stop);
    server.redirect = '${other.url}/api/v1/system';
    final s = await Session.load();
    await expectLater(s.connect(server.url), _fails('wrong_server'));
    expect(other.requests, isEmpty);
  });

  test('leerer Port: keine Verbindung', () async {
    final url = server.url;
    await server.stop();
    final s = await Session.load();
    await expectLater(s.connect(url), _fails('network'));
    expect(s.serverUrl, isNull);
  });

  test('Serverfehler und Heimnetz-Sperre behalten ihre Meldung', () async {
    final s = await Session.load();
    server.system = (502, ContentType.html, '<h1>Bad Gateway</h1>');
    await expectLater(s.connect(server.url), _fails('http_502'));
    server.system = _json({'code': 'network_not_allowed'}, 403);
    await expectLater(s.connect(server.url), _fails('network_not_allowed'));
    expect(s.serverUrl, isNull);
  });

  test('falsche gespeicherte Adresse: nichts gesendet, nichts verloren, '
      'danach geht es ohne Passwort weiter', () async {
    saved();
    server.system = _foreign['fremder eigener Server']!;
    final s = await Session.load();
    expect(s.signedIn, isFalse);
    expect(s.startError!.code, 'wrong_server');
    expect(server.withCredentials, isEmpty);
    expect(await secure.read(key: 'refresh_token'), 'r');
    expect(s.serverUrl, server.url);

    // Der richtige Server ist wieder da
    server.system = _ours;
    await s.connect(server.url);
    expect(s.signedIn, isTrue);
    expect(s.startError, isNull);
  });

  test('andere Adresse bekommt die gespeicherte Anmeldung nicht', () async {
    saved();
    server.system = _foreign['HTML-Seite']!;
    final s = await Session.load();
    final other = await _Server.start();
    addTearDown(other.stop);
    await s.connect(other.url);
    expect(s.signedIn, isFalse);
    expect(other.withCredentials, isEmpty);
    expect(await secure.read(key: 'refresh_token'), isNull);
  });

  test('abgelaufenes Zugriffstoken wird einmal erneuert', () async {
    SharedPreferences.setMockInitialValues({'server_url': server.url});
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'alt',
      'refresh_token': 'r',
    });
    final s = await Session.load();
    expect(s.signedIn, isTrue);
    expect(await secure.read(key: 'refresh_token'), 'r2');
    expect(
      server.requests.where((r) => r.startsWith('POST /api/v1/auth/refresh')),
      hasLength(1),
    );
  });

  test('neue Tokens sind gespeichert, bevor sie benutzt werden', () async {
    final order = <String>[];
    final api = Api(
      server.url,
      onTokens: (t) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        order.add('gespeichert, ${server.requests.last.split(' ')[1]}');
      },
    )..useTokens(const Tokens('alt', 'r'));
    await api.get<Object?>('/me');
    expect(order, ['gespeichert, /api/v1/auth/refresh']);
  });

  test('abmelden löscht die gespeicherte Anmeldung', () async {
    saved();
    final s = await Session.load();
    expect(s.signedIn, isTrue);
    await s.logout();
    expect(s.signedIn, isFalse);
    expect(await secure.read(key: 'refresh_token'), isNull);
    expect((await Session.load()).signedIn, isFalse);
  });
}
