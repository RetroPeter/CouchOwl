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

/// Liedtext des laufenden Stücks als Blatt. Mit Zeitmarken hebt es die Zeile hervor, die
/// gerade gesungen wird.
Future<void> showLyrics(BuildContext context, Track track) {
  final api = context.app.session.api;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.skin.panel,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) =>
        _Lyrics(api.get<Json>('/tracks/${track.id}/lyrics'), track),
  );
}

class _Lyrics extends StatelessWidget {
  const _Lyrics(this.loading, this.track);

  final Future<Json> loading;
  final Track track;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .75,
        ),
        child: FutureBuilder(
          future: loading,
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
                child: Text(
                  l.musicNoLyrics,
                  style: TextStyle(color: skin.muted),
                ),
              );
            }
            return ListenableBuilder(
              listenable: MusicPlayer.instance,
              builder: (context, _) {
                final player = MusicPlayer.instance;
                // Die Zeile, deren Zeitmarke zuletzt erreicht ist; nur beim selben Stück
                final now = player.current?.track.id == track.id
                    ? player.position
                    : null;
                final current = now == null
                    ? -1
                    : lines.lastIndexWhere(
                        (line) => line.at != null && line.at! <= now,
                      );
                return ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  children: [
                    Text(
                      track.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final (i, line) in lines.indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(
                          line.text,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.4,
                            fontWeight: i == current
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: i == current ? skin.accent : skin.body,
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
