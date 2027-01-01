import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/music.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';

/// Eine Zeile eines Liedtexts; [at] fehlt ohne Zeitmarke.
typedef LyricLine = ({Duration? at, String text});

final _stamp = RegExp(r'^\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');

/// Zerlegt einen Liedtext in Zeilen. Zeitmarken „[01:23.45]“ am Zeilenanfang werden zur
/// Stelle; Kopfzeilen wie „[ar:…]“ fallen weg.
List<LyricLine> parseLyrics(String text) => [
  for (final raw in text.split(RegExp(r'\r?\n')))
    if (_stamp.firstMatch(raw) case final m?)
      (
        at: Duration(
          minutes: int.parse(m[1]!),
          seconds: int.parse(m[2]!),
          milliseconds: m[3] == null
              ? 0
              : int.parse(m[3]!.padRight(3, '0').substring(0, 3)),
        ),
        text: raw.substring(m.end).trim(),
      )
    else if (!RegExp(r'^\[[a-z]+:').hasMatch(raw.trim()))
      (at: null, text: raw.trim()),
];

/// Liedtext des laufenden Stücks als Blatt (Handy und schmale Fenster).
Future<void> showLyrics(BuildContext context, Track track) =>
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.skin.panel,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .75,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: LyricsView(track, title: true),
          ),
        ),
      ),
    );

/// Der Liedtext eines Stücks. Mit Zeitmarken hebt er die Zeile hervor, die gerade gesungen
/// wird, rollt mit und springt bei einem Tipp an die Stelle. Darüber steht, woher er
/// kommt.
class LyricsView extends StatefulWidget {
  const LyricsView(
    this.track, {
    super.key,
    this.title = false,
    this.large = false,
  });

  final Track track;

  /// Mit dem Namen des Stücks darüber (im Blatt)
  final bool title;

  /// Große Schrift neben dem Player im Querformat
  final bool large;

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  late Future<Json> _loading = _load();
  final _keys = <GlobalKey>[];
  int _shown = -1;

  Future<Json> _load() =>
      context.app.session.api.get<Json>('/tracks/${widget.track.id}/lyrics');

  @override
  void didUpdateWidget(LyricsView old) {
    super.didUpdateWidget(old);
    // Nächstes Stück: neuer Text
    if (old.track.id != widget.track.id) {
      _loading = _load();
      _shown = -1;
    }
  }

  /// Rollt die aktuelle Zeile ins obere Drittel, sobald sie wechselt
  void _follow(int current) {
    if (current == _shown || current < 0 || current >= _keys.length) return;
    _shown = current;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _keys[current].currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          alignment: .3,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final track = widget.track;
    return FutureBuilder(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(errorText(context, snapshot.error!)),
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final lines = switch (data['text']) {
          final String text => parseLyrics(text),
          _ => const <LyricLine>[],
        };
        if (lines.every((line) => line.text.isEmpty)) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(l.musicNoLyrics, style: TextStyle(color: skin.muted)),
          );
        }
        final synced = lines.any((line) => line.at != null);
        final origin = [
          if (synced) l.lyricsSynced,
          switch (data['source']) {
            'lrclib' => 'LRCLIB',
            'file' => l.lyricsFromFile,
            'tags' => l.lyricsFromTags,
            _ => null,
          },
        ].nonNulls.join(' · ');
        while (_keys.length < lines.length) {
          _keys.add(GlobalKey());
        }
        final size = widget.large ? 24.0 : 16.0;
        return ListenableBuilder(
          listenable: MusicPlayer.instance,
          builder: (context, _) {
            final player = MusicPlayer.instance;
            // Die Zeile, deren Zeitmarke zuletzt erreicht ist; nur beim selben Stück
            final playing = player.current?.track.id == track.id;
            final now = playing ? player.position : null;
            final current = now == null
                ? -1
                : lines.lastIndexWhere(
                    (line) => line.at != null && line.at! <= now,
                  );
            _follow(current);
            final total = player.duration.inMilliseconds;
            return ListView(
              shrinkWrap: true,
              children: [
                if (widget.title)
                  Text(
                    track.title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                if (origin.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 10),
                    child: Text(
                      origin,
                      style: TextStyle(fontSize: 12, color: skin.muted),
                    ),
                  ),
                for (final (i, line) in lines.indexed)
                  InkWell(
                    key: _keys[i],
                    borderRadius: BorderRadius.circular(8),
                    // Springt an die Stelle der Zeile
                    onTap: line.at == null || !playing || total <= 0
                        ? null
                        : () => player.seek(line.at!.inMilliseconds / total),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        line.text.isEmpty ? ' ' : line.text,
                        style: TextStyle(
                          fontSize: i == current ? size * 1.2 : size,
                          height: 1.4,
                          fontWeight: widget.large || i == current
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: i == current
                              ? (widget.large ? skin.text : skin.accent)
                              : i < current
                              ? skin.muted
                              : skin.body,
                        ),
                      ),
                    ),
                  ),
                if (synced)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      l.lyricsHint,
                      style: TextStyle(fontSize: 12, color: skin.muted),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
