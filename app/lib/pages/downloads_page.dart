import 'package:flutter/material.dart';

import '../core/downloads.dart';
import '../core/media.dart';
import '../core/playback.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'download_parts.dart' show sizeText;
import 'player_page.dart' show playerBuilder;

/// Downloads auf dem Gerät: Fortschritt, Platz, Löschen, Abspielen. Funktioniert auch
/// ohne Server ([offline]); dann fehlen die Bilder, und der Gesehen-Stand wird später
/// nachgetragen.
class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key, this.offline = false});

  final bool offline;

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  final _downloads = Downloads.instance;
  late Future<int?> _free = _downloads.freeBytes();

  @override
  void initState() {
    super.initState();
    _downloads.addListener(_refreshFree);
  }

  @override
  void dispose() {
    _downloads.removeListener(_refreshFree);
    super.dispose();
  }

  void _refreshFree() => setState(() => _free = _downloads.freeBytes());

  Future<void> _removeAll() async {
    final l = context.l;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.downloadsRemoveAll),
        content: Text(l.downloadsRemoveAllText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.remove),
          ),
        ],
      ),
    );
    if (ok ?? false) await _downloads.removeAll();
  }

  /// Spielt eine fertige Datei vom Gerät; die Angaben kommen aus dem Download.
  void _play(DownloadItem item) {
    final file = MediaFile.fromJson({
      'id': item.fileId,
      'name': item.name,
      'size': item.size,
    });
    final request = PlayRequest(
      title: item.title,
      plot: null,
      color: null,
      items: [
        PlayItem(
          file,
          season: item.season,
          episode: item.episode == null
              ? null
              : Episode.fromJson({
                  'id': 0,
                  'episode': item.episode,
                  'name': item.episodeName,
                  'has_thumb': false,
                  'files': const [],
                }),
        ),
      ],
      index: 0,
      titleId: item.titleId,
    );
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => playerBuilder(request)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: _downloads,
            builder: (context, _) {
              final items = _downloads.items;
              return ListView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: l.back,
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l.downloads,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: FutureBuilder(
                          future: _free,
                          builder: (context, free) => Text(
                            [
                              l.downloadsUsed(sizeText(_downloads.usedBytes)),
                              if (free.data case final f?)
                                l.downloadsFree(sizeText(f)),
                            ].join(' · '),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: skin.muted),
                          ),
                        ),
                      ),
                      if (items.isNotEmpty)
                        OutlinedButton(
                          onPressed: _removeAll,
                          child: Text(l.downloadsRemoveAll),
                        ),
                    ],
                  ),
                  if (widget.offline) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: skin.accent.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        l.downloadsOffline,
                        style: TextStyle(fontSize: 13, color: skin.body),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        l.downloadsEmpty,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: skin.muted),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: BoxDecoration(
                        color: skin.text.withValues(alpha: .05),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          for (final (i, item) in items.indexed)
                            _Row(
                              item,
                              first: i == 0,
                              offline: widget.offline,
                              onPlay: switch (item.state) {
                                DownloadState.done => () => _play(item),
                                DownloadState.paused => () => _downloads.resume(
                                  item.fileId,
                                ),
                                _ => null,
                              },
                              onRemove: () => _downloads.remove(item.fileId),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(
    this.item, {
    required this.first,
    required this.offline,
    required this.onPlay,
    required this.onRemove,
  });

  final DownloadItem item;
  final bool first;
  final bool offline;
  final VoidCallback? onPlay;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final done = item.state == DownloadState.done;
    final heading = item.season != null && item.episode != null
        ? '${item.title} · ${l.episodeLong(item.season!, item.episode!)}'
        : item.title;
    final kind = item.isShow ? item.episodeName ?? '' : l.kindMovie;
    final sub = switch (item.state) {
      DownloadState.done => [kind, sizeText(item.size), l.downloaded],
      DownloadState.failed => [kind, l.downloadFailed],
      DownloadState.waiting when item.progress == 0 => [l.downloadWaiting],
      DownloadState.paused => [l.downloadPaused],
      _ => [
        l.downloadOf(
          sizeText((item.size * item.progress).round()),
          sizeText(item.size),
        ),
        if (item.speed > 0) '${(item.speed * 8 / 1000000).round()} Mbit/s',
      ],
    }.where((s) => s.isNotEmpty).join(' · ');
    return InkWell(
      onTap: onPlay,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: first
              ? null
              : Border(
                  top: BorderSide(color: skin.text.withValues(alpha: .06)),
                ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 120,
                height: 68,
                child: offline
                    ? const Blank(radius: 0)
                    : ApiImage(
                        '/titles/${item.titleId}/backdrop',
                        fallback: const Blank(radius: 0),
                      ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    heading,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(sub, style: TextStyle(fontSize: 12, color: skin.muted)),
                  if (!done && item.state != DownloadState.failed) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: item.progress,
                        minHeight: 4,
                        color: skin.accent,
                        backgroundColor: skin.text.withValues(alpha: .12),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: done ? l.remove : l.cancel,
              icon: Icon(
                done ? Icons.delete_outline : Icons.close,
                color: skin.muted,
              ),
              onPressed: onRemove,
            ),
          ],
        ),
      ),
    );
  }
}
