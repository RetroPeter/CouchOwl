import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'play_actions.dart';
import 'title_parts.dart' show GhostPill;

/// Zeigt eine Folge mit Beschreibung: auf iPad und im Browser als Fenster in der Mitte, auf
/// dem Handy als Blatt von unten. Das Bild spielt ab, die Knöpfe darunter auch.
Future<void> showEpisodeInfo(
  BuildContext context, {
  required Episode episode,
  required int season,
  required TitleActions actions,
}) {
  final content = _EpisodeInfo(
    episode: episode,
    season: season,
    actions: actions,
  );
  if (Layout.of(context) == Layout.phone) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.skin.panel,
      builder: (_) => SafeArea(child: SingleChildScrollView(child: content)),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: context.skin.panel,
      insetPadding: const EdgeInsets.all(40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: SingleChildScrollView(child: content),
      ),
    ),
  );
}

class _EpisodeInfo extends StatelessWidget {
  const _EpisodeInfo({
    required this.episode,
    required this.season,
    required this.actions,
  });

  final Episode episode;
  final int season;
  final TitleActions actions;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final file = episode.file;
    final seconds = file?.media?.durationS;
    final aired = DateTime.tryParse(episode.aired ?? '');
    final started = file != null && !file.seen && file.progress > 0;
    final phone = Layout.of(context) == Layout.phone;
    // Erst schließen, dann handeln: Der Player legt sich sonst über das Fenster
    void then(Future<void> Function() action) {
      Navigator.of(context).pop();
      action();
    }

    void play({bool fromStart = false}) =>
        then(() => actions.play(fileId: file!.id, fromStart: fromStart));

    final picture = ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: file == null ? null : play,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (episode.hasThumb)
                  ApiImage(episode.thumbPath)
                else
                  const Blank(radius: 0),
                if (file != null)
                  Center(
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .55),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                if (started)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: LinearProgressIndicator(
                      value: file.progress,
                      minHeight: 4,
                      color: skin.accent,
                      backgroundColor: skin.text.withValues(alpha: .2),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.episodeLong(season, episode.number),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: skin.accent,
                ),
              ),
            ),
            if (!phone)
              IconButton(
                tooltip: l.close,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        Text(
          episode.name ?? l.episodeNumber(episode.number),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          [
            if (aired != null)
              MaterialLocalizations.of(context).formatShortDate(aired),
            if (seconds != null) l.minutes((seconds / 60).round()),
            if (episode.seen)
              l.statusSeen
            else if (started && seconds != null)
              l.timeLeft(l.minutes(((seconds - file.positionS) / 60).ceil())),
          ].join(' · '),
          style: TextStyle(fontSize: 13, color: skin.muted),
        ),
        const SizedBox(height: 12),
        Text(
          episode.plot ?? l.episodeNoPlot,
          style: TextStyle(
            fontSize: 14,
            height: 1.6,
            color: episode.plot == null ? skin.muted : skin.body,
          ),
        ),
      ],
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(22, phone ? 0 : 22, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (phone) ...[
            picture,
            const SizedBox(height: 16),
            text,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 300, child: picture),
                const SizedBox(width: 22),
                Expanded(child: text),
              ],
            ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (file != null) ...[
                PlayButton(
                  height: 44,
                  label: started ? l.resume : l.play,
                  onTap: play,
                ),
                if (started)
                  GhostPill(l.fromStart, onTap: () => play(fromStart: true)),
                GhostPill(
                  episode.seen ? l.markUnseen : l.markSeen,
                  onTap: () => then(
                    () => actions.setSeen(!episode.seen, fileId: file.id),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
