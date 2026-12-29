import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import 'api.dart';

extension Texts on BuildContext {
  L get l => L.of(this);
}

/// Übersetzt einen Fehler des Servers in einen Satz für die Oberfläche.
String errorText(BuildContext context, Object error) {
  final l = context.l;
  if (error is! ApiException) {
    // Kein Fehler des Servers, sondern einer in der App: Einzelheiten für die Suche
    debugPrint('App: $error');
    return kIsWeb ? l.errorAppWeb : l.errorApp;
  }
  return switch (error.code) {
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
    'wrong_password' => l.err_wrong_password,
    'password_change_disabled' => l.err_password_change_disabled,
    'cannot_demote_self' => l.err_cannot_demote_self,
    'cannot_delete_self' => l.err_cannot_delete_self,
    'user_not_found' => l.err_user_not_found,
    final code => l.errorGeneric(code),
  };
}
