import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'match_page.dart';
import 'settings_panels.dart' show say;

/// Lädt beim Öffnen und zeigt bis dahin einen Kreis, bei einem Fehler dessen Text.
class _Loaded<T> extends StatelessWidget {
  const _Loaded(this.future, {required this.builder});

  final Future<T> future;
  final Widget Function(BuildContext, T) builder;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) return Text(errorText(context, snapshot.error!));
      final data = snapshot.data;
      if (data == null) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return builder(context, data);
    },
  );
}

/// Metadaten-Quellen: die Schlüssel für TMDB, OMDb und TheTVDB. Der Server zeigt sie nie
/// wieder an; die Felder sind deshalb leer und ersetzen den Schlüssel nur, wenn etwas
/// darin steht.
class SourcesPanel extends StatefulWidget {
  const SourcesPanel({super.key});

  @override
  State<SourcesPanel> createState() => _SourcesPanelState();
}

class _SourcesPanelState extends State<SourcesPanel> {
  static const _path = '/settings/metadata';
  late final Api _api = context.app.session.api;
  late Future<Json> _sources = _api.get<Json>(_path);
  final _keys = {
    'tmdb_key': TextEditingController(),
    'omdb_key': TextEditingController(),
    'tvdb_key': TextEditingController(),
    'tvdb_pin': TextEditingController(),
  };
  Map<String, String> _status = const {};
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _keys.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save(Json body) async {
    setState(() => _busy = true);
    try {
      final saved = await _api.put<Json>(_path, body);
      for (final c in _keys.values) {
        c.clear();
      }
      if (mounted) {
        setState(() {
          _sources = Future.value(saved);
        });
        say(context, context.l.saved);
      }
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _test() async {
    setState(() => _busy = true);
    try {
      final result = await _api.post<List<dynamic>>('$_path/test');
      if (mounted) {
        setState(
          () => _status = {
            for (final s in result.cast<Json>())
              s['source'] as String: s['status'] as String,
          },
        );
      }
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.navMetadataSources, l.sourcesIntro),
        _Loaded(
          _sources,
          builder: (context, s) {
            Widget source(
              String source,
              String name,
              String hint, {
              required bool set,
              required List<(String, String)> fields,
            }) {
              final status = _status[source];
              return Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: SettingCard(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            set ? Icons.check_circle : Icons.circle_outlined,
                            size: 16,
                            color: set ? const Color(0xFF6FE0A0) : skin.muted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              switch (status) {
                                null =>
                                  set ? l.sourceKeySet : l.sourceKeyMissing,
                                'ok' => l.sourceOk,
                                'not_set' => l.sourceKeyMissing,
                                final code => errorText(
                                  context,
                                  ApiException(code),
                                ),
                              },
                              style: TextStyle(fontSize: 13, color: skin.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 12),
                      child: Text(
                        hint,
                        style: TextStyle(fontSize: 13, color: skin.muted),
                      ),
                    ),
                    for (final (key, label) in fields)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextField(
                          controller: _keys[key],
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            labelText: label,
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              tooltip: l.remove,
                              onPressed: _busy ? null : () => _save({key: ''}),
                              icon: const Icon(Icons.delete_outline, size: 18),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                source(
                  'tmdb',
                  'TMDB',
                  l.sourceTmdbHint,
                  set: s['tmdb_key_set'] == true,
                  fields: [('tmdb_key', l.sourceKey)],
                ),
                source(
                  'tvdb',
                  'TheTVDB',
                  s['tvdb_builtin'] == true
                      ? l.sourceTvdbBuiltin
                      : l.sourceTvdbHint,
                  set: s['tvdb_key_set'] == true || s['tvdb_builtin'] == true,
                  fields: [
                    ('tvdb_key', l.sourceKeyOwn),
                    ('tvdb_pin', l.sourceTvdbPin),
                  ],
                ),
                source(
                  'omdb',
                  'OMDb',
                  l.sourceOmdbHint,
                  set: s['omdb_key_set'] == true,
                  fields: [('omdb_key', l.sourceKey)],
                ),
                SettingCard(
                  children: [
                    SettingLine(
                      l.sourceLanguage,
                      l.sourceLanguageHint,
                      last: true,
                      control: SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'de', label: Text('DE')),
                          ButtonSegment(value: 'en', label: Text('EN')),
                        ],
                        selected: {s['language'] as String? ?? 'de'},
                        onSelectionChanged: _busy
                            ? null
                            : (v) => _save({'language': v.first}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _save({
                              for (final e in _keys.entries)
                                if (e.value.text.trim().isNotEmpty)
                                  e.key: e.value.text.trim(),
                            }),
                      child: Text(l.save),
                    ),
                    OutlinedButton(
                      onPressed: _busy ? null : _test,
                      child: Text(l.sourcesTest),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Abgleich & Schlösser: Titel ohne Metadaten der Reihe nach abgleichen, bekannte
/// Nummern ergänzen, die eigene Metadaten-Datei schreiben, alte NFO aufräumen.
class MatchingPanel extends StatefulWidget {
  const MatchingPanel({super.key});

  @override
  State<MatchingPanel> createState() => _MatchingPanelState();
}

class _MatchingPanelState extends State<MatchingPanel> {
  late final Api _api = context.app.session.api;
  late Future<List<TitleSummary>> _titles = _load();
  bool _busy = false;

  Future<List<TitleSummary>> _load() async => [
    for (final t in await _api.get<List<dynamic>>('/titles'))
      TitleSummary.fromJson(t as Json),
  ];

  Future<void> _task(String name) async {
    setState(() => _busy = true);
    try {
      await _api.post<void>('/tasks/$name');
      if (mounted) say(context, context.l.taskStarted);
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _cleanNfo() async {
    final l = context.l;
    setState(() => _busy = true);
    try {
      final files =
          ((await _api.get<Json>('/maintenance/nfo'))['files'] as List)
              .cast<String>();
      if (!mounted) return;
      if (files.isEmpty) {
        say(context, l.nfoNothing);
      } else {
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l.nfoConfirmTitle(files.length)),
            content: SizedBox(
              width: 560,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.nfoConfirmText),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final file in files)
                          Text(file, style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l.remove),
              ),
            ],
          ),
        );
        if (ok == true) {
          final done = await _api.post<Json>('/maintenance/nfo/delete');
          if (mounted) {
            say(
              context,
              l.nfoDeleted(
                done['deleted'] as int,
                (done['failed'] as List).length,
              ),
            );
          }
        }
      }
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.navMatching, l.matchingIntro),
        _Loaded(
          _titles,
          builder: (context, titles) {
            final open = titles.where((t) => !t.hasPlot).toList();
            return SettingCard(
              children: [
                SettingLine(
                  l.matchOpenTitles(open.length),
                  l.matchOpenHint,
                  control: FilledButton(
                    onPressed: open.isEmpty || _busy
                        ? null
                        : () async {
                            await openMatch(context, [
                              for (final t in open) t.id,
                            ]);
                            if (mounted) {
                              setState(() {
                                _titles = _load();
                              });
                            }
                          },
                    child: Text(l.matchStart),
                  ),
                ),
                SettingLine(
                  l.taskEnrich,
                  l.taskEnrichHint,
                  control: OutlinedButton(
                    onPressed: _busy ? null : () => _task('enrich'),
                    child: Text(l.taskRun),
                  ),
                ),
                SettingLine(
                  l.taskFiles,
                  l.taskFilesHint,
                  control: OutlinedButton(
                    onPressed: _busy ? null : () => _task('files'),
                    child: Text(l.taskRun),
                  ),
                ),
                SettingLine(
                  l.nfoClean,
                  l.nfoCleanHint,
                  last: true,
                  control: OutlinedButton(
                    onPressed: _busy ? null : _cleanNfo,
                    child: Text(l.nfoPreview),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Benutzer: Konten anlegen, ändern, entfernen.
class UsersPanel extends StatefulWidget {
  const UsersPanel({super.key});

  @override
  State<UsersPanel> createState() => _UsersPanelState();
}

class _UsersPanelState extends State<UsersPanel> {
  late final Api _api = context.app.session.api;
  late Future<List<User>> _users = _load();

  Future<List<User>> _load() async => [
    for (final u in await _api.get<List<dynamic>>('/users'))
      User.fromJson(u as Json),
  ];

  Future<void> _edit([User? user]) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _UserDialog(user),
    );
    if (changed == true && mounted) {
      setState(() {
        _users = _load();
      });
    }
  }

  Future<void> _delete(User user) async {
    final l = context.l;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.userDeleteConfirm(user.displayName)),
        content: Text(l.userDeleteHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.remove),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.delete<void>('/users/${user.id}');
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    if (mounted) {
      setState(() {
        _users = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final me = context.app.session.user!.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.navUsers, l.usersIntro),
        _Loaded(
          _users,
          builder: (context, users) => SettingCard(
            children: [
              for (final user in users)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: skin.text.withValues(alpha: .12),
                    foregroundColor: skin.text,
                    child: Text(
                      user.displayName.characters.first.toUpperCase(),
                    ),
                  ),
                  title: Text(
                    user.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${user.username} · ${user.isAdmin ? l.roleAdmin : l.roleUser}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: l.edit,
                        onPressed: () => _edit(user),
                        icon: const Icon(Icons.edit_outlined, size: 20),
                      ),
                      if (user.id != me)
                        IconButton(
                          tooltip: l.remove,
                          onPressed: () => _delete(user),
                          icon: const Icon(Icons.delete_outline, size: 20),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _edit,
          icon: const Icon(Icons.add, size: 18),
          label: Text(l.userAdd),
        ),
      ],
    );
  }
}

class _UserDialog extends StatefulWidget {
  const _UserDialog(this.user);

  /// Ohne: ein neues Konto
  final User? user;

  @override
  State<_UserDialog> createState() => _UserDialogState();
}

class _UserDialogState extends State<_UserDialog> {
  late final _username = TextEditingController(text: widget.user?.username);
  late final _display = TextEditingController(text: widget.user?.displayName);
  final _password = TextEditingController();
  late bool _admin = widget.user?.isAdmin ?? false;
  late bool _mayChange = widget.user?.canChangePassword ?? true;
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    for (final c in [_username, _display, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final api = context.app.session.api;
    final body = {
      'username': _username.text.trim(),
      'display_name': _display.text.trim(),
      if (_password.text.isNotEmpty) 'password': _password.text,
      'is_admin': _admin,
      'can_change_password': _mayChange,
    };
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = widget.user;
      user == null
          ? await api.post<void>('/users', body)
          : await api.patch<void>('/users/${user.id}', body);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final isMe = widget.user?.id == context.app.session.user!.id;
    InputDecoration field(String label, [String? hint]) => InputDecoration(
      labelText: label,
      helperText: hint,
      border: const OutlineInputBorder(),
    );
    return AlertDialog(
      backgroundColor: context.skin.panel,
      title: Text(widget.user == null ? l.userAdd : l.userEdit),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _username,
                autocorrect: false,
                decoration: field(l.username),
              ),
              const SizedBox(height: 12),
              TextField(controller: _display, decoration: field(l.displayName)),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                decoration: field(
                  widget.user == null ? l.password : l.newPassword,
                  widget.user == null ? null : l.userPasswordHint,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.roleAdmin),
                value: _admin,
                // Sich selbst kann der Verwalter die Rolle nicht nehmen
                onChanged: isMe ? null : (v) => setState(() => _admin = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.userMayChangePassword),
                value: _mayChange,
                onChanged: (v) => setState(() => _mayChange = v),
              ),
              if (_error case final error?)
                Text(
                  errorText(context, error),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(l.cancel),
        ),
        FilledButton(onPressed: _busy ? null : _save, child: Text(l.save)),
      ],
    );
  }
}

/// Laufende Aufgaben: Stand und Start der Hintergrundarbeiten.
class TasksPanel extends StatefulWidget {
  const TasksPanel({super.key});

  @override
  State<TasksPanel> createState() => _TasksPanelState();
}

class _TasksPanelState extends State<TasksPanel> {
  late final Api _api = context.app.session.api;
  List<Json>? _tasks;
  Object? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    // Solange etwas läuft, zeigt die Seite den Fortschritt
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_tasks?.any((t) => t['running'] == true) ?? false) _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final tasks = (await _api.get<List<dynamic>>('/tasks')).cast<Json>();
      if (mounted) setState(() => _tasks = tasks);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _run(String id) async {
    try {
      await _api.post<void>('/tasks/$id');
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final tasks = _tasks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.navTasks, l.tasksIntro),
        if (_error case final error?)
          Text(errorText(context, error))
        else if (tasks == null)
          const Center(child: CircularProgressIndicator())
        else
          SettingCard(
            children: [
              for (final (i, task) in tasks.indexed)
                () {
                  final id = task['id'] as String;
                  final running = task['running'] == true;
                  final (done, total, skipped) = (
                    task['done'] as int? ?? 0,
                    task['total'] as int? ?? 0,
                    task['skipped'] as int? ?? 0,
                  );
                  final error = task['error'] as String?;
                  final state = running
                      ? l.taskProgress(done, total)
                      : error != null
                      ? errorText(context, ApiException(error))
                      : task['finished'] == null
                      ? l.taskNever
                      : l.taskDone(done, skipped);
                  return SettingLine(
                    switch (id) {
                      'scan' => l.taskScan,
                      'enrich' => l.taskEnrich,
                      _ => l.taskFiles,
                    },
                    state,
                    last: i == tasks.length - 1,
                    control: running
                        ? SizedBox(
                            width: 120,
                            child: LinearProgressIndicator(
                              value: total > 0 ? done / total : null,
                              color: skin.fill,
                            ),
                          )
                        : OutlinedButton(
                            onPressed: () => _run(id),
                            child: Text(l.taskRun),
                          ),
                  );
                }(),
            ],
          ),
      ],
    );
  }
}

/// Sicherung: Kopien der Datenbank im Datenordner des Servers.
class BackupPanel extends StatefulWidget {
  const BackupPanel({super.key});

  @override
  State<BackupPanel> createState() => _BackupPanelState();
}

class _BackupPanelState extends State<BackupPanel> {
  late final Api _api = context.app.session.api;
  late Future<List<Json>> _backups = _api
      .get<List<dynamic>>('/backups')
      .then((list) => list.cast<Json>());
  bool _busy = false;

  Future<void> _change(Future<Object?> Function() work) async {
    setState(() => _busy = true);
    try {
      await work();
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _backups = _api
            .get<List<dynamic>>('/backups')
            .then((list) => list.cast<Json>());
      });
    }
  }

  Future<void> _restore(String name, String date) async {
    final l = context.l;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.backupRestoreConfirm(date)),
        content: Text(l.backupRestoreText),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.backupRestore),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _api.post<void>('/backups/$name/restore');
      // Der Server endet gleich; die Knöpfe bleiben gesperrt, bis er wieder da ist
      if (mounted) say(context, l.backupRestoring);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      say(context, errorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String date(Json backup) =>
        MaterialLocalizations.of(context).formatFullDate(
          DateTime.fromMillisecondsSinceEpoch(
            (backup['created'] as int) * 1000,
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.navBackup, l.backupIntro),
        FilledButton.icon(
          onPressed: _busy
              ? null
              : () => _change(() => _api.post<List<dynamic>>('/backups')),
          icon: const Icon(Icons.save_outlined, size: 18),
          label: Text(l.backupNow),
        ),
        const SizedBox(height: 16),
        _Loaded(
          _backups,
          builder: (context, backups) => backups.isEmpty
              ? Text(l.backupNone, style: TextStyle(color: skin.muted))
              : SettingCard(
                  children: [
                    for (final backup in backups)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          date(backup),
                          locale: Locale(locale.split('-').first),
                        ),
                        subtitle: Text(
                          '${backup['name']} · ${((backup['size'] as int) / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: l.backupRestore,
                              onPressed: _busy
                                  ? null
                                  : () => _restore(
                                      backup['name'] as String,
                                      date(backup),
                                    ),
                              icon: const Icon(
                                Icons.settings_backup_restore,
                                size: 20,
                              ),
                            ),
                            IconButton(
                              tooltip: l.remove,
                              onPressed: _busy
                                  ? null
                                  : () => _change(
                                      () => _api.delete<void>(
                                        '/backups/${backup['name']}',
                                      ),
                                    ),
                              icon: const Icon(Icons.delete_outline, size: 20),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        Text(
          l.backupRestoreHint,
          style: TextStyle(fontSize: 13, height: 1.5, color: skin.muted),
        ),
      ],
    );
  }
}
