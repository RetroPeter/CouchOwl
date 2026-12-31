import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

const _host = 'https://www.youtube-nocookie.com';

/// Der eingebettete Player von YouTube (youtube-nocookie.com) als iframe.
/// [onError] bekommt den Fehlercode der IFrame-API, z. B. 150 für gesperrtes Einbetten.
class YoutubeFrame extends StatefulWidget {
  const YoutubeFrame(this.id, {super.key, required this.onError});

  final String id;
  final ValueChanged<int> onError;

  @override
  State<YoutubeFrame> createState() => _YoutubeFrameState();
}

class _YoutubeFrameState extends State<YoutubeFrame> {
  web.HTMLIFrameElement? _frame;
  late final JSFunction _listener = _onMessage.toJS;

  @override
  void initState() {
    super.initState();
    web.window.addEventListener('message', _listener);
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', _listener);
    super.dispose();
  }

  /// Der Player meldet sich per postMessage, sobald er weiß, dass jemand zuhört
  void _onMessage(web.MessageEvent event) {
    if (event.origin != _host || event.source != _frame?.contentWindow) return;
    final data = event.data;
    if (!data.isA<JSString>()) return;
    try {
      final message = jsonDecode((data as JSString).toDart);
      if (message case {'event': 'onError', 'info': final num code}) {
        widget.onError(code.toInt());
      }
    } on FormatException {
      // Fremde Nachrichten im selben Fenster
    }
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      final frame = element as web.HTMLIFrameElement;
      _frame = frame;
      final origin = Uri.encodeComponent(web.window.location.origin);
      frame
        ..src =
            '$_host/embed/${widget.id}?autoplay=1&playsinline=1&rel=0'
            '&enablejsapi=1&origin=$origin'
        ..allow = 'autoplay; encrypted-media; fullscreen; picture-in-picture'
        ..allowFullscreen = true
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%';
      frame.onLoad.listen((_) {
        frame.contentWindow?.postMessage(
          jsonEncode({'event': 'listening', 'id': 1}).toJS,
          _host.toJS,
        );
      });
    },
  );
}
