import 'dart:async';

import 'package:dio/dio.dart' show ResponseType;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/save_file.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'settings_page.dart';
import 'settings_panels.dart' show say;

enum _Filter { changes, movies, shows, skipped }

/// „Ordner und Dateien umbenennen“: Vorschau alt → neu, zweite Bestätigung, Protokoll der
/// letzten Läufe mit „Zurücknehmen“. Der Lauf selbst ist eine Aufgabe des Servers.
class RenamePanel extends StatefulWidget {
  const RenamePanel({super.key});

  @override
  State<RenamePanel> createState() => _RenamePanelState();
}

class _RenamePanelState extends State<RenamePanel> {
  /// So viele Zeilen zeigt die Liste auf einmal; mehr auf Knopfdruck
  static const _page = 100;

  late final Api _api = context.app.session.api;
  Json? _data;
  Json _task = const {};
  List<Json>? _runs;
  Object? _error;
  Timer? _timer;
  bool _log = false;
  var _filter = _Filter.changes;
  String? _planId;
  int _shown = _page;
  final _unchecked = <int>{};
  final _open = <int>{};
  final _rows = <int, Json>{};
  final _openRuns = <int>{};

  bool get _scanning => (_data?['scan'] as Json?)?['running'] == true;
  bool get _running => _task['running'] == true;

