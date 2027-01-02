import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'download_parts.dart' show sizeText;
import 'settings_panels.dart' show say;

const _warn = Color(0xFFE5A23C);

/// Dateinamen als kleine Kästchen
Widget _names(BuildContext context, List<String> names) => Wrap(
  spacing: 6,
  runSpacing: 6,
  children: [
    for (final name in names)
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: context.skin.text.withValues(alpha: .06),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          name,
          style: TextStyle(
            fontSize: 12,
            fontFamily: 'monospace',
            color: context.skin.body,
          ),
        ),
      ),
  ],
);

/// Schalter „Bilder in den Medienordnern speichern“ nach dem Entwurf. Einschalten fragt
/// mit den Zahlen der Vorschau nach und startet dann die Aufgabe.
class MediaImagesCard extends StatefulWidget {
  const MediaImagesCard({super.key});

  @override
  State<MediaImagesCard> createState() => _MediaImagesCardState();
}

class _MediaImagesCardState extends State<MediaImagesCard> {
  static const _path = '/settings/media-images';
  late final Api _api = context.app.session.api;
  bool? _on;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _api.get<Json>(_path).then((v) {
      if (mounted) setState(() => _on = v['enabled'] == true);
    }, onError: (Object _) {});
  }

  Future<void> _set(bool on) async {
    setState(() => _busy = true);
    try {
      if (on) {
        final counts = await _api.get<Json>('$_path/preview');
        if (!mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (_) => _ConfirmOn(counts),
        );
        if (ok != true) {
          if (mounted) setState(() => _busy = false);
          return;
        }
      }
      final saved = await _api.put<Json>(_path, {'enabled': on});
      if (mounted) {
        setState(() => _on = saved['enabled'] == true);
        if (on) say(context, context.l.taskStarted);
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
    final small = TextStyle(fontSize: 12, color: skin.muted);
    return SettingCard(
      title: l.settingsImages,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Text(
                      l.mediaImagesTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      l.mediaImagesHint,
                      style: TextStyle(fontSize: 13, color: skin.muted),
                    ),
                    Row(
                      spacing: 6,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: _warn,
                        ),
                        Flexible(
                          child: Text(
                            l.mediaImagesWarning,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _warn,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(l.mediaImagesFilms, style: small),
                    _names(context, const [
                      'poster.jpg',
                      'fanart.jpg',
                      'logo.png',
                      'season01-poster.jpg',
                      'season-specials-poster.jpg',
                      'Folge-thumb.jpg',
                    ]),
                    Text(l.mediaImagesMusic, style: small),
                    _names(context, [
                      l.mediaImagesAlbumFolder,
                      l.mediaImagesArtistFolder,
                    ]),
                    Text(l.mediaImagesRemoved, style: small),
                    _names(context, [
                      'folder.jpg',
                      'cover.jpg',
                      'backdrop.jpg',
                      'clearlogo.png',
                      l.mediaImagesSeasonFolder,
                      'front.jpg',
                    ]),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Switch(
                value: _on ?? false,
                onChanged: _on == null || _busy ? null : _set,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Rückfrage vor dem Einschalten mit den Zahlen der Vorschau
class _ConfirmOn extends StatelessWidget {
  const _ConfirmOn(this.counts);

  final Json counts;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    Widget line(String label, Object? value, {bool warn = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            '${value ?? 0}',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: warn ? _warn : null,
            ),
          ),
        ],
      ),
    );
    return AlertDialog(
      title: Text(l.mediaImagesConfirmTitle),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.mediaImagesConfirmText),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: skin.text.withValues(alpha: .05),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  line(l.mediaImagesWrite, counts['write']),
                  line(l.mediaImagesOverwrite, counts['overwrite'], warn: true),
                  line(l.mediaImagesDelete, counts['delete'], warn: true),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l.mediaImagesIrreversible,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _warn,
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
          child: Text(l.mediaImagesOn),
        ),
      ],
    );
  }
}

/// „Bibliothek aufräumen“ nach dem Entwurf: Vorschau nach Art, nichts vorab angehakt,
/// zwei Bestätigungen, danach das Ergebnis.
class CleanupPanel extends StatefulWidget {
  const CleanupPanel({super.key});

  @override
  State<CleanupPanel> createState() => _CleanupPanelState();
}

class _CleanupPanelState extends State<CleanupPanel> {
  static const _path = '/maintenance/cleanup';
  late final Api _api = context.app.session.api;
  late Future<List<Json>> _kinds = _load();
  final _checked = <String>{};
  final _open = <String>{};
  Json? _result;
  bool _busy = false;

