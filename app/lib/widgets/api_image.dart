import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/image_store.dart';
import '../core/scope.dart';
import '../theme/skin.dart';

/// Bild vom Server, das eine Anmeldung braucht. Lädt über die [Api], damit ein abgelaufenes
/// Zugriffstoken unterwegs erneuert wird; das kann `Image.network` nicht.
///
/// Fragt die Größenstufe an, die zur Fläche passt (`?w=…`): Plakate, Hintergrundbilder,
/// Folgenbilder und Staffel-Cover kommen dann verkleinert vom Server, andere Bilder
/// unverändert.
class ApiImage extends StatefulWidget {
  const ApiImage(
    this.path, {
    super.key,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.imageHeight,
    this.fallback,
  });

  /// Pfad unter `/api/v1`, z. B. `/titles/3/poster`
  final String path;
  final BoxFit fit;
  final AlignmentGeometry alignment;

  /// Feste Höhe des Bilds (die Breite folgt dem Seitenverhältnis); gilt nicht für [fallback]
  final double? imageHeight;

  /// Solange das Bild lädt oder wenn es fehlt
  final Widget? fallback;

  /// Zwischenspeicher im Arbeitsspeicher; die am längsten nicht gebrauchten fallen heraus.
  /// Dahinter liegt die Ablage auf dem Gerät ([ImageStore]).
  static final _cache = <String, Future<Uint8List?>>{};
  static final _sizes = <String, int>{};
  static const _maxEntries = 2000;
  static const _maxBytes = 200 * 1024 * 1024;

  /// Nach einer Änderung an Bildern erst beim Server nachfragen, dann die Ablage zeigen
  static bool _verifyFirst = false;

  /// Zählt hoch, wenn die gemerkten Bilder nicht mehr gelten
  static final _revision = ValueNotifier<int>(0);

  /// Vergisst alle Bilder: nach dem Abmelden und wenn ein Bild ersetzt wurde. Bilder, die
  /// gerade zu sehen sind, laden neu; ihre Adresse bleibt ja dieselbe.
  static void clear() {
    _cache.clear();
    _sizes.clear();
    _verifyFirst = true;
    _revision.value++;
  }

  static void _remember(String key, Future<Uint8List?> bytes) {
    _cache[key] = bytes;
    unawaited(
      bytes.then((b) {
        if (b != null && identical(_cache[key], bytes)) _sizes[key] = b.length;
        var total = _sizes.values.fold(0, (sum, n) => sum + n);
        while (_cache.length > _maxEntries || total > _maxBytes) {
          final oldest = _cache.keys.first;
          _cache.remove(oldest);
          total -= _sizes.remove(oldest) ?? 0;
        }
      }),
    );
  }

  @override
  State<ApiImage> createState() => _ApiImageState();
}

/// Breiten, die der Server verkleinert (`thumbs.rs`); darüber kommt das Original
const _widths = [300, 500, 800, 1280, 1920];

class _ApiImageState extends State<ApiImage> {
  Future<Uint8List?>? _bytes;

  /// Angefragte Breite; `null` = Original
  int? _width;

  @override
  void initState() {
    super.initState();
    ApiImage._revision.addListener(_reload);
  }

  @override
  void dispose() {
    ApiImage._revision.removeListener(_reload);
    super.dispose();
  }

  // Bis das neue Bild da ist, bleibt das bisherige stehen
  void _reload() => setState(() {
    _bytes = _load();
  });

  @override
  void didUpdateWidget(ApiImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _bytes = _load();
  }

  /// Kleinste Stufe, die die Fläche in Bildpunkten des Geräts füllt. Die längere Seite
  /// zählt, damit auch ein zugeschnittenes Bild (`BoxFit.cover`) scharf bleibt.
  int? _widthFor(BoxConstraints c) {
    final side = [
      c.maxWidth,
      c.maxHeight,
    ].where((v) => v.isFinite).fold(0.0, math.max);
    if (side == 0) return null;
    final px = side * MediaQuery.devicePixelRatioOf(context);
    for (final w in _widths) {
      if (w >= px) return w;
    }
    return null;
  }

