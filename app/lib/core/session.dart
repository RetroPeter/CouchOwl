import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';
import 'pending_progress.dart';
import 'server_url.dart';
import 'web_url.dart' show secureContext;

/// Verbindung zum Server und angemeldeter Benutzer. Die Oberfläche hört auf Änderungen.
class Session extends ChangeNotifier {
  Session._(this._prefs, this._secure);

  static const _serverKey = 'server_url';
  static const _refreshKey = 'refresh_token';
  static const _accessKey = 'access_token';
  static const _lastUserKey = 'last_username';

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  Api? _api;
  SystemInfo? _system;
  User? _user;
  LoginPageInfo _loginPage = const LoginPageInfo.empty();

  Api get api => _api!;
  SystemInfo? get system => _system;
  User? get user => _user;
  String? get serverUrl => _prefs.getString(_serverKey);
  bool get hasServer => _api != null;
  bool get signedIn => _user != null;

  /// Kontokacheln und Plakatwand der Anmeldeseite; leer außerhalb des Heimnetzes.
  LoginPageInfo get loginPage => _loginPage;

  /// Wer sich auf diesem Gerät zuletzt angemeldet hat: Diese Kachel ist vorgewählt.
  String? get lastUsername => _prefs.getString(_lastUserKey);

  /// Adresse des Servers ohne Pfad, für Bilder
  String get origin => fixedServer ? Uri.base.origin : serverUrl!;

  /// Warum die App beim Start nicht verbinden konnte
  ApiException? get startError => _startError;
  ApiException? _startError;

  /// So lange wartet die App auf https, wenn danach noch http möglich ist.
  static const httpsWait = Duration(seconds: 4);

  /// Im Browser kommt die App vom Server selbst, die Adresse steht also fest.
  static bool get fixedServer => kIsWeb;

  static Future<Session> load() async {
    final s = Session._(
      await SharedPreferences.getInstance(),
      const FlutterSecureStorage(),
    );
    await s._restore();
    return s;
  }

  Future<void> _restore() async {
    final url = fixedServer ? Uri.base.origin : serverUrl;
    // Eine früher gemerkte http-Adresse im Internet verbindet nicht mehr;
    // die Anmeldeseite zeigt dann den Grund.
    if (url == null || !fixedServer && !serverAllowed(url)) return;
    _connectTo(url);
    // Ein Fehler beim Start darf die App nicht aufhalten: Sie beginnt auf der
    // Anmeldeseite, und gelöscht wird nichts.
    try {
      await _resume();
    } on ApiException catch (e) {
      _startError = e;
    } catch (e) {
      debugPrint('Start: $e');
    }
  }

  /// Mit der gespeicherten Anmeldung weitermachen, sofern es eine gibt. Nur wenn der
  /// Server sie ablehnt, ist sie weg; bei jedem anderen Fehler bleibt sie gespeichert.
  Future<void> _resume() async {
    final tokens = await _readTokens();
    if (tokens == null) return;
    api.useTokens(tokens);
    try {
      await refreshAccount();
    } on ApiException {
      if (api.signedIn) rethrow;
      await _forget();
    }
  }

  void _connectTo(String url) {
    _api = Api(
      url,
      onTokens: _storeTokens,
      onSignedOut: () {
        unawaited(_forget().whenComplete(notifyListeners));
      },
    );
  }

  // Die Anmeldung liegt im Schlüsselspeicher des Systems. Im Browser auf einer
  // http-Seite im eigenen Netz kann er nicht verschlüsseln; dort liegt sie
  // unverschlüsselt im Speicher des Browsers wie die übrigen Einstellungen.
  Future<void> _storeTokens(Tokens? t) async {
    if (t == null) return _forget();
    if (!secureContext) {
      await _prefs.setString(_refreshKey, t.refresh);
      await _prefs.setString(_accessKey, t.access);
      return;
    }
    await _secure.write(key: _refreshKey, value: t.refresh);
    await _secure.write(key: _accessKey, value: t.access);
  }