  @override
  void initState() {
    super.initState();
    _load(first: true);
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_scanning || _running) _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool first = false}) async {
    try {
      final data = await _api.get<Json>('/rename');
      final tasks = (await _api.get<List<dynamic>>('/tasks')).cast<Json>();
      final runs = _log
          ? (await _api.get<List<dynamic>>('/rename/runs')).cast<Json>()
          : _runs;
      if (!mounted) return;
      final plan = data['plan'] as Json?;
      setState(() {
        _error = null;
        _data = data;
        _runs = runs;
        _task = tasks.firstWhere(
          (t) => t['id'] == 'rename',
          orElse: () => const {},
        );
        // Eine neue Vorschau: Haken und aufgeklappte Zeilen gelten nicht mehr
        if (plan?['id'] != _planId) {
          _planId = plan?['id'] as String?;
          _shown = _page;
          _unchecked.clear();
          _open.clear();
          _rows.clear();
        }
      });
      // Beim ersten Öffnen ohne Vorschau gleich suchen
      if (first && plan == null && !_scanning && !_running) await _scan();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// Ruft den Server und lädt danach neu; Fehler stehen unten am Bildschirm
  Future<void> _send(Future<void> Function() call) async {
    try {
      await call();
      await _load();
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
  }

  Future<void> _scan() => _send(() => _api.post<void>('/rename/scan'));

  Future<void> _toggle(int id) async {
    setState(() => _open.remove(id) ? null : _open.add(id));
    if (!_open.contains(id) || _rows.containsKey(id)) return;
    try {
      final rows = await _api.get<Json>('/rename/titles/$id');
      if (mounted) setState(() => _rows[id] = rows);
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
  }

  List<Json> get _items => [
    for (final item in ((_data?['plan'] as Json?)?['items'] as List?) ?? [])
      item as Json,
  ];

  /// Zweite Bestätigung (der Knopf „Umbenennen …“ war die erste), dann startet der Lauf
  Future<void> _start() async {
    final l = context.l;
    final skin = context.skin;
    final picked = _items
        .where((item) => !_unchecked.contains(item['id']))
        .toList();
    final plan = _data!['plan'] as Json;
    final skipped = (plan['skipped'] as List).length + _unchecked.length;
    final libraries = {
      for (final item in picked) '„${item['library']}“',
    }.join(', ');
    final files = picked.fold(0, (n, item) => n + (item['files'] as int));
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.renameStep2,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
                color: skin.muted,
              ),
            ),
            const SizedBox(height: 8),
            Text(l.renameConfirmTitle(picked.length)),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in [
                l.renameConfirmCounts(files, picked.length, libraries),
                if (skipped > 0) l.renameConfirmSkipped(skipped),
                l.renameConfirmLog,
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('• $line', style: TextStyle(color: skin.body)),
                ),
              const SizedBox(height: 8),
              _Note(l.renameConfirmOthers, warn: true),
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
            child: Text(l.renameConfirmGo(picked.length)),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    setState(() => _log = true);
    await _send(
      () => _api.post<void>('/rename/run', {
        'plan': _planId,
        'except': _unchecked.toList(),
      }),
    );
  }

  Future<void> _undo(Json run) async {
    final l = context.l;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.renameUndoConfirmTitle(run['open'] as int)),
        content: SizedBox(width: 480, child: Text(l.renameUndoConfirmText)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.renameUndoGo),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    await _send(() => _api.post<void>('/rename/runs/${run['id']}/undo'));
  }

  Future<void> _download(int run) async {
    try {
      final text = await _api.request<String>(
        'GET',
        '/rename/runs/$run/log',
        type: ResponseType.plain,
      );
      final path = await saveText('couchowl-umbenennen-$run.txt', text);
      if (mounted && path != null) say(context, context.l.renameSaved(path));
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    if (_data == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PanelTitle(l.renameTitle, l.renameIntro),
          if (_error case final error?)
            Text(errorText(context, error))
          else
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final phone = box.maxWidth < 700;
        return _log ? _logView(phone) : _preview(phone);
      },
    );
  }

  // ------------------------------------------------------------------ Vorschau

  Widget _preview(bool phone) {
    final l = context.l;
    final skin = context.skin;
    final plan = _data!['plan'] as Json?;
    final scan = _data!['scan'] as Json;
    final logButton = OutlinedButton(
      onPressed: () {
        setState(() => _log = true);
        _load();
      },
      child: Text(l.renameLog),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.renameTitle, l.renameIntro),
        if (!phone) ...[_patterns(), const SizedBox(height: 20)],
        if (_running)
          _runningCard()
        else if (_scanning)
          _Progress(
            (scan['total'] as int) > 0
                ? l.renameSearchingState(
                    scan['done'] as int,
                    scan['total'] as int,
                  )
                : l.renameSearching,
            scan['done'] as int,
            scan['total'] as int,
          )
        else if (plan == null) ...[
          if (scan['error'] case final String error)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(errorText(context, ApiException(error))),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(l.renameNoPlan, style: TextStyle(color: skin.muted)),
            ),
          Wrap(
            spacing: 10,
            children: [
              FilledButton(onPressed: _scan, child: Text(l.renameSearch)),
              logButton,
            ],
          ),
        ] else
          ..._planView(plan, phone, logButton),
      ],
    );
  }

  /// Die beiden Muster und die Regeln, wie im Entwurf über der Liste
  Widget _patterns() {
    final l = context.l;
    final skin = context.skin;
    Widget pattern(String title, String text) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Caption(title),
          const SizedBox(height: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontFamily: 'monospace',
              color: skin.body,
            ),
          ),
        ],
      ),
    );
    return SettingCard(
      children: [
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            pattern(l.renameFilterMovies.toUpperCase(), l.renamePatternMovies),
            const SizedBox(width: 28),
            pattern(l.renameFilterShows.toUpperCase(), l.renamePatternShows),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          l.renameRules,
          style: TextStyle(fontSize: 13, height: 1.5, color: skin.muted),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  List<Widget> _planView(Json plan, bool phone, Widget logButton) {
    final l = context.l;
    final skin = context.skin;
    final items = _items;
    final skipped = [for (final s in plan['skipped'] as List) s as Json];
    final unmatched = plan['unmatched'] as int;
    final visible = switch (_filter) {
      _Filter.changes => items,
      _Filter.movies => items.where((i) => i['kind'] == 'movie').toList(),
      _Filter.shows => items.where((i) => i['kind'] == 'show').toList(),
      _Filter.skipped => const <Json>[],
    };
    final checked = items.where((i) => !_unchecked.contains(i['id'])).length;
    return [
      Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: l.renameSummary(items.length, plan['files'] as int),
              style: TextStyle(fontWeight: FontWeight.w700, color: skin.text),
            ),
            if (skipped.isNotEmpty)
              TextSpan(
                text: ' · ${l.renameSkippedCount(skipped.length)}',
                style: TextStyle(color: skin.accent),
              ),
          ],
        ),
        style: TextStyle(fontSize: 15, color: skin.body),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final (filter, label) in [
            (_Filter.changes, l.renameFilterChanges),
            (_Filter.movies, l.renameFilterMovies),
            (_Filter.shows, l.renameFilterShows),
            (_Filter.skipped, l.renameFilterSkipped),
          ])
            ChoiceChip(
              label: Text(label),
              selected: _filter == filter,
              onSelected: (_) => setState(() {
                _filter = filter;
                _shown = _page;
              }),
            ),
          OutlinedButton(onPressed: _scan, child: Text(l.renameSearch)),
          logButton,
        ],
      ),
      const SizedBox(height: 16),
      if (_filter != _Filter.skipped) ...[
        if (items.isEmpty)
          Text(l.renameNothing, style: TextStyle(color: skin.muted))
        else if (visible.isNotEmpty)
          SettingCard(
            children: [
              for (final (at, item) in visible.take(_shown).indexed)
                _itemRow(item, phone, first: at == 0),
              if (visible.length > _shown)
                TextButton(
                  onPressed: () => setState(() => _shown += _page),
                  child: Text(
                    l.renameMore(
                      (visible.length - _shown).clamp(0, _page).toInt(),
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 16),
      ],
      if (_filter == _Filter.changes || _filter == _Filter.skipped)
        if (skipped.isNotEmpty || unmatched > 0) ...[
          _skippedCard(skipped, unmatched),
          const SizedBox(height: 16),
        ],
      if (items.isNotEmpty)
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            Text(
              l.renameChecked(checked, items.length),
              style: TextStyle(fontSize: 15, color: skin.muted),
            ),
            FilledButton(
              onPressed: checked == 0 ? null : _start,
              child: Text(l.renameStart),
            ),
          ],
        ),
    ];
  }

  Widget _itemRow(Json item, bool phone, {required bool first}) {
    final l = context.l;
    final skin = context.skin;
    final id = item['id'] as int;
    final parent = item['parent'] as String;
    final old = item['old'] as String;
    final name = item['new'] as String;
    final files = item['files'] as int;
    final show = item['kind'] == 'show';
    final sample = item['sample'] as Json?;
    final open = _open.contains(id);
    final tag = show ? l.renameTagShow(files) : l.renameTagMovie(files);
    final hints = [
      if (old != name) l.renameFormerly(old),
      if (parent.isNotEmpty)
        phone ? l.renameIn(parent) : l.renameCollectionStays,
      // Bei Serien und bei gleichem Ordnernamen zeigt ein Beispiel, was sich ändert
      if (sample != null && (show || old == name))
        '${sample['old']} → ${sample['new']}',
      if (phone) tag,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!first) Divider(height: 1, color: skin.line),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Checkbox(
                value: !_unchecked.contains(id),
                onChanged: (on) => setState(
                  () => on == true ? _unchecked.remove(id) : _unchecked.add(id),
                ),
                semanticLabel: l.renameCheck(name),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          if (parent.isNotEmpty && !phone)
                            TextSpan(text: '$parent/'),
                          TextSpan(
                            text: name,
                            style: parent.isNotEmpty && !phone
                                ? TextStyle(color: skin.accent)
                                : null,
                          ),
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (hints.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          hints.join(' · '),
                          style: TextStyle(fontSize: 13, color: skin.muted),
                        ),
                      ),
                  ],
                ),
              ),
              if (!phone) ...[const SizedBox(width: 12), _Tag(tag)],
              const SizedBox(width: 8),
              if (phone)
                IconButton(
                  tooltip: open ? l.renameCollapse : l.renameExpand,
                  onPressed: () => _toggle(id),
                  icon: Icon(open ? Icons.expand_more : Icons.chevron_right),
                )
              else
                OutlinedButton(
                  onPressed: () => _toggle(id),
                  child: Text(open ? l.renameCollapse : l.renameExpand),
                ),
            ],
          ),
        ),
        if (open) _detail(id, phone),
      ],
    );
  }

  Widget _detail(int id, bool phone) {
    final l = context.l;
    final skin = context.skin;
    final detail = _rows[id];
    if (detail == null) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: LinearProgressIndicator(minHeight: 2),
      );
    }
    final stay = (detail['stay'] as List).cast<String>();
    return Padding(
      padding: EdgeInsets.fromLTRB(phone ? 8 : 54, 0, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in (detail['rows'] as List).cast<Json>())
            _RenameRow(row['old'] as String, row['new'] as String, phone),
          if (stay.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l.renameStay(stay.join(', ')),
                style: TextStyle(fontSize: 13, color: skin.muted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _skippedCard(List<Json> skipped, int unmatched) {
    final l = context.l;
    final skin = context.skin;
    (String, String) text(Json s) {
      final title = s['title'] as String;
      final path = s['path'] as String;
      return switch (s['reason']) {
        'same_name' => (l.renameReasonSameName, l.renameSameName(title, path)),
        'playing' => (l.renameReasonPlaying, l.renamePlaying(title)),
        'no_year' => (l.renameReasonNoYear, l.renameNoYear(title)),
        'no_end' => (l.renameReasonNoEnd, l.renameNoEnd(title)),
        'bad_name' => (l.renameReasonBadName, l.renameBadName(title)),
        _ => (l.renameReasonStale, l.renameStale(path)),
      };
    }

    Widget line(String tag, Widget what, {bool warn = true}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Tag(tag, warn: warn),
          const SizedBox(width: 10),
          Expanded(child: what),
        ],
      ),
    );
    final style = TextStyle(fontSize: 14, color: skin.body);
    return SettingCard(
      children: [
        const SizedBox(height: 10),
        _Caption(l.renameSkippedTitle(skipped.length)),
        const SizedBox(height: 6),
        for (final s in skipped.take(_page))
          line(text(s).$1, Text(text(s).$2, style: style)),
        if (skipped.length > _page)
          Text(
            l.renameMoreEntries(skipped.length - _page),
            style: TextStyle(fontSize: 13, color: skin.muted),
          ),
        if (unmatched > 0)
          line(
            l.renameReasonUnmatched,
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${l.renameUnmatched(unmatched)} ', style: style),
                InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          const SettingsAreaPage(SettingsArea.review),
                    ),
                  ),
                  child: Text(
                    l.reviewTitle,
                    style: TextStyle(fontSize: 14, color: skin.accent),
                  ),
                ),
              ],
            ),
            warn: false,
          ),
        const SizedBox(height: 10),
      ],
    );
  }

  // ----------------------------------------------------------------- Protokoll

  Widget _runningCard() {
    final l = context.l;
    final done = _task['done'] as int? ?? 0;
    final total = _task['total'] as int? ?? 0;
    final current = _task['current'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Progress(
          [
            l.renameRunningState(done, total),
            if (current != null && current.isNotEmpty) current,
          ].join(' · '),
          done,
          total,
          title: l.renameRunning,
          hint: l.renameRunningHint,
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _logView(bool phone) {
    final l = context.l;
    final skin = context.skin;
    final runs = _runs;
    final report = _data!['report'] as Json?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: () => setState(() => _log = false),
          icon: const Icon(Icons.chevron_left, size: 20),
          label: Text(l.renameBack),
        ),
        const SizedBox(height: 4),
        PanelTitle(l.renameLog, l.renameLogIntro),
        if (_running) _runningCard(),
        if (report != null && !_running) ...[
          _report(report),
          const SizedBox(height: 16),
        ],
        if (runs == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (runs.isEmpty)
          Text(l.renameNoRuns, style: TextStyle(color: skin.muted))
        else
          SettingCard(
            children: [
              for (final (at, run) in runs.indexed)
                _runRow(run, phone, first: at == 0),
            ],
          ),
        const SizedBox(height: 16),
        _Note(l.renameLogNote),
      ],
    );
  }

  /// Ergebnis des letzten Zurücknehmens; was nicht ging, steht beim Namen
  Widget _report(Json report) {
    final l = context.l;
    final skin = context.skin;
    final skipped = (report['skipped'] as List).cast<String>();
    return SettingCard(
      children: [
        const SizedBox(height: 10),
        Text(
          l.renameUndoReport(report['undone'] as int),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        if (skipped.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            l.renameUndoSkipped(skipped.length),
            style: TextStyle(color: skin.body),
          ),
          for (final name in skipped)
            Text(name, style: TextStyle(fontSize: 13, color: skin.muted)),
        ],
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _runRow(Json run, bool phone, {required bool first}) {
    final l = context.l;
    final skin = context.skin;
    final id = run['id'] as int;
    final language = Localizations.localeOf(context).languageCode;
    final started = DateTime.fromMillisecondsSinceEpoch(
      (run['started_at'] as int) * 1000,
    );
    final when = language == 'de'
        ? DateFormat('dd.MM.yyyy, HH:mm').format(started)
        : DateFormat.yMd(language).add_Hm().format(started);
    final skipped = run['skipped'] as int;
    final open = _openRuns.contains(id);
    final rows = (run['rows'] as List).cast<Json>();
    final more = (run['entries'] as int) - rows.length;
    final state = run['undone_at'] != null
        ? l.renameUndone
        : run['finished_at'] == null && !_running
        ? l.renameAborted
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!first) Divider(height: 1, color: skin.line),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: when,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(
                      text: [
                        '',
                        l.renameRunLine(
                          run['titles'] as int,
                          run['files'] as int,
                          run['user'] as String,
                        ),
                        if (skipped > 0) l.renameSkippedCount(skipped),
                      ].join(' · '),
                      style: TextStyle(color: skin.muted),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (state != null) _Tag(state),
                  OutlinedButton(
                    onPressed: () => setState(
                      () => open ? _openRuns.remove(id) : _openRuns.add(id),
                    ),
                    child: Text(open ? l.renameCollapse : l.renameExpand),
                  ),
                  if ((run['open'] as int) > 0 && !_running)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: skin.accent,
                        side: BorderSide(color: skin.accent),
                      ),
                      onPressed: () => _undo(run),
                      child: Text(l.renameUndo),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final row in rows)
                  _RenameRow(row['old'] as String, row['new'] as String, phone),
                const SizedBox(height: 6),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    if (more > 0)
                      Text(
                        l.renameMoreEntries(more),
                        style: TextStyle(fontSize: 13, color: skin.muted),
                      ),
                    TextButton(
                      onPressed: () => _download(id),
                      child: Text(l.renameDownload),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Eine Zeile alt → neu; schmal untereinander
class _RenameRow extends StatelessWidget {
  const _RenameRow(this.old, this.name, this.phone);

  final String old;
  final String name;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final before = Text(
      old,
      style: TextStyle(
        fontSize: 14,
        color: skin.muted,
        decoration: TextDecoration.lineThrough,
        decorationColor: skin.muted,
      ),
    );
    final after = Text(name, style: TextStyle(fontSize: 14, color: skin.text));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: skin.line)),
      ),
      child: phone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [before, const SizedBox(height: 2), after],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: before),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text('→', style: TextStyle(color: skin.accent)),
                ),
                Expanded(child: after),
              ],
            ),
    );
  }
}

