import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import 'api.dart';
import 'scope.dart';

extension Texts on BuildContext {
  L get l => L.of(this);
}

/// Spricht die App deutsch? Dann stehen Daten als TT.MM.JJJJ.
bool germanApp(BuildContext context) =>
    (context.app.settings.locale?.languageCode ??
        PlatformDispatcher.instance.locale.languageCode) ==
    'de';

final _iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
final _german = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$');

/// Ein Datum des Servers (JJJJ-MM-TT) für die Anzeige; alles andere bleibt, wie es ist.
String shownDate(String? date, {required bool german}) {
  final m = german ? _iso.firstMatch(date ?? '') : null;
  return m == null ? date ?? '' : '${m[3]}.${m[2]}.${m[1]}';
}

/// Eine Eingabe zurück in die Schreibweise des Servers; „6.8.2026“ wird „2026-08-06“.
String serverDate(String text) {
  final m = _german.firstMatch(text.trim());
  return m == null
      ? text.trim()
      : '${m[3]}-${m[2]!.padLeft(2, '0')}-${m[1]!.padLeft(2, '0')}';
}

/// Anzeigename einer Metadaten-Quelle oder Bewertung
String sourceName(String source) => switch (source) {
  'tmdb' => 'TMDB',
  'tvdb' => 'TheTVDB',
  'omdb' => 'OMDb',
  'imdb' => 'IMDb',
  'rt' => 'Rotten Tomatoes',
  'metacritic' => 'Metacritic',
  'fanart' => 'fanart.tv',
  'musicbrainz' => 'MusicBrainz',
  'audiodb' => 'TheAudioDB',
  'lrclib' => 'LRCLIB',
  final other => other,
};

/// Übersetzt einen Fehler des Servers in einen Satz für die Oberfläche.
String errorText(BuildContext context, Object error) {
  final l = context.l;
  if (error is! ApiException) {
    // Kein Fehler des Servers, sondern einer in der App: Einzelheiten für die Suche
    debugPrint('App: $error');
    return kIsWeb ? l.errorAppWeb : l.errorApp;
  }
  // Eine Aufgabe, die am Limit abbrach, nennt die Quelle: „rate_limited:musicbrainz“
  if (error.code.split(':') case ['rate_limited', final source]) {
    return l.err_rate_limited_at(sourceName(source));
  }
  return switch (error.code) {
    'image_not_loaded' => l.err_image_not_loaded,
    'not_an_image' => l.err_not_an_image,
    'network' => l.errorNetwork,
    'wrong_server' => l.err_wrong_server(Api.serverName),
    'invalid_credentials' => l.err_invalid_credentials,
    'too_many_attempts' => l.err_too_many_attempts,
    'unauthorized' => l.err_unauthorized,
    'forbidden' => l.err_forbidden,
    'already_exists' => l.err_already_exists,
    'already_set_up' => l.err_already_set_up,
    'password_too_short' => l.err_password_too_short,
    'password_too_long' => l.err_password_too_long,
    'invalid_username' => l.err_invalid_username,
    'network_not_allowed' => l.err_network_not_allowed,
    'http_not_local' => l.err_http_not_local,
    'invalid_server_url' => l.err_invalid_server_url,
    'certificate' => l.err_certificate,
    'invalid_setting' => l.err_invalid_setting,
    'invalid_path' => l.err_invalid_path,
    'invalid_name' => l.err_invalid_name,
    'scan_running' => l.err_scan_running,
    'not_found' => l.err_not_found,
    'invalid_position' => l.err_invalid_position,
    'no_key' => l.err_no_key,
    'invalid_key' => l.err_invalid_key,
    'rate_limited' => l.err_rate_limited,
    'source_unreachable' => l.err_source_unreachable,
    'invalid_value' => l.err_invalid_value,
    'invalid_field' => l.err_invalid_field,
    'invalid_query' => l.err_invalid_query,
    'task_running' => l.err_task_running,
    'cancelled' => l.err_cancelled,
    'not_running' => l.err_not_running,
    'not_cancellable' => l.err_not_cancellable,
    'plan_outdated' => l.err_plan_outdated,
    'wrong_password' => l.err_wrong_password,
    'password_change_disabled' => l.err_password_change_disabled,
    'cannot_demote_self' => l.err_cannot_demote_self,
    'cannot_delete_self' => l.err_cannot_delete_self,
    'user_not_found' => l.err_user_not_found,
    final code => l.errorGeneric(code),
  };
}
