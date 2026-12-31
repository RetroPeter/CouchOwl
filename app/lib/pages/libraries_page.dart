import 'dart:async';

import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'auto_match_page.dart';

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
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _AddLibraryDialog(),
    );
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
                if (scan.running)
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
                    InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (_) => _SkippedDialog(library),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              l.scanUnrecognized(scan.unrecognized),
                              style: muted.copyWith(
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: skin.muted,
                          ),
                        ],
                      ),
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
class _SkippedDialog extends StatelessWidget {
  const _SkippedDialog(this.library);

  final Library library;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final list = context.app.session.api.get<List<dynamic>>(
      '/libraries/${library.id}/skipped',
    );
    return AlertDialog(
      title: Text(l.skippedTitle(library.name)),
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
              itemBuilder: (context, i) {
                final item = items[i] as Json;
                return Column(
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
                      'too_deep' => l.skipTooDeep,
                      'loose_file' => l.skipLooseFile,
                      _ => l.skipNoEpisode,
                    }, style: TextStyle(fontSize: 12, color: skin.muted)),
                  ],
                );
              },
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

/// Name, Art und Ordner einer neuen Bibliothek. Schließt mit `true`, wenn sie angelegt ist.
class _AddLibraryDialog extends StatefulWidget {
  const _AddLibraryDialog();

  @override
  State<_AddLibraryDialog> createState() => _AddLibraryDialogState();
}

class _AddLibraryDialogState extends State<_AddLibraryDialog> {
  final _name = TextEditingController();
  String _kind = 'movies';
  List<String>? _folders;
  String? _folder;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadFolders();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _loadFolders() async {
    try {
      final json = await context.app.session.api.get<Json>(
        '/libraries/folders',
      );
      if (!mounted) return;
      setState(() => _folders = (json['folders'] as List).cast<String>());
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    }
  }

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.app.session.api.post<Json>('/libraries', {
        // Ohne eigenen Namen heißt die Bibliothek wie ihr Ordner
        'name': _name.text.trim().isEmpty ? _folder : _name.text.trim(),
        'kind': _kind,
        'path': _folder,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorText(context, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final folders = _folders;
    return AlertDialog(
      backgroundColor: skin.panel,
      title: Text(l.libraryAdd),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (folders == null && _error == null)
              const Center(child: CircularProgressIndicator())
            else if (folders != null && folders.isEmpty)
              Text(l.libraryNoFolders, style: TextStyle(color: skin.body))
            else if (folders != null) ...[
              DropdownButtonFormField<String>(
                initialValue: _folder,
                decoration: InputDecoration(labelText: l.libraryFolder),
                dropdownColor: skin.panel,
                items: [
                  for (final folder in folders)
                    DropdownMenuItem(value: folder, child: Text(folder)),
                ],
                onChanged: (v) => setState(() => _folder = v),
              ),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'movies', label: Text(l.kindMovies)),
                  ButtonSegment(value: 'shows', label: Text(l.kindShows)),
                  ButtonSegment(value: 'music', label: Text(l.navMusic)),
                ],
                selected: {_kind},
                onSelectionChanged: (v) => setState(() => _kind = v.first),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: l.libraryName,
                  hintText: _folder,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Skin.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: _busy || _folder == null ? null : _create,
          child: Text(l.create),
        ),
      ],
    );
  }
}