/// Fortschritt der Suche oder eines Laufs
class _Progress extends StatelessWidget {
  const _Progress(this.state, this.done, this.total, {this.title, this.hint});

  final String state;
  final int done;
  final int total;
  final String? title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return SettingCard(
      children: [
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            children: [
              if (title case final title?)
                TextSpan(
                  text: '$title  ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: skin.text,
                  ),
                ),
              TextSpan(text: state),
            ],
          ),
          style: TextStyle(fontSize: 15, color: skin.muted),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            minHeight: 8,
            value: total > 0 ? done / total : null,
            color: skin.fill,
            backgroundColor: skin.line,
          ),
        ),
        if (hint case final hint?) ...[
          const SizedBox(height: 10),
          Text(hint, style: TextStyle(fontSize: 13, color: skin.muted)),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Kleine Überschrift in Großbuchstaben
class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.6,
      color: context.skin.muted,
    ),
  );
}

/// Schild wie „Film · 4 Dateien“ oder „Gleicher Name“
class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.warn = false});

  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: ShapeDecoration(
        color: (warn ? skin.accent : skin.text).withValues(
          alpha: warn ? .16 : .08,
        ),
        shape: const StadiumBorder(),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: warn ? skin.accent : skin.body,
        ),
      ),
    );
  }
}

/// Hinweis im Kasten
class _Note extends StatelessWidget {
  const _Note(this.text, {this.warn = false});

  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: (warn ? skin.accent : skin.text).withValues(
          alpha: warn ? .14 : .05,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          height: 1.5,
          color: warn ? skin.text : skin.muted,
        ),
      ),
    );
  }
}
