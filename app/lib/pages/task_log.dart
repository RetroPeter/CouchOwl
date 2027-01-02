import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../l10n/app_localizations.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';

/// Name und Erklärung einer Aufgabe, für die Liste und das Protokoll
(String, String) taskTexts(L l, String id) => switch (id) {
  'scan' => (l.taskScan, l.taskScanInfo),
  'segments' => (l.taskSegments, l.taskSegmentsInfo),
  'thumbs' => (l.taskThumbs, l.taskThumbsInfo),
  'auto_match' => (l.taskAutoMatch, l.taskAutoMatchInfo),
  'ratings' => (l.taskRatings, l.taskRatingsInfo),
  'years' => (l.taskYears, l.taskYearsInfo),
  'refresh' => (l.taskRefresh, l.taskRefreshInfo),
  'rename' => (l.taskRename, l.taskRenameInfo),
  'cleanup' => (l.taskCleanup, l.taskCleanupInfo),
  'media_images' => (l.taskMediaImages, l.taskMediaImagesInfo),
  'files' => (l.taskFiles, l.taskFilesInfo),
  // Eine Aufgabe, die diese App noch nicht kennt (neuerer Server): ihre Kennung
  final other => (other, ''),
};

/// „02.01.27 10:48“, mit `timeOnly` nur „10:48“
String shortWhen(BuildContext context, int unix, {bool timeOnly = false}) {
  final local = MaterialLocalizations.of(context);
  final at = DateTime.fromMillisecondsSinceEpoch(unix * 1000);
  final time = local.formatTimeOfDay(
    TimeOfDay.fromDateTime(at),
    alwaysUse24HourFormat: true,
  );
  return timeOnly ? time : '${local.formatShortDate(at)} $time';
}

/// Protokoll unter „Laufende Aufgaben“: was die Aufgaben getan haben und was schiefging,
/// neueste zuerst. `stamp` ändert sich, wenn eine Aufgabe startet oder endet; dann lädt
/// die Liste von vorn.
class TaskLog extends StatefulWidget {
  const TaskLog({super.key, required this.stamp});

  final String stamp;

  @override
  State<TaskLog> createState() => _TaskLogState();
}

class _TaskLogState extends State<TaskLog> {
  static const _page = 50;
  late final Api _api = context.app.session.api;
  final _entries = <Json>[];
  bool _loading = false;
  bool _end = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _more();
  }

  @override
  void didUpdateWidget(TaskLog old) {
    super.didUpdateWidget(old);
    if (old.stamp != widget.stamp) {
      _entries.clear();
      _end = false;
      _more();
    }
  }

  Future<void> _more() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final before = _entries.isEmpty ? '' : '&before=${_entries.last['id']}';
      final page = (await _api.get<List<dynamic>>(
        '/tasks/log?limit=$_page$before',
      )).cast<Json>();
      if (!mounted) return;
      setState(() {
        _entries.addAll(page);
        _end = page.length < _page;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  String _line(Json e) {
    final l = context.l;
    final d = e['detail'] as Json? ?? const {};
    final task = taskTexts(l, d['task'] as String? ?? '').$1;
    return switch (e['action']) {
      'task_started' => l.logTaskStarted(task),
      'task_done' =>
        '$task: ${l.taskDone(d['done'] as int? ?? 0, d['skipped'] as int? ?? 0)}',
      'task_paused' => l.logTaskPaused(task),
      'task_cancelled' => l.logTaskCancelled(task),
      'file_too_slow' => l.logFileTooSlow(d['path'] as String? ?? ''),
      'task_failed' => l.logTaskFailed(
        task,
        errorText(context, ApiException(d['error'] as String? ?? '')),
      ),
      'file_not_deleted' => l.logFileNotDeleted(
        d['path'] as String? ?? '',
        switch (d['reason']) {
          'no_permission' => l.cleanupReasonPermission,
          'read_only' => l.cleanupReasonReadOnly,
          'gone' => l.cleanupReasonGone,
          _ => l.cleanupReasonOther,
        },
      ),
      final other => '$other ${d.isEmpty ? '' : d}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return SettingCard(
      title: l.logTitle,
      children: [
        for (final e in _entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_line(e), style: const TextStyle(fontSize: 14)),
                Text(
                  shortWhen(context, e['created_at'] as int),
                  style: TextStyle(fontSize: 12, color: skin.muted),
                ),
              ],
            ),
          ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error case final error?)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(errorText(context, error)),
          )
        else if (_entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(l.logEmpty, style: TextStyle(color: skin.muted)),
          )
        else if (!_end)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: _more, child: Text(l.logMore)),
          ),
      ],
    );
  }
}