  Future<Tokens?> _readTokens() async {
    final (refresh, access) = secureContext
        ? (
            await _secure.read(key: _refreshKey),
            await _secure.read(key: _accessKey),
          )
        : (_prefs.getString(_refreshKey), _prefs.getString(_accessKey));
    return refresh == null ? null : Tokens(access ?? '', refresh);
  }

  /// Abgemeldet oder Anmeldung abgelehnt (Konto gelöscht, Passwort geändert)
  Future<void> _forget() async {
    _user = null;
    if (!secureContext) {
      await _prefs.remove(_refreshKey);
      await _prefs.remove(_accessKey);
      return;
    }
    await _secure.delete(key: _refreshKey);
    await _secure.delete(key: _accessKey);
  }

  /// Prüft eine Server-Adresse und merkt sie sich, wenn dort unser Server läuft;
  /// eine gespeicherte Anmeldung gilt nur für dieselbe Adresse. Antwortet unter `https://`
  /// niemand, folgt im eigenen Netz `http://`; ein Zertifikatsfehler bricht sofort ab.
  Future<SystemInfo> connect(String url) async {
    final candidates = fixedServer ? [url] : serverCandidates(url);
    if (candidates.isEmpty) {
      throw ApiException(
        url.contains('://') ? 'http_not_local' : 'invalid_server_url',
      );
    }
    _system = null;
    for (final candidate in candidates) {
      _connectTo(candidate);
      try {
        final check = api.identify();
        _system = SystemInfo.fromJson(
          // Schweigt https, soll http im eigenen Netz bald drankommen
          await (candidate == candidates.last
              ? check
              : check.timeout(
                  httpsWait,
                  onTimeout: () => throw ApiException('network'),
                )),
        );
      } on ApiException catch (e) {
        if (e.code == 'network' && candidate != candidates.last) continue;
        rethrow;
      }
      if (!fixedServer && candidate != serverUrl) {
        await _forget();
        await _prefs.setString(_serverKey, candidate);
      }
      break;
    }
    _startError = null;
    await _resume();
    await _loadLoginPage();
    notifyListeners();
    return _system!;
  }

  /// Fehlt die Antwort (älterer Server, Netz weg), fragt die Seite nach dem Benutzernamen.
  Future<void> _loadLoginPage() async {
    _loginPage = const LoginPageInfo.empty();
    if (signedIn || (_system?.setupRequired ?? true)) return;
    try {
      _loginPage = LoginPageInfo.fromJson(
        await api.request<Json>('GET', '/system/login-page', auth: false),
      );
    } on ApiException {
      // bleibt leer
    }
  }

  /// Meldet an. Läuft unter der Adresse inzwischen etwas anderes, geht es
  /// zurück zur Eingabe der Adresse.
  Future<void> _signIn(String path, Json body) async {
    try {
      await api.signIn(path, body);
    } on ApiException catch (e) {
      if (e.code == 'wrong_server') _system = null;
      rethrow;
    }
    await refreshAccount();
  }

  Future<void> login(String username, String password) async {
    await _signIn('/auth/login', {
      'username': username,
      'password': password,
      'device': _device,
    });
    await _prefs.setString(_lastUserKey, username);
  }

  Future<void> setup(String username, String password, String displayName) =>
      _signIn('/system/setup', {
        'username': username,
        'password': password,
        'display_name': displayName,
        'device': _device,
      });

  Future<void> refreshAccount() async {
    _system = SystemInfo.fromJson(await api.identify());
    _user = User.fromJson(await api.get<Json>('/me'));
    notifyListeners();
    // Ohne Server Geschautes nachtragen
    unawaited(PendingProgress.flush(api));
  }

  Future<void> logout() async {
    await api.signOut();
    await _forget();
    notifyListeners();
  }

  /// Nur in der App: zurück zur Eingabe der Server-Adresse.
  Future<void> changeServer() async {
    if (signedIn) await logout();
    await _prefs.remove(_serverKey);
    _api = null;
    _system = null;
    notifyListeners();
  }

  static String get _device => kIsWeb ? 'Browser' : defaultTargetPlatform.name;
}
