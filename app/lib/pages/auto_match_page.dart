import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'settings_panels.dart' show say;

/// Öffnet „Bibliothek bearbeiten“ mit den Reitern „Allgemein“ und „Automatischer Abgleich“.
Future<void> openLibraryEdit(BuildContext context, Library library) =>
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => LibraryEditPage(library)));

class LibraryEditPage extends StatefulWidget {
  const LibraryEditPage(this.library, {super.key});

  final Library library;

  @override
  State<LibraryEditPage> createState() => _LibraryEditPageState();
}

class _LibraryEditPageState extends State<LibraryEditPage> {
  bool _auto = true;
  late bool _poster = widget.library.showPoster;

  Future<void> _setPoster(bool on) async {
    setState(() => _poster = on);
    try {
      await context.app.session.api.put<void>(
        '/libraries/${widget.library.id}',
        {'show_poster': on},
      );
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _poster = !on);
      say(context, errorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final library = widget.library;
    final under = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 32 + under),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: TextButton.styleFrom(foregroundColor: skin.muted),
                      icon: const Icon(Icons.chevron_left, size: 20),
                      label: Text(l.back),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l.libraryEditTitle(library.name),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    LibraryTabs(
                      auto: _auto,
                      onAuto: (auto) => setState(() => _auto = auto),
                    ),
                    const SizedBox(height: 20),
                    if (_auto)
                      AutoMatchSettings(library)
                    else
                      SettingCard(
                        children: [
                          SettingLine(
                            l.libraryName,
                            library.name,
                            control: const SizedBox.shrink(),
                          ),
                          SettingLine(l.libraryKind, switch (library.kind) {
                            'shows' => l.kindShows,
                            'music' => l.kindMusic,
                            _ => l.kindMovies,
                          }, control: const SizedBox.shrink()),
                          SettingLine(
                            l.libraryFolder,
                            library.path,
                            control: const SizedBox.shrink(),
                            last: library.kind == 'music',
                          ),
                          if (library.kind != 'music')
                            SettingLine(
                              l.libraryShowPoster,
                              l.libraryShowPosterHint,
                              last: true,
                              control: SettingSwitch(
                                on: _poster,
                                label: l.libraryShowPoster,
                                onTap: () => _setPoster(!_poster),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reiter „Allgemein“ und „Automatischer Abgleich“ einer Bibliothek: beim Bearbeiten und
/// beim Anlegen.
class LibraryTabs extends StatelessWidget {
  const LibraryTabs({super.key, required this.auto, required this.onAuto});

  final bool auto;
  final ValueChanged<bool> onAuto;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    Widget tab(bool value, String label) {
      final on = auto == value;
      return GestureDetector(
        onTap: () => onAuto(value),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: on ? skin.fill : Colors.transparent,
            shape: const StadiumBorder(),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: on ? skin.onFill : skin.body,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: skin.text.withValues(alpha: .05),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [tab(false, l.libraryGeneral), tab(true, l.autoMatchTab)],
      ),
    );
  }
}

/// Felder, die sich bei Filmen und Serien übernehmen lassen, in der Reihenfolge der
/// Einstellungen
const _fields = [
  'plot',
  'cast',
  'genres',
  'age',
  'ratings',
  'cover',
  'backdrop',
  'logo',
  'trailer',
  'seasons',
  'episode_names',
  'episode_plots',
  'episode_images',
  'more',
  'title',
];

/// Dasselbe für Alben
const _musicFields = ['cover', 'year', 'genre', 'label', 'artist_info'];

/// Einstellungen des automatischen Abgleichs einer Bibliothek. Jede Änderung speichert
/// sofort.
class AutoMatchSettings extends StatefulWidget {
  const AutoMatchSettings(Library this.library, {super.key})
    : onDraft = null,
      music = false;

  /// Für eine Bibliothek, die es noch nicht gibt: beginnt mit den Vorgaben des Servers
  /// (bei [music] denen für Musik), speichert nichts und meldet jeden Stand an [onDraft].
  const AutoMatchSettings.draft({
    super.key,
    required ValueChanged<Json> this.onDraft,
    this.music = false,
  }) : library = null;

  final Library? library;
  final ValueChanged<Json>? onDraft;
  final bool music;

  @override
  State<AutoMatchSettings> createState() => _AutoMatchSettingsState();
}

class _AutoMatchSettingsState extends State<AutoMatchSettings> {
  Json? _s;
  String? _error;
  bool _info = true;

  /// Musik-Bibliotheken haben eigene Quellen, Felder und Punkte
  bool get _music => widget.music || widget.library?.kind == 'music';

  String? get _path => switch (widget.library) {
    final library? => '/libraries/${library.id}/auto-match',
    null => null,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await context.app.session.api.get<Json>(
        _path ?? '/auto-match/defaults',
        {if (_path == null && _music) 'kind': 'music'},
      );
      if (!mounted) return;
      setState(() => _s = s);
      widget.onDraft?.call(s);
    } on Object catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    }
  }

  Future<void> _set(String key, Object value) async {
    final old = _s!;
    final next = {...old, key: value};
    setState(() {
      _s = next;
      _error = null;
    });
    final path = _path;
    if (path == null) {
      widget.onDraft!(next);
      return;
    }
    try {
      await context.app.session.api.put<Json>(path, next);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _s = old;
          _error = errorText(context, e);
        });
      }
    }
  }

