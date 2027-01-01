import 'dart:async';

import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'auto_match_page.dart';
import 'library_create.dart';

/// Verwalter: Bibliotheken anlegen, neu einlesen, entfernen. Ein Bereich der Einstellungen.
class LibrariesPanel extends StatefulWidget {
  const LibrariesPanel({super.key});

  @override
  State<LibrariesPanel> createState() => _LibrariesPanelState();
}

class _LibrariesPanelState extends State<LibrariesPanel> {
  List<Library>? _libraries;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await context.app.session.api.get<List<dynamic>>(
        '/libraries',
      );
      if (!mounted) return;
      final libraries = [for (final l in list) Library.fromJson(l as Json)];
      setState(() => _libraries = libraries);
      // Solange eingelesen wird, den Stand nachholen
      _poll?.cancel();
      if (libraries.any((l) => l.scan.running)) {
        _poll = Timer(const Duration(seconds: 2), _load);
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    }
  }

  /// Führt eine Änderung aus und zeigt danach den neuen Stand oder den Fehler.
  Future<void> _run(Future<void> Function() action) async {
    setState(() => _error = null);
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    }
    if (mounted) await _load();
  }

  Future<void> _add() async {
    final created = await openLibraryCreate(context);
    if (created == true && mounted) await _load();
  }

  Future<void> _remove(Library library) async {
    final l = context.l;
    final api = context.app.session.api;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.skin.panel,
        content: Text(l.libraryDeleteConfirm(library.name)),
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
    if (confirmed == true) {
      await _run(() => api.delete<void>('/libraries/${library.id}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final api = context.app.session.api;
    final libraries = _libraries;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.menuLibraries, l.librariesIntro),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: const TextStyle(color: Skin.danger)),
          ),
        if (libraries == null && _error == null)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (libraries != null && libraries.isNotEmpty)
          SettingCard(
            children: [
              for (final (i, library) in libraries.indexed)
                _LibraryLine(
                  library,
                  last: i == libraries.length - 1,
                  onScan: () => _run(
                    () => api.post<void>('/libraries/${library.id}/scan'),
                  ),
                  onRemove: () => _remove(library),
                ),
            ],
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.add, size: 18),
          label: Text(l.libraryAdd),
        ),
      ],
    );
  }
}

/// Eine Bibliothek als Zeile der Karte: Art, Name und Ordner, darunter der Stand des
/// Einlesens, rechts Neu einlesen und Entfernen.
class _LibraryLine extends StatelessWidget {
  const _LibraryLine(
    this.library, {
    required this.onScan,
    required this.onRemove,
    required this.last,
  });

  final Library library;
  final VoidCallback onScan;
  final VoidCallback onRemove;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final scan = library.scan;
    final muted = TextStyle(fontSize: 13, color: skin.muted);
    final (icon, kind) = switch (library.kind) {
      'shows' => (Icons.tv_outlined, l.kindShows),
      'music' => (Icons.music_note_outlined, l.navMusic),
      _ => (Icons.movie_outlined, l.kindMovies),
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(color: skin.text.withValues(alpha: .06)),
              ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: skin.text.withValues(alpha: .12),
            foregroundColor: skin.text,
            child: Icon(icon, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  library.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text('$kind · ${library.path}', style: muted),
                const SizedBox(height: 3),
                if (scan.waiting)
                  Row(
                    children: [
                      Icon(Icons.hourglass_empty, size: 14, color: skin.muted),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(switch (library.waitingFor) {
                          final name? => l.scanWaitingFor(name),
                          null => l.scanWaiting,
                        }, style: muted),
                      ),
                    ],
                  )
                else if (scan.running)
                  Row(
                    children: [
                      SizedBox.square(
                        dimension: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: skin.accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(l.scanRunning, style: muted),
                    ],
                  )
                else if (scan.error case final error?)
                  Text(switch (error) {
                    'library_not_found' => l.scanErrorNotFound,
                    'library_empty' => l.scanErrorEmpty,
                    _ => l.scanErrorOther,
                  }, style: muted.copyWith(color: Skin.danger))
                else if (scan.finished == null)
                  Text(l.scanNever, style: muted)
                else ...[
                  Text(
                    l.scanSummary(scan.titles, scan.files),
                    style: muted.copyWith(color: skin.body),
                  ),
                  if (scan.unrecognized > 0)
                    _ListLink(
                      l.scanUnrecognized(scan.unrecognized),
                      dialog: () => _SkippedDialog(library),
                    ),
                  if (library.multiFile > 0)
                    _ListLink(
                      l.multiFileLink(library.multiFile),
                      dialog: () => _MultiFileDialog(library),
                    ),
                  if (!scan.ffprobe) Text(l.scanNoFfprobe, style: muted),
                ],
              ],
            ),
          ),
          // Musik hat keinen Abgleich mit dem Netz
          if (library.kind != 'music')
            IconButton(
              tooltip: l.libraryEdit,
              onPressed: () => openLibraryEdit(context, library),
              icon: const Icon(Icons.tune, size: 20),
            ),
          IconButton(
            tooltip: l.libraryScan,
            onPressed: scan.running ? null : onScan,
            icon: const Icon(Icons.refresh, size: 20),
          ),
          IconButton(
            tooltip: l.remove,
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline, size: 20),
          ),
        ],
      ),
    );
  }
}

