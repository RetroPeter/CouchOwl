import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'account_avatar.dart' show UserAvatar;
import 'maintenance_panels.dart' show MediaImagesCard;
import 'user_dialog.dart';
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

/// Metadaten-Quellen: die Schlüssel für TMDB, OMDb, TheTVDB, fanart.tv und TheAudioDB,
/// dazu die Schalter der Musik-Quellen ohne Pflichtschlüssel. Der Server zeigt die
/// Schlüssel nie wieder an; die Felder sind deshalb leer und ersetzen den Schlüssel nur,
/// wenn etwas darin steht.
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
    'fanart_key': TextEditingController(),
    'audiodb_key': TextEditingController(),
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
              // Quellen ohne Pflichtschlüssel: an oder aus; `set` heißt dann „an“
              String? toggle,
            }) {
              final status = _status[source];
              final keyless = toggle != null;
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
                          // Nach „Verbindung prüfen“ zählt das Ergebnis, vorher nur,
                          // ob ein Schlüssel gespeichert ist
                          switch (status) {
                            'ok' => const Icon(
                              Icons.check_circle,
                              size: 16,
                              color: Color(0xFF6FE0A0),
                            ),
                            null when set => const Icon(
                              Icons.check_circle,
                              size: 16,
                              color: Color(0xFF6FE0A0),
                            ),
                            null || 'not_set' => Icon(
                              Icons.circle_outlined,
                              size: 16,
                              color: skin.muted,
                            ),
                            _ => const Icon(
                              Icons.cancel,
                              size: 16,
                              color: Skin.danger,
                            ),
                          },
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              switch (status) {
                                null when keyless =>
                                  set ? l.sourceNoKeyNeeded : l.sourceOff,
                                null =>
                                  set ? l.sourceKeySet : l.sourceKeyMissing,
                                'ok' => l.sourceOk,
                                'not_set' when keyless => l.sourceOff,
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
                    if (toggle != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                l.sourceUse,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Switch(
                              value: set,
                              onChanged: _busy
                                  ? null
                                  : (on) => _save({toggle: on}),
                            ),
                          ],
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

            Widget heading(String text) => Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 10),
              child: Text(
                text.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: skin.muted,
                ),
              ),
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(l.sourcesMovies),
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
                source(
                  'fanart',
                  'fanart.tv',
                  l.sourceFanartHint,
                  set: s['fanart_key_set'] == true,
                  fields: [('fanart_key', l.sourceKey)],
                ),
                heading(l.sourcesMusic),
                source(
                  'musicbrainz',
                  'MusicBrainz & Cover Art Archive',
                  l.sourceMusicbrainzHint,
                  set: s['musicbrainz'] != false,
                  fields: const [],
                  toggle: 'musicbrainz',
                ),
                source(
                  'audiodb',
                  'TheAudioDB',
                  l.sourceAudiodbHint,
                  set: s['audiodb'] != false,
                  fields: [('audiodb_key', l.sourceKeyOptional)],
                  toggle: 'audiodb',
                ),
                source(
                  'lrclib',
                  'LRCLIB',
                  l.sourceLrclibHint,
                  set: s['lrclib'] != false,
                  fields: const [],
                  toggle: 'lrclib',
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
  bool _busy = false;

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
        const MediaImagesCard(),
        const SizedBox(height: 18),
        // Offene Titel gleicht man unter „Abgleich prüfen“ der Reihe nach ab
        SettingCard(
          title: l.settingsFiles,
          children: [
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
      builder: (_) => UserDialog(user),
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
                  leading: UserAvatar(user, size: 40),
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
    // Überschreibt alles, auch Gesperrtes: nur nach Rückfrage
    if (id == 'refresh' && !await _sure()) return;
    try {
      await _api.post<void>('/tasks/$id');
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    await _load();
  }

  Future<bool> _sure() async {
    final l = context.l;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l.taskRefreshConfirm),
            content: Text(l.taskRefreshConfirmText),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l.taskRefreshStart),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tasks = _tasks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.navTasks, l.tasksIntro),
        if (_error case final error?)
          Text(errorText(context, error))
        else if (tasks == null)
          const Center(child: CircularProgressIndicator())
        else ...[
          _card(tasks.where((t) => !_helpers.contains(t['id'])).toList()),
          if (tasks.where((t) => _helpers.contains(t['id'])).toList()
              case final helpers when helpers.isNotEmpty) ...[
            const SizedBox(height: 16),
            SettingCard(
              title: l.tasksHelpers,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(
                    l.tasksHelpersIntro,
                    style: TextStyle(fontSize: 13, color: context.skin.muted),
                  ),
                ),
                ..._lines(helpers),
              ],
            ),
          ],
        ],
      ],
    );
  }

  /// Aufgaben, die nur eine Zeit lang bleiben; sie stehen unten unter „Helfer“
  static const _helpers = {'refresh'};

  Widget _card(List<Json> tasks) => SettingCard(children: _lines(tasks));

  List<Widget> _lines(List<Json> tasks) {
    final l = context.l;
    final skin = context.skin;
    return [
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
          final noRatings = task['no_ratings'] as int? ?? 0;
          final current = task['current'] as String?;
          final state = running
              ? current == null
                    ? l.taskProgress(done, total)
                    : l.taskRenameState(done, total, current)
              // Am Tageslimit pausiert die Aufgabe nur; nachts geht es weiter
              : error == 'omdb_limit'
              ? l.taskRatingsPaused(done, total)
              : error != null
              ? errorText(context, ApiException(error))
              : task['finished'] == null
              ? l.taskNever
              : [
                  l.taskDone(done, skipped),
                  if (noRatings > 0) l.taskNoRatings(noRatings),
                ].join('. ');
          final (name, info) = switch (id) {
            'scan' => (l.taskScan, l.taskScanInfo),
            'segments' => (l.taskSegments, l.taskSegmentsInfo),
            'thumbs' => (l.taskThumbs, l.taskThumbsInfo),
            'auto_match' => (l.taskAutoMatch, l.taskAutoMatchInfo),
            'ratings' => (l.taskRatings, l.taskRatingsInfo),
            'years' => (l.taskYears, l.taskYearsInfo),
            'refresh' => (l.taskRefresh, l.taskRefreshInfo),
            'rename' => (l.taskRename, l.taskRenameInfo),
            'media_images' => (l.taskMediaImages, l.taskMediaImagesInfo),
            _ => (l.taskFiles, l.taskFilesInfo),
          };
          return SettingLine(
            name,
            state,
            info: info,
            last: i == tasks.length - 1,
            control: running
                ? SizedBox(
                    width: 120,
                    child: LinearProgressIndicator(
                      value: total > 0 ? done / total : null,
                      color: skin.fill,
                    ),
                  )
                // Das Umbenennen startet nur von seiner eigenen Seite, nach
                // Vorschau und Bestätigung
                : id == 'rename'
                ? const SizedBox.shrink()
                : OutlinedButton(
                    onPressed: () => _run(id),
                    child: Text(l.taskRun),
                  ),
          );
        }(),
    ];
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