  /// Stand des Löschens, solange es läuft: erledigt und gesamt
  (int, int)? _progress;

  @override
  void initState() {
    super.initState();
    // Läuft das Löschen noch (Seite neu geöffnet), zeigt sie seinen Fortschritt
    unawaited(_follow(onlyIfRunning: true));
  }

  Future<List<Json>> _load() async =>
      (await _api.get<List<dynamic>>(_path)).cast<Json>();

  /// Fragt jede Sekunde nach dem Stand der Aufgabe, bis sie fertig ist; dann das Ergebnis
  Future<void> _follow({bool onlyIfRunning = false}) async {
    try {
      while (mounted) {
        final tasks = (await _api.get<List<dynamic>>('/tasks')).cast<Json>();
        final task = tasks.firstWhere(
          (t) => t['id'] == 'cleanup',
          orElse: () => const {},
        );
        if (!mounted) return;
        if (task['running'] == true) {
          onlyIfRunning = false;
          setState(() {
            _busy = true;
            _progress = (task['done'] as int? ?? 0, task['total'] as int? ?? 0);
          });
          await Future<void>.delayed(const Duration(seconds: 1));
          continue;
        }
        if (onlyIfRunning) return;
        final error = task['error'] as String?;
        final result = error == null
            ? await _api.get<Json?>('$_path/result')
            : null;
        if (!mounted) return;
        if (error != null)
          say(context, errorText(context, ApiException(error)));
        setState(() {
          _result = result;
          _busy = false;
          _progress = null;
        });
        _reload();
        return;
      }
    } on ApiException catch (e) {
      if (mounted) {
        say(context, errorText(context, e));
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  String _reason(String reason) {
    final l = context.l;
    return switch (reason) {
      'no_permission' => l.cleanupReasonPermission,
      'read_only' => l.cleanupReasonReadOnly,
      'gone' => l.cleanupReasonGone,
      _ => l.cleanupReasonOther,
    };
  }

  void _reload() => setState(() {
    _checked.clear();
    _open.clear();
    _kinds = _load();
  });

  String _label(String id) {
    final l = context.l;
    return switch (id) {
      'text' => l.cleanupKindText,
      'web' => l.cleanupKindWeb,
      'checksums' => l.cleanupKindChecksums,
      'programs' => l.cleanupKindPrograms,
      'system' => l.cleanupKindSystem,
      'samples' => l.cleanupKindSamples,
      _ => l.cleanupKindImages,
    };
  }

  Future<void> _delete(List<Json> kinds) async {
    final l = context.l;
    final picked = kinds.where((k) => _checked.contains(k['id'])).toList();
    final count = picked.fold(0, (n, k) => n + (k['count'] as int));
    final size = sizeText(picked.fold(0, (n, k) => n + (k['bytes'] as int)));
    final first = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.cleanupConfirmTitle(count, size)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.cleanupStep(1),
              style: TextStyle(fontSize: 12, color: context.skin.muted),
            ),
            const SizedBox(height: 8),
            for (final k in picked)
              Text(
                '• ${_label(k['id'] as String)}: ${l.cleanupFiles(k['count'] as int)}',
              ),
          ],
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
    if (first != true || !mounted) return;
    final second = await showDialog<bool>(
      context: context,
      builder: (_) => _TypeToConfirm(count),
    );
    if (second != true || !mounted) return;
    setState(() {
      _busy = true;
      _result = null;
      _progress = (0, count);
    });
    try {
      // Das Löschen läuft als Aufgabe im Server; die Seite folgt ihrem Fortschritt
      await _api.post<void>(_path, {
        'kinds': _checked.toList(),
        // Das Wort prüft auch der Server; getippt wird es in der Sprache der App
        'confirm': 'LÖSCHEN',
      });
      await _follow();
    } on ApiException catch (e) {
      if (mounted) {
        say(context, errorText(context, e));
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.cleanupTitle, l.cleanupIntro),
        OutlinedButton(
          onPressed: _busy ? null : _reload,
          child: Text(l.cleanupSearch),
        ),
        if (_progress case (final done, final total)) ...[
          const SizedBox(height: 14),
          _Progress(done: done, total: total),
        ],
        if (_result case final result?) ...[
          const SizedBox(height: 14),
          Text(
            l.cleanupResult(
              result['deleted'] as int,
              sizeText(result['bytes'] as int),
            ),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if ((result['failed_count'] as int) > 0) ...[
            Text(l.cleanupFailed(result['failed_count'] as int)),
            for (final file in (result['failed'] as List).cast<Json>())
              Text(
                '${file['path']} · ${_reason(file['reason'] as String)}',
                style: TextStyle(fontSize: 12, color: skin.muted),
              ),
          ],
        ],
        const SizedBox(height: 18),
        FutureBuilder(
          future: _kinds,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(errorText(context, snapshot.error!));
            }
            final kinds = snapshot.data;
            if (kinds == null) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final found = kinds.where((k) => (k['count'] as int) > 0).toList();
            if (found.isEmpty) {
              return Text(
                l.cleanupNothing,
                style: TextStyle(color: skin.muted),
              );
            }
            final picked = found.where((k) => _checked.contains(k['id']));
            final count = picked.fold(0, (n, k) => n + (k['count'] as int));
            final bytes = picked.fold(0, (n, k) => n + (k['bytes'] as int));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SettingCard(children: [for (final k in found) _kindRow(k)]),
                const SizedBox(height: 10),
                Text(
                  l.cleanupNotListed,
                  style: TextStyle(fontSize: 12, color: skin.muted),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton(
                      onPressed: _busy || count == 0
                          ? null
                          : () => _delete(found),
                      child: Text(l.cleanupDelete(count, sizeText(bytes))),
                    ),
                    Text(
                      l.cleanupChecked(_checked.length),
                      style: TextStyle(fontSize: 13, color: skin.muted),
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

  Widget _kindRow(Json k) {
    final l = context.l;
    final skin = context.skin;
    final id = k['id'] as String;
    final count = k['count'] as int;
    final files = (k['files'] as List).cast<String>();
    final open = _open.contains(id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Checkbox(
              value: _checked.contains(id),
              onChanged: _busy
                  ? null
                  : (v) => setState(
                      () => v == true ? _checked.add(id) : _checked.remove(id),
                    ),
              semanticLabel: _label(id),
            ),
            Expanded(
              child: Text(
                _label(id),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Text(l.cleanupFiles(count), style: TextStyle(color: skin.body)),
            const SizedBox(width: 16),
            SizedBox(
              width: 80,
              child: Text(
                sizeText(k['bytes'] as int),
                textAlign: TextAlign.right,
                style: TextStyle(color: skin.muted),
              ),
            ),
            IconButton(
              tooltip: _label(id),
              onPressed: () =>
                  setState(() => open ? _open.remove(id) : _open.add(id)),
              icon: Icon(open ? Icons.expand_more : Icons.chevron_right),
            ),
          ],
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(48, 0, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final file in files)
                  SelectableText(
                    file,
                    style: TextStyle(
                      fontSize: 12,
                      fontFamily: 'monospace',
                      color: skin.muted,
                    ),
                  ),
                if (count > files.length)
                  Text(
                    l.cleanupMore(count - files.length),
                    style: TextStyle(fontSize: 12, color: skin.muted),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Zweite Bestätigung: Erst das eingetippte Wort gibt den Knopf frei
/// Kreis mit Prozent und „1.234 von 15.736 Dateien“, während das Löschen läuft
class _Progress extends StatelessWidget {
  const _Progress({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final share = total > 0 ? done / total : null;
    return Row(
      children: [
        SizedBox.square(
          dimension: 56,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: share,
                strokeWidth: 5,
                color: skin.fill,
                backgroundColor: skin.text.withValues(alpha: .08),
              ),
              Center(
                child: Text(
                  share == null ? '' : '${(share * 100).floor()} %',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            context.l.cleanupRunning(done, total),
            style: TextStyle(color: skin.body),
          ),
        ),
      ],
    );
  }
}

class _TypeToConfirm extends StatefulWidget {
  const _TypeToConfirm(this.count);

  final int count;

  @override
  State<_TypeToConfirm> createState() => _TypeToConfirmState();
}

class _TypeToConfirmState extends State<_TypeToConfirm> {
  final _word = TextEditingController();

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final ready = _word.text.trim() == l.cleanupWord;
    return AlertDialog(
      title: Text(l.cleanupConfirmFinal(widget.count)),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.cleanupStep(2),
              style: TextStyle(fontSize: 12, color: context.skin.muted),
            ),
            const SizedBox(height: 8),
            Text(l.cleanupConfirmType(l.cleanupWord)),
            const SizedBox(height: 14),
            TextField(
              controller: _word,
              autofocus: true,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(border: OutlineInputBorder()),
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
          style: FilledButton.styleFrom(backgroundColor: Skin.danger),
          onPressed: ready ? () => Navigator.of(context).pop(true) : null,
          child: Text(l.cleanupFinal),
        ),
      ],
    );
  }
}
