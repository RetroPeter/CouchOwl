import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';

/// Speichert [text] als Datei [name] und liefert ihren Pfad; `null` nach „Abbrechen“.
/// Am Rechner fragt das System nach dem Ort. Handy und Tablet haben dafür kein Fenster:
/// Dort landet die Datei im Download-Ordner der App, auf iOS in ihrem Ordner in „Dateien“.
Future<String?> saveText(String name, String text) async {
  final String path;
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    final where = await getSaveLocation(suggestedName: name);
    if (where == null) return null;
    path = where.path;
  } else {
    Directory? dir;
    try {
      dir = await getDownloadsDirectory();
    } on UnsupportedError {
      dir = null;
    }
    dir ??= await getApplicationDocumentsDirectory();
    await dir.create(recursive: true);
    path = '${dir.path}/$name';
  }
  await File(path).writeAsString(text);
  return path;
}