  String get _path => switch (_width) {
    null => widget.path,
    final w => '${widget.path}${widget.path.contains('?') ? '&' : '?'}w=$w',
  };

  Future<Uint8List?> _load() {
    final api = context.app.session.api;
    final path = _path;
    final key = '${api.baseUrl}$path';
    final cached = ApiImage._cache.remove(key);
    final bytes = cached ?? _fetch(api, key, path);
    // Wieder hinten anstellen: zuletzt benutzt bleibt am längsten
    ApiImage._remember(key, bytes);
    return bytes;
  }

  /// Aus der Ablage, wenn da, und im Hintergrund beim Server nachfragen; sonst vom Server
  /// und in die Ablage.
  Future<Uint8List?> _fetch(Api api, String key, String path) async {
    final store = await ImageStore.open();
    final stored = await store?.read(key);
    if (stored != null && !ApiImage._verifyFirst) {
      unawaited(_refresh(api, store!, key, path, stored));
      return stored.bytes;
    }
    // Ein zweiter Versuch fängt kurze Aussetzer ab, wenn viele Bilder zugleich laden
    var gone = false;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final got = await api.image(
          path,
          etag: stored?.etag,
          modified: stored?.modified,
        );
        if (got.unchanged && stored != null) return stored.bytes;
        final bytes = got.bytes!;
        await store?.write(key, bytes, etag: got.etag, modified: got.modified);
        return bytes;
      } on ApiException catch (e) {
        // Nur ohne Antwort oder bei Serverfehlern lohnt ein zweiter Versuch; ein fehlendes
        // Bild (404) bleibt fehlend
        final retry = e.status == null || e.status! >= 500;
        gone = e.status == 404;
        if (attempt > 0 || !retry || !mounted) break;
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted) break;
      } on Object {
        break;
      }
    }
    // Ohne Netz gilt, was auf dem Gerät liegt; ein entferntes Bild geht auch dort
    if (stored != null && !gone) return stored.bytes;
    if (gone) await store?.remove(key);
    // Fehlendes Bild oder kein Netz: nicht merken, beim nächsten Mal neu versuchen
    ApiImage._cache.remove(key);
    return null;
  }

  /// Fragt nach, ob das gemerkte Bild noch gilt. Hat es sich geändert, kommt das neue in
  /// Ablage und Arbeitsspeicher und erscheint beim nächsten Aufbau.
  static Future<void> _refresh(
    Api api,
    ImageStore store,
    String key,
    String path,
    StoredImage stored,
  ) async {
    try {
      final got = await api.image(
        path,
        etag: stored.etag,
        modified: stored.modified,
      );
      if (got.unchanged) return;
      final bytes = got.bytes!;
      await store.write(key, bytes, etag: got.etag, modified: got.modified);
      ApiImage._remember(key, Future.value(bytes));
    } on ApiException catch (e) {
      // Kein Netz: Das gemerkte Bild bleibt; ein entferntes verschwindet beim nächsten Mal
      if (e.status == 404) {
        ApiImage._cache.remove(key);
        await store.remove(key);
      }
    } on Object {
      // Kein Netz: Das gemerkte Bild bleibt
    }
  }

  @override
  Widget build(BuildContext context) {
    final fallback = widget.fallback ?? ColoredBox(color: context.skin.panel);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = _widthFor(constraints);
        if (_bytes == null || width != _width) {
          _width = width;
          _bytes = _load();
        }
        return _image(fallback);
      },
    );
  }

  Widget _image(Widget fallback) {
    return FutureBuilder(
      future: _bytes,
      builder: (context, snapshot) => switch (snapshot.data) {
        null => fallback,
        final bytes => Image.memory(
          bytes,
          // Nur so groß entpacken, wie die Fläche braucht (nie größer als das Bild). Schickt
          // eine Route das Original, hielte sonst jedes Bild viele MB im Speicher; hunderte
          // Album-Cover ließen die App auf dem iPad abstürzen.
          cacheWidth: _width,
          fit: widget.fit,
          alignment: widget.alignment,
          height: widget.imageHeight,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => fallback,
        ),
      },
    );
  }
}
