import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'image_store_backend.dart'
    if (dart.library.io) 'image_store_io.dart'
    if (dart.library.js_interop) 'image_store_web.dart';

/// Ablage, in der die Bilder liegen: Dateien im Cache-Ordner der App, im Browser dessen
/// Zwischenspeicher. Jede Art kann fehlen (Tests, gesperrter Speicher).
abstract class ImageBackend {
  Future<Uint8List?> read(String name);
  Future<void> write(String name, Uint8List bytes);
  Future<void> delete(String name);
  Future<void> clear();
}

/// Ein gemerktes Bild mit dem, woran der Server erkennt, ob es noch gilt
class StoredImage {
  const StoredImage(this.bytes, this.etag, this.modified);

  final Uint8List bytes;
  final String? etag;
  final String? modified;
}

class _Entry {
  _Entry(this.size, this.used, this.etag, this.modified);

  factory _Entry.fromJson(List<dynamic> j) =>
      _Entry(j[0] as int, j[1] as int, j[2] as String?, j[3] as String?);

  final int size;
  int used;
  final String? etag;
  final String? modified;

  List<Object?> toJson() => [size, used, etag, modified];
}

/// Bilder auf dem Gerät, damit sie nach dem Neustart sofort da sind. Wird es zu viel,
/// fallen die am längsten nicht gebrauchten heraus.
class ImageStore {
  ImageStore._(this._backend, this._index);

  static const _indexName = 'index.json';

  /// Größen zur Auswahl in MB; 0 = aus
  static const sizes = [0, 256, 512, 1024, 2048];
  static const defaultMb = 512;

  /// Grenze in MB; die App setzt sie aus den Einstellungen
  static int limitMb = defaultMb;

  static Future<ImageStore?>? _open;

  /// Die Ablage, sobald sie bereit ist; `null`, wenn es keine gibt
  static Future<ImageStore?> open() => _open ??= _load();

  static Future<ImageStore?> _load() async {
    try {
      final backend = await createBackend();
      if (backend == null) return null;
      final raw = await backend.read(_indexName);
      final index = <String, _Entry>{};
      if (raw != null) {
        final json = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
        for (final e in json.entries) {
          index[e.key] = _Entry.fromJson(e.value as List<dynamic>);
        }
      }
      return ImageStore._(backend, index);
    } on Object {
      return null;
    }
  }

  final ImageBackend _backend;
  final Map<String, _Entry> _index;
  Timer? _save;

  int get usedBytes => _index.values.fold(0, (sum, e) => sum + e.size);

  /// Dateiname aus der Adresse: zweimal FNV-1a mit 32 Bit, als Hex. Kein Zeichen der
  /// Adresse landet im Pfad. 32 Bit, weil Zahlen im Browser nur 53 Bit genau sind.
  static String nameOf(String key) {
    final bytes = utf8.encode(key);
    String fnv(int hash) {
      for (final b in bytes) {
        hash = (hash ^ b) & 0xFFFFFFFF;
        // · 16777619 als Summe von Verschiebungen: bleibt in jedem Zahlenbereich genau
        hash = ((hash << 24) + (hash << 8) + hash * 0x93) & 0xFFFFFFFF;
      }
      return hash.toRadixString(16).padLeft(8, '0');
    }

    return '${fnv(0x811c9dc5)}${fnv(0x050c5d1f)}.img';
  }

  Future<StoredImage?> read(String key) async {
    if (limitMb == 0) return null;
    final name = nameOf(key);
    final entry = _index[name];
    if (entry == null) return null;
    final bytes = await _backend.read(name);
    if (bytes == null) {
      _index.remove(name);
      _later();
      return null;
    }
    entry.used = DateTime.now().millisecondsSinceEpoch;
    _later();
    return StoredImage(bytes, entry.etag, entry.modified);
  }

  Future<void> write(
    String key,
    Uint8List bytes, {
    String? etag,
    String? modified,
  }) async {
    if (limitMb == 0) return;
    final name = nameOf(key);
    await _backend.write(name, bytes);
    _index[name] = _Entry(
      bytes.length,
      DateTime.now().millisecondsSinceEpoch,
      etag,
      modified,
    );
    await _trim();
    _later();
  }

  Future<void> remove(String key) async {
    final name = nameOf(key);
    if (_index.remove(name) == null) return;
    await _backend.delete(name);
    _later();
  }

  /// Hält die Grenze ein; nach dem Verkleinern in den Einstellungen gleich aufrufen
  Future<void> trim() async {
    if (limitMb == 0) return clear();
    await _trim();
    _later();
  }

  Future<void> _trim() async {
    final limit = limitMb * 1024 * 1024;
    var total = usedBytes;
    if (total <= limit) return;
    final oldest = _index.entries.toList()
      ..sort((a, b) => a.value.used.compareTo(b.value.used));
    for (final e in oldest) {
      if (total <= limit) break;
      total -= e.value.size;
      _index.remove(e.key);
      await _backend.delete(e.key);
    }
  }

  Future<void> clear() async {
    _index.clear();
    _save?.cancel();
    await _backend.clear();
  }

  /// Das Verzeichnis gesammelt schreiben statt bei jedem Bild
  void _later() {
    _save?.cancel();
    _save = Timer(const Duration(seconds: 5), () {
      final json = {for (final e in _index.entries) e.key: e.value.toJson()};
      unawaited(
        _backend
            .write(_indexName, utf8.encode(jsonEncode(json)))
            .catchError((_) {}),
      );
    });
  }
}