  String _fieldName(String field) {
    final l = context.l;
    return switch (field) {
      'plot' => l.fieldPlot,
      'cast' => l.autoFieldCast,
      'genres' => l.fieldGenres,
      'age' => l.fieldAge,
      'ratings' => l.fieldRatings,
      'cover' => l.fieldCover,
      'backdrop' => l.fieldBackdrop,
      'logo' => l.fieldLogo,
      'trailer' => l.trailer,
      'year' => l.albumFieldYear,
      'genre' => l.albumFieldGenre,
      'label' => l.albumFieldLabel,
      'artist_info' => l.autoFieldArtistInfo,
      'seasons' => l.autoFieldSeasons,
      'episode_names' => l.autoFieldEpisodeNames,
      'episode_plots' => l.autoFieldEpisodePlots,
      'episode_images' => l.autoFieldEpisodeImages,
      'more' => l.autoFieldMore,
      _ => l.fieldTitle,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final s = _s;
    if (s == null) {
      return _error == null
          ? const Center(child: CircularProgressIndicator())
          : Text(_error!, style: const TextStyle(color: Skin.danger));
    }
    bool on(String key) => s[key] == true;
    Widget toggle(String key, String title, String hint, {bool last = false}) =>
        SettingLine(
          title,
          hint,
          last: last,
          control: SettingSwitch(
            label: title,
            on: on(key),
            onTap: () => _set(key, !on(key)),
          ),
        );
    final min = (s['min_score'] as num).toInt();
    final lead = (s['lead'] as num).toInt();
    final fields = (s['fields'] as List).cast<String>().toSet();
    final music = _music;
    final all = music ? _musicFields : _fields;
    String? fieldHint(String field) => switch (field) {
      'title' => l.autoTitleHint,
      'more' => l.autoMoreHint,
      'artist_info' => l.autoFieldArtistInfoHint,
      _ => null,
    };
    Widget slider(String key, int value, int max, String label) => SizedBox(
      width: 300,
      child: Row(
        children: [
          Expanded(
            child: Slider(
              value: value.toDouble(),
              min: key == 'min_score' ? 50 : 0,
              max: max.toDouble(),
              divisions: 10,
              onChanged: (v) => setState(() => _s = {...s, key: v.round()}),
              onChangeEnd: (v) => _set(key, v.round()),
            ),
          ),
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: const TextStyle(color: Skin.danger)),
          ),
        SettingCard(
          title: l.autoSectionAuto,
          children: [
            toggle(
              'enabled',
              l.autoEnabled,
              music ? l.autoEnabledHintMusic : l.autoEnabledHint,
            ),
            toggle(
              'by_id',
              music ? l.autoByIdMusic : l.autoById,
              l.autoByIdHint,
            ),
            toggle(
              'search',
              music ? l.autoSearchMusic : l.autoSearch,
              music ? l.autoSearchHintMusic : l.autoSearchHint,
              last: true,
            ),
          ],
        ),
        const SizedBox(height: 16),
        SettingCard(
          title: l.autoSectionSources,
          children: music
              ? [
                  toggle(
                    'musicbrainz',
                    '1 · MusicBrainz',
                    l.autoMusicbrainzHint,
                  ),
                  toggle('audiodb', '2 · TheAudioDB', l.autoAudiodbHint),
                  toggle(
                    'fanart',
                    '3 · fanart.tv',
                    l.autoFanartHint,
                    last: true,
                  ),
                ]
              : [
                  toggle('tmdb', '1 · TMDB', l.autoTmdbHint),
                  toggle('tvdb', '2 · TVDB', l.autoTvdbHint),
                  toggle('omdb', '3 · OMDb', l.autoOmdbHint, last: true),
                ],
        ),
        const SizedBox(height: 16),
        SettingCard(
          title: l.autoSectionSafety,
          children: [
            SettingLine(
              l.autoMin,
              l.autoMinHint,
              control: slider('min_score', min, 100, '$min'),
            ),
            SettingLine(
              l.autoLead,
              l.autoLeadHint,
              last: true,
              control: slider('lead', lead, 50, l.autoLeadValue(lead)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _InfoBox(
          open: _info,
          music: music,
          onToggle: () => setState(() => _info = !_info),
        ),
        const SizedBox(height: 16),
        SettingCard(
          title: l.autoSectionFields,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Wrap(
                spacing: 20,
                runSpacing: 4,
                children: [
                  for (final field in all)
                    SizedBox(
                      width: 260,
                      child: CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: fields.contains(field),
                        title: Text(_fieldName(field)),
                        subtitle: switch (fieldHint(field)) {
                          final hint? => Text(hint),
                          null => null,
                        },
                        onChanged: (v) => _set('fields', [
                          for (final f in all)
                            if (f == field ? v == true : fields.contains(f)) f,
                        ]),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.only(top: 12, bottom: 12),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: skin.text.withValues(alpha: .06)),
                ),
              ),
              child: Text(
                music ? l.autoProtectionMusic : l.autoProtection,
                style: TextStyle(fontSize: 12, height: 1.5, color: skin.muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// „So wird ‚passt zu‘ gezählt“: Punktetabelle und Beispiel, aufklappbar. Bei Musik die
/// Punkte für Alben, ohne Beispiel.
class _InfoBox extends StatelessWidget {
  const _InfoBox({
    required this.open,
    required this.music,
    required this.onToggle,
  });

  final bool open;
  final bool music;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final points = music
        ? [
            (l.autoPointAlbum, '40'),
            (l.autoPointAlbumSimilar, '20'),
            (l.autoPointArtist, '30'),
            (l.autoPointArtistStart, '15'),
            (l.autoPointYear, '15'),
            (l.autoPointYearNear, '5'),
            (l.autoPointTracks, '15'),
            (l.autoPointTracksNear, '5'),
            (l.autoPointMbid, l.autoPointIdValue),
          ]
        : [
            (l.autoPointTitle, '40'),
            (l.autoPointSimilar, '20'),
            (l.autoPointYear, '25'),
            (l.autoPointYearNear, '10'),
            (l.autoPointOriginal, '15'),
            (l.autoPointLength, '10'),
            (l.autoPointId, l.autoPointIdValue),
          ];
    final table = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.autoPointsIntro,
          style: TextStyle(fontSize: 12, color: skin.muted),
        ),
        const SizedBox(height: 4),
        for (final (name, value) in points)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: skin.text.withValues(alpha: .06)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(fontSize: 13, color: skin.body),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    final example = Text(
      l.autoExample,
      style: TextStyle(fontSize: 13, height: 1.5, color: skin.body),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
      decoration: BoxDecoration(
        color: skin.accent.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: skin.accent.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: skin.accent,
                  child: Text(
                    'i',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: skin.onFill,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l.autoInfoTitle,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Icon(open ? Icons.expand_less : Icons.expand_more),
              ],
            ),
          ),
          if (open) ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, box) => music
                  ? table
                  : box.maxWidth < 640
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [table, const SizedBox(height: 16), example],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: table),
                        const SizedBox(width: 26),
                        Expanded(child: example),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }
}
