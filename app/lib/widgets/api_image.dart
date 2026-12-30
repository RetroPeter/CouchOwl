import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart' show ResponseType;
import 'package:flutter/material.dart';

import '../core/api_exception.dart';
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
    this.fallback,
  });

  /// Pfad unter `/api/v1`, z. B. `/titles/3/poster`
  final String path;
  final BoxFit fit;

  /// Solange das Bild lädt oder wenn es fehlt
  final Widget? fallback;

  // shortcut: einfacher Zwischenspeicher im Arbeitsspeicher, älteste Einträge fallen heraus.
  // Reicht für Plakate; für große Bibliotheken später eine Ablage auf dem Gerät.
  static final _cache = <String, Future<Uint8List?>>{};
  static const _maxEntries = 300;

  /// Zählt hoch, wenn die gemerkten Bilder nicht mehr gelten
  static final _revision = ValueNotifier<int>(0);

  /// Vergisst alle Bilder: nach dem Abmelden und wenn ein Bild ersetzt wurde. Bilder, die
  /// gerade zu sehen sind, laden neu; ihre Adresse bleibt ja dieselbe.
  static void clear() {
    _cache.clear();
    _revision.value++;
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
    final bytes = cached ?? _fetch(key, path);
    // Wieder hinten anstellen: zuletzt benutzt bleibt am längsten
    ApiImage._cache[key] = bytes;
    if (ApiImage._cache.length > ApiImage._maxEntries) {
      ApiImage._cache.remove(ApiImage._cache.keys.first);
    }
    return bytes;
  }

  Future<Uint8List?> _fetch(String key, String path) async {
    final api = context.app.session.api;
    // Ein zweiter Versuch fängt kurze Aussetzer ab, wenn viele Bilder zugleich laden
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final data = await api.request<List<int>>(
          'GET',
          path,
          type: ResponseType.bytes,
        );
        return Uint8List.fromList(data);
      } on ApiException catch (e) {
        // Nur ohne Antwort oder bei Serverfehlern lohnt ein zweiter Versuch; ein fehlendes
        // Bild (404) bleibt fehlend
        final retry = e.status == null || e.status! >= 500;
        if (attempt > 0 || !retry || !mounted) break;
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted) break;
      } on Object {
        break;
      }
    }
    // Fehlendes Bild oder kein Netz: nicht merken, beim nächsten Mal neu versuchen
    ApiImage._cache.remove(key);
    return null;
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
          fit: widget.fit,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => fallback,
        ),
      },
    );
  }
}
