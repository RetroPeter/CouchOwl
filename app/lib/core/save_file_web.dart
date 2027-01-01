import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

/// Im Browser lädt die Datei herunter; einen Pfad gibt es dort nicht.
Future<String?> saveText(String name, String text) async {
  await XFile.fromData(
    Uint8List.fromList(utf8.encode(text)),
    name: name,
    mimeType: 'text/plain',
  ).saveTo(name);
  return null;
}
