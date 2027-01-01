import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/setting_parts.dart';
import 'auto_match_page.dart';

/// „Bibliothek anlegen“ mit allem aus „Bibliothek bearbeiten“: auf iPad und im Browser
/// als großes Fenster (BA-1, BA-2), auf dem Handy als ganze Seite (BA-3). Liefert `true`,
/// wenn die Bibliothek angelegt ist; das Einlesen läuft dann schon mit diesen Einstellungen.
Future<bool?> openLibraryCreate(BuildContext context) {
  if (Layout.of(context) == Layout.phone) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const Scaffold(
          body: GlowBackground(
            child: SafeArea(child: _LibraryCreate(phone: true)),
          ),
        ),
      ),
    );
  }
  return showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: context.skin.panel,
      insetPadding: const EdgeInsets.all(40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 760),
        child: const _LibraryCreate(phone: false),
      ),
    ),
  );
}

class _LibraryCreate extends StatefulWidget {
  const _LibraryCreate({required this.phone});

  final bool phone;

  @override
  State<_LibraryCreate> createState() => _LibraryCreateState();
}

class _LibraryCreateState extends State<_LibraryCreate> {
  final _name = TextEditingController();
  String _kind = 'movies';
  List<String>? _folders;
  String? _folder;
  bool _poster = true;

  /// Stand des Reiters „Automatischer Abgleich“; bis er geladen ist, gelten die Vorgaben
  Json? _autoMatch;
  bool _auto = false;
  String? _error;
  bool _busy = false;

  bool get _music => _kind == 'music';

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
        // Musik hat keine Titelseite
        if (!_music) 'show_poster': _poster,
        'auto_match': ?_autoMatch,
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
    final phone = widget.phone;
    final folders = _folders;
    final general = Column(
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
            onSelectionChanged: (v) => setState(() {
              final wasMusic = _music;
              _kind = v.first;
              // Musik hat eigene Einstellungen; die Vorgaben kommen neu vom Server
              if (wasMusic != _music) _autoMatch = null;
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: l.libraryName,
              hintText: _folder,
            ),
          ),
          if (!_music) ...[
            const SizedBox(height: 20),
            SettingCard(
              title: l.libraryDisplay,
              children: [
                SettingLine(
                  l.libraryShowPoster,
                  l.libraryShowPosterHint,
                  last: true,
                  control: SettingSwitch(
                    on: _poster,
                    label: l.libraryShowPoster,
                    onTap: () => setState(() => _poster = !_poster),
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
    // Beide Reiter bleiben aufgebaut: Der Stand des Abgleichs geht beim Wechseln nicht verloren
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Visibility(visible: !_auto, maintainState: true, child: general),
        Visibility(
          visible: _auto,
          maintainState: true,
          child: AutoMatchSettings.draft(
            key: ValueKey(_music),
            music: _music,
            onDraft: (s) => _autoMatch = s,
          ),
        ),
      ],
    );
    final button = FilledButton(
      onPressed: _busy || _folder == null ? null : _create,
      child: Text(l.libraryCreateAndScan),
    );
    return Column(
      // Das Fenster wächst mit dem Inhalt; die Seite auf dem Handy hat den Knopf unten
      mainAxisSize: phone ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(phone ? 12 : 28, phone ? 8 : 24, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (phone)
                TextButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: TextButton.styleFrom(foregroundColor: skin.muted),
                  icon: const Icon(Icons.chevron_left, size: 20),
                  label: Text(l.back),
                ),
              Padding(
                padding: EdgeInsets.only(left: phone ? 8 : 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.libraryAdd,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      phone ? l.libraryCreateHintShort : l.libraryCreateHint,
                      style: TextStyle(fontSize: 14, color: skin.muted),
                    ),
                    const SizedBox(height: 16),
                    LibraryTabs(
                      auto: _auto,
                      onAuto: (auto) => setState(() => _auto = auto),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Flexible(
          fit: phone ? FlexFit.tight : FlexFit.loose,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              phone ? 20 : 28,
              20,
              phone ? 20 : 28,
              16,
            ),
            child: body,
          ),
        ),
        if (_error case final error?)
          Padding(
            padding: EdgeInsets.fromLTRB(phone ? 20 : 28, 0, 28, 8),
            child: Text(error, style: const TextStyle(color: Skin.danger)),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(phone ? 20 : 28, 4, phone ? 20 : 28, 20),
          child: phone
              ? button
              : Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(l.cancel),
                    ),
                    const SizedBox(width: 8),
                    button,
                  ],
                ),
        ),
      ],
    );
  }
}
