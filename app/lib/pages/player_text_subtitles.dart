import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../core/api.dart';

/// Ein Untertitel: von wann bis wann welcher Text.
typedef Cue = ({Duration start, Duration end, String text});

final _time = RegExp(
  r'(?:(\d+):)?(\d{2}):(\d{2})[.,](\d{3})\s*-->\s*(?:(\d+):)?(\d{2}):(\d{2})[.,](\d{3})',
);

Duration _at(String? h, String m, String s, String ms) => Duration(
  hours: int.parse(h ?? '0'),
  minutes: int.parse(m),
  seconds: int.parse(s),
  milliseconds: int.parse(ms),
);

/// Liest WebVTT, wie `ffmpeg` es schreibt. Formatierung (`<i>` …) fällt weg.
List<Cue> parseWebVtt(String text) {
  final cues = <Cue>[];
  for (final block in text.split(RegExp(r'\r?\n\s*\r?\n'))) {
    final lines = block.trim().split(RegExp(r'\r?\n'));
    final i = lines.indexWhere(_time.hasMatch);
    if (i < 0) continue;
    final m = _time.firstMatch(lines[i])!;
    final body = lines
        .skip(i + 1)
        .map((l) => l.replaceAll(RegExp('<[^>]*>'), '').trim())
        .where((l) => l.isNotEmpty)
        .join('\n');
    if (body.isEmpty) continue;
    cues.add((
      start: _at(m[1], m[2]!, m[3]!, m[4]!),
      end: _at(m[5], m[6]!, m[7]!, m[8]!),
      text: body,
    ));
  }
  return cues;
}

/// Text, der an dieser Stelle zu sehen ist; überlappende Untertitel stehen untereinander.
String cueText(List<Cue> cues, Duration at) => cues
    .where((c) => c.start <= at && at < c.end)
    .map((c) => c.text)
    .join('\n');

/// Textuntertitel im Browser: Er kann sie nicht selbst aus der Datei lesen. Der Server
/// liefert sie als WebVTT, die App zeigt sie passend zur Stelle im Film. Je Datei und Spur
/// lädt sie nur einmal; ein Sprung in einem umgewandelten Strom lädt nichts neu.
class TextSubtitles extends ChangeNotifier {
  TextSubtitles(this._api);

  final Api _api;
  final _loaded = <String, List<Cue>>{};

  /// Gewählte Spur (in der Zählung der Datei) oder `null`
  int? index;
  bool loading = false;
  String? _path;

  List<Cue> get cues => _loaded[_path] ?? const [];

  /// Wählt Spur [n] der Datei unter [filePath]; `null` schaltet ab.
  Future<void> choose(String filePath, int? n) async {
    index = n;
    _path = n == null ? null : '$filePath/subtitles/$n';
    final path = _path;
    if (path == null || _loaded.containsKey(path)) {
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    try {
      final text = await _api.request<String>(
        'GET',
        path,
        type: ResponseType.plain,
      );
      _loaded[path] = parseWebVtt(text);
    } on Object {
      index = _path = null;
      rethrow;
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}

/// Der Untertitel an der Stelle [at], unten über dem Bild.
class TextSubtitleOverlay extends StatelessWidget {
  const TextSubtitleOverlay({super.key, required this.cues, required this.at});

  final List<Cue> cues;
  final Duration at;

  @override
  Widget build(BuildContext context) {
    final text = cueText(cues, at);
    if (text.isEmpty) return const SizedBox.shrink();
    final size = MediaQuery.sizeOf(context);
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, size.height * .08),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: (size.shortestSide / 18).clamp(16, 40),
              fontWeight: FontWeight.w600,
              height: 1.3,
              shadows: const [
                Shadow(blurRadius: 4),
                Shadow(blurRadius: 8),
                Shadow(offset: Offset(1, 1), blurRadius: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
