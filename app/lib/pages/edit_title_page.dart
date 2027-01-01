import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import 'edit_title_parts.dart';

/// Öffnet „Metadaten bearbeiten“. `true`: Es wurde gespeichert, auch nur in der
/// Bildauswahl, gleich wie der Dialog danach geschlossen wird.
Future<bool> openEditTitle(BuildContext context, TitleDetail title) async {
  var pictures = false;
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => EditTitleDialog(title, onPictures: () => pictures = true),
  );
  return (saved ?? false) || pictures;
}

/// Angaben eines Titels von Hand ändern. Jedes Feld hat ein Schloss: Ist es zu, ändert
/// ein Abgleich das Feld nicht mehr. Was hier geändert wird, schließt sein Schloss selbst.
class EditTitleDialog extends StatefulWidget {
  const EditTitleDialog(this.title, {super.key, this.onPictures});

  final TitleDetail title;

  /// In der Bildauswahl wurde gespeichert
  final VoidCallback? onPictures;

  @override
  State<EditTitleDialog> createState() => _EditTitleDialogState();
}

class _EditTitleDialogState extends State<EditTitleDialog> {
  late final TitleDetail _t = widget.title;
  late final _fields = <String, TextEditingController>{
    'title': TextEditingController(text: _t.title),
    'original_title': TextEditingController(text: _t.originalTitle ?? ''),
    'sort_title': TextEditingController(text: _t.sortTitle ?? ''),
    'year': TextEditingController(text: _t.year?.toString() ?? ''),
    'tagline': TextEditingController(text: _t.tagline ?? ''),
    'plot': TextEditingController(text: _t.plot ?? ''),
    'genres': TextEditingController(text: _t.genres.join(', ')),
    'studios': TextEditingController(text: _t.studios.join(', ')),
    'runtime_min': TextEditingController(text: _t.runtimeMin?.toString() ?? ''),
    'premiered': TextEditingController(
      text: shownDate(_t.premiered, german: germanApp(context)),
    ),
    'trailer': TextEditingController(text: _t.trailer ?? ''),
    'tmdb_id': TextEditingController(text: _t.tmdbId ?? ''),
    'imdb_id': TextEditingController(text: _t.imdbId ?? ''),
    'tvdb_id': TextEditingController(text: _t.tvdbId ?? ''),
  };

  /// Stand beim Öffnen: Nur was davon abweicht, geht an den Server. Gleich festgehalten,
  /// nicht erst beim Speichern.
  late final Map<String, String> _initial;

  @override
  void initState() {
    super.initState();
    _initial = {for (final e in _fields.entries) e.key: e.value.text};
  }

  /// Was der Abschnitt „Aus dem Abgleich“ zeigt; nach der Bildauswahl neu geladen
  late TitleDetail _shown = _t;

  Future<void> _pictures(bool saved) async {
    if (!saved) return;
    widget.onPictures?.call();
    try {
      final fresh = await context.app.session.api
          .get<Json>('/titles/${_t.id}')
          .then(TitleDetail.fromJson);
      if (mounted) setState(() => _shown = fresh);
    } on Object {
      // Ohne Antwort bleibt die alte Vorschau; gespeichert ist die Auswahl trotzdem
    }
  }

  late int? _age = _t.age;
  late final Set<String> _locked = {..._t.locked};
  bool _busy = false;
  Object? _error;

  static const _numbers = {'year', 'runtime_min'};
  static const _lists = {'genres', 'studios'};

  /// Diese Felder haben kein Schloss: Die Nummern sind der Abgleich selbst
  static const _noLock = {'tmdb_id', 'imdb_id', 'tvdb_id'};

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final body = <String, Object?>{};
    final locked = {..._locked};
    for (final e in _fields.entries) {
      if (e.value.text.trim() == _initial[e.key]!.trim()) continue;
      final text = e.key == 'premiered'
          ? serverDate(e.value.text)
          : e.value.text.trim();
      body[e.key] = _lists.contains(e.key)
          ? [
              for (final part in text.split(','))
                if (part.trim().isNotEmpty) part.trim(),
            ]
          : _numbers.contains(e.key)
          ? (text.isEmpty ? null : int.tryParse(text) ?? -1)
          : (text.isEmpty ? null : text);
      if (!_noLock.contains(e.key)) locked.add(e.key);
    }
    if (_age != _t.age) {
      body['age'] = _age;
      locked.add('age');
    }
    body['locked'] = locked.toList();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final done = await context.app.session.api.patch<Json>(
        '/titles/${_t.id}',
        body,
      );
      if (!mounted) return;
      if (done['file_written'] == false) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l.fileNotWritable)));
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  Widget _lock(String field) {
    final l = context.l;
    final on = _locked.contains(field);
    return IconButton(
      tooltip: on ? l.lockOpen : l.lockClose,
      isSelected: on,
      onPressed: () =>
          setState(() => on ? _locked.remove(field) : _locked.add(field)),
      icon: Icon(on ? Icons.lock : Icons.lock_open, size: 18),
    );
  }

  Widget _field(String field, String label, {int lines = 1, String? hint}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: _fields[field],
          maxLines: lines,
          keyboardType: _numbers.contains(field) ? TextInputType.number : null,
          decoration: InputDecoration(
            labelText: label,
            helperText: hint,
            border: const OutlineInputBorder(),
            suffixIcon: _noLock.contains(field) ? null : _lock(field),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return AlertDialog(
      backgroundColor: skin.panel,
      title: Text(l.editMetadata),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l.editLockHint,
                style: TextStyle(fontSize: 13, color: skin.muted),
              ),
              const SizedBox(height: 16),
              _field('title', l.fieldTitle),
              _field('original_title', l.fieldOriginalTitle),
              _field(
                'sort_title',
                l.fieldSortTitle,
                hint: l.fieldSortTitleHint,
              ),
              _field('year', l.fieldYear),
              _field('tagline', l.fieldTagline),
              _field('plot', l.fieldPlot, lines: 5),
              _field('genres', l.filterGenre, hint: l.editCommaHint),
              _field('studios', l.studio, hint: l.editCommaHint),
              _field('runtime_min', l.fieldRuntimeMinutes),
              _field('premiered', l.fieldPremiered, hint: l.editDateHint),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: _age,
                        decoration: InputDecoration(
                          labelText: l.fieldAge,
                          border: const OutlineInputBorder(),
                        ),
                        items: [
                          DropdownMenuItem(child: Text(l.unknownValue)),
                          for (final age in const [0, 6, 12, 16, 18])
                            DropdownMenuItem(
                              value: age,
                              child: Text(l.ageRating(age)),
                            ),
                        ],
                        onChanged: (v) => setState(() => _age = v),
                      ),
                    ),
                    _lock('age'),
                  ],
                ),
              ),
              _field('trailer', l.trailer, hint: l.editTrailerHint),
              _field('tmdb_id', 'TMDB'),
              _field('imdb_id', 'IMDb'),
              _field('tvdb_id', 'TheTVDB'),
              EditFromMatch(_shown, lock: _lock, onPictures: _pictures),
              if (_error case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    errorText(context, error),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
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
