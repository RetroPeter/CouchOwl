import 'dart:typed_data';

import 'package:dio/dio.dart' show ResponseType;
import 'package:flutter/material.dart';

import '../core/scope.dart';
import '../theme/skin.dart';

/// Bild vom Server, das eine Anmeldung braucht. Lädt über die [Api], damit ein abgelaufenes
/// Zugriffstoken unterwegs erneuert wird; das kann `Image.network` nicht.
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

class _ApiImageState extends State<ApiImage> {
  late Future<Uint8List?> _bytes = _load();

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

  Future<Uint8List?> _load() {
    final api = context.app.session.api;
    final key = '${api.baseUrl}${widget.path}';
    final cached = ApiImage._cache.remove(key);
    final bytes = cached ?? _fetch(key);
    // Wieder hinten anstellen: zuletzt benutzt bleibt am längsten
    ApiImage._cache[key] = bytes;
    if (ApiImage._cache.length > ApiImage._maxEntries) {
      ApiImage._cache.remove(ApiImage._cache.keys.first);
    }
    return bytes;
  }

  Future<Uint8List?> _fetch(String key) async {
    try {
      final data = await context.app.session.api.request<List<int>>(
        'GET',
        widget.path,
        type: ResponseType.bytes,
      );
      return Uint8List.fromList(data);
    } catch (_) {
      // Fehlendes Bild oder kein Netz: nicht merken, beim nächsten Mal neu versuchen
      ApiImage._cache.remove(key);
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fallback = widget.fallback ?? ColoredBox(color: context.skin.panel);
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
