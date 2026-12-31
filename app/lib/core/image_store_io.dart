import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'image_store.dart';

/// Dateien im Cache-Ordner der App; das System darf ihn bei Platzmangel leeren
Future<ImageBackend?> createBackend() async {
  final base = await getApplicationCacheDirectory();
  final dir = Directory('${base.path}/images');
  await dir.create(recursive: true);
  return _Files(dir);
}

class _Files implements ImageBackend {
  _Files(this.dir);

  final Directory dir;

  File _file(String name) => File('${dir.path}/$name');

  @override
  Future<Uint8List?> read(String name) async {
    try {
      return await _file(name).readAsBytes();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    // Erst daneben, dann umbenennen: nie ein halbes Bild
    final temp = _file('$name.part');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(_file(name).path);
  }

  @override
  Future<void> delete(String name) async {
    try {
      await _file(name).delete();
    } on FileSystemException {
      // Schon weg
    }
  }

  @override
  Future<void> clear() async {
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
  }
}
