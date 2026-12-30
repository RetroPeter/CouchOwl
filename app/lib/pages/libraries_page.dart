import 'dart:async';

import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';

/// Verwalter: Bibliotheken anlegen, neu einlesen, entfernen.
class LibrariesPage extends StatefulWidget {
  const LibrariesPage({super.key});

  @override
  State<LibrariesPage> createState() => _LibrariesPageState();
}

class _LibrariesPageState extends State<LibrariesPage> {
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
    final skin = context.skin;
    final api = context.app.session.api;
    final libraries = _libraries;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.menuLibraries),
        backgroundColor: skin.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                32 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Skin.danger),
                    ),
                  ),
                if (libraries == null && _error == null)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                for (final library in libraries ?? const <Library>[])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _LibraryCard(
                      library,
                      onScan: () => _run(
                        () => api.post<void>('/libraries/${library.id}/scan'),
                      ),
                      onRemove: () => _remove(library),
                    ),
                  ),
                const SizedBox(height: 8),
                Align(
                  child: FilledButton.icon(
                    onPressed: _add,
                    icon: const Icon(Icons.add),
                    label: Text(l.libraryAdd),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard(
    this.library, {
    required this.onScan,
    required this.onRemove,
  });

  final Library library;
  final VoidCallback onScan;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final scan = library.scan;
    final muted = TextStyle(color: skin.muted, height: 1.45);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              library.name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Text(
              '${switch (library.kind) {
                'shows' => l.kindShows,
                'music' => l.navMusic,
                _ => l.kindMovies,
              }} · ${library.path}',
              style: muted,
            ),
            const SizedBox(height: 8),
            if (scan.running)
              Row(
                children: [
                  SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: skin.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(l.scanRunning),
                ],
              )
            else if (scan.error case final error?)
              Text(switch (error) {
                'library_not_found' => l.scanErrorNotFound,
                'library_empty' => l.scanErrorEmpty,
                _ => l.scanErrorOther,
              }, style: const TextStyle(color: Skin.danger))
            else if (scan.finished == null)
              Text(l.scanNever, style: muted)
            else ...[
              Text(l.scanSummary(scan.titles, scan.files)),
              if (scan.unrecognized > 0)
                Tooltip(
                  message: scan.unrecognizedNames.join('\n'),
                  child: Text(
                    l.scanUnrecognized(scan.unrecognized),
                    style: muted,
                  ),
                ),
              if (!scan.ffprobe) Text(l.scanNoFfprobe, style: muted),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: onRemove, child: Text(l.remove)),
                TextButton(
                  onPressed: scan.running ? null : onScan,
                  child: Text(l.libraryScan),
                ),
              ],
            ),
          ],
        ),
      ),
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
