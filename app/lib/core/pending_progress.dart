import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// Stand von heruntergeladenen Titeln, die ohne Server geschaut wurden. Er wird
/// nachgetragen, sobald der Server wieder erreichbar ist.
abstract final class PendingProgress {
  static const _key = 'pending_progress';

  /// Merkt den letzten Stand einer Datei; ein späterer ersetzt den früheren.
  static Future<void> remember(int fileId, Map<String, Object?> body) async {
    final prefs = await SharedPreferences.getInstance();
    final all = _read(prefs)..['$fileId'] = body;
    await prefs.setString(_key, jsonEncode(all));
  }

  /// Schickt alles Gemerkte; was nicht ankommt, bleibt für den nächsten Versuch.
  static Future<void> flush(Api api) async {
    final prefs = await SharedPreferences.getInstance();
    final all = _read(prefs);
    if (all.isEmpty) return;
    for (final entry in [...all.entries]) {
      try {
        await api.put<void>('/files/${entry.key}/progress', entry.value);
        all.remove(entry.key);
      } on ApiException catch (e) {
        // Die Datei gibt es nicht mehr oder sie ist gesperrt: nicht weiter versuchen
        if (e.status == 404) all.remove(entry.key);
        if (e.status == null) break;
      }
    }
    await prefs.setString(_key, jsonEncode(all));
  }

  static Map<String, dynamic> _read(SharedPreferences prefs) {
    try {
      return jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
    } on Object {
      return {};
    }
  }
}
