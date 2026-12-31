import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'image_store.dart';

const _cacheName = 'couchowl-images';

/// Der Zwischenspeicher des Browsers (Cache Storage); ohne ihn (z. B. ohne https) keine
/// Ablage
Future<ImageBackend?> createBackend() async {
  final cache = await web.window.caches.open(_cacheName).toDart;
  return _Browser(cache);
}

class _Browser implements ImageBackend {
  _Browser(this.cache);

  web.Cache cache;

  /// Eine erfundene, gleichbleibende Adresse je Bild; sie wird nie abgerufen
  String _url(String name) => '/couchowl-image-store/$name';

  @override
  Future<Uint8List?> read(String name) async {
    final found = await cache.match(_url(name).toJS).toDart;
    if (found == null) return null;
    final buffer = await found.arrayBuffer().toDart;
    return buffer.toDart.asUint8List();
  }

  @override
  Future<void> write(String name, Uint8List bytes) =>
      cache.put(_url(name).toJS, web.Response(bytes.toJS)).toDart;

  @override
  Future<void> delete(String name) async {
    await cache.delete(_url(name).toJS).toDart;
  }

  @override
  Future<void> clear() async {
    await web.window.caches.delete(_cacheName).toDart;
    cache = await web.window.caches.open(_cacheName).toDart;
  }
}