/// Alles, was das letzte Einlesen übergangen hat, mit Grund
/// Unterstrichene Zeile unter der Zusammenfassung, die eine Liste öffnet.
class _ListLink extends StatelessWidget {
  const _ListLink(this.text, {required this.dialog});

  final String text;
  final Widget Function() dialog;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 13, color: context.skin.muted);
    return InkWell(
      onTap: () => showDialog<void>(context: context, builder: (_) => dialog()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              text,
              style: muted.copyWith(decoration: TextDecoration.underline),
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: muted.color),
        ],
      ),
    );
  }
}

/// Filme mit mehreren Dateien (Fassungen), je mit ihren Dateinamen.
class _MultiFileDialog extends StatelessWidget {
  const _MultiFileDialog(this.library);

  final Library library;

  @override
  Widget build(BuildContext context) => _ListDialog(
    title: context.l.multiFileTitle(library.name),
    path: '/libraries/${library.id}/multi-file',
    item: (context, item) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          [item['title'], ?item['year']].join(' · '),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        for (final name in (item['files'] as List).cast<String>())
          SelectableText(
            name,
            style: TextStyle(fontSize: 12, color: context.skin.muted),
          ),
      ],
    ),
  );
}

class _SkippedDialog extends StatelessWidget {
  const _SkippedDialog(this.library);

  final Library library;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return _ListDialog(
      title: l.skippedTitle(library.name),
      path: '/libraries/${library.id}/skipped',
      item: (context, item) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            item['path'] as String? ?? '',
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 2),
          Text(switch (item['reason']) {
            'unreadable' => l.skipUnreadable,
            'bad_name' => l.skipBadName,
            'no_video' => l.skipNoVideo,
            'disc' => l.skipDisc,
            'iso' => l.skipIso,
            'too_deep' => l.skipTooDeep,
            'loose_file' => l.skipLooseFile,
            _ => l.skipNoEpisode,
          }, style: TextStyle(fontSize: 12, color: skin.muted)),
        ],
      ),
    );
  }
}

/// Eine Liste vom Server in einem Fenster.
class _ListDialog extends StatelessWidget {
  const _ListDialog({
    required this.title,
    required this.path,
    required this.item,
  });

  final String title;
  final String path;
  final Widget Function(BuildContext context, Json item) item;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final list = context.app.session.api.get<List<dynamic>>(path);
    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 640,
        height: 480,
        child: FutureBuilder(
          future: list,
          builder: (context, snapshot) {
            final items = snapshot.data;
            if (snapshot.hasError) return Text(l.scanErrorOther);
            if (items == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(height: 16),
              itemBuilder: (context, i) => item(context, items[i] as Json),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.close),
        ),
      ],
    );
  }
}
