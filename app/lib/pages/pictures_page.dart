import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';
import 'pictures_parts.dart';
import 'settings_home.dart' show pickImage;

/// Öffnet die Bildauswahl eines Titels. `true`: Ein Bild wurde übernommen.
/// Meldet, ob etwas gespeichert wurde, gleich wie das Blatt geschlossen wird: mit
/// „Fertig“, mit Zurück oder mit einem Tipp daneben.
Future<bool> openPictures(
  BuildContext context,
  TitleDetail title, {
  bool backdrop = false,
  bool logo = false,
  Map<String, String> from = const {},
}) async {
  var saved = false;
  await showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: context.skin.panel,
      insetPadding: const EdgeInsets.all(20),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        // Groß wie möglich: mehr Bilder auf einen Blick, die Knöpfe passen immer
        constraints: const BoxConstraints(maxWidth: 1400, maxHeight: 1200),
        child: PicturesDialog(
          title,
          backdrop: backdrop,
          logo: logo,
          from: from,
          onSaved: () => saved = true,
        ),
      ),
    ),
  );
  return saved;
}

/// Cover, Hintergrundbild und die Cover der Staffeln von Hand wählen: was die Quellen
/// haben, oder eine eigene Datei. Das gewählte Bild sperrt sich gegen den nächsten Abgleich.
class PicturesDialog extends StatefulWidget {
  const PicturesDialog(
    this.title, {
    super.key,
    this.backdrop = false,
    this.logo = false,
    this.from = const {},
    required this.onSaved,
  });

  final TitleDetail title;

  /// Ein Bild ist gespeichert; die Seite dahinter lädt nach dem Schließen neu
  final VoidCallback onSaved;

  /// Öffnet gleich beim Hintergrundbild (Klick im Abgleich)
  final bool backdrop;

  /// Öffnet bei den Logos
  final bool logo;

  /// Nummern des im Abgleich gewählten Treffers (`tmdb_id`, `tvdb_id`). Die Bilder kommen
  /// dann von ihm, auch wenn er noch nicht übernommen ist.
  final Map<String, String> from;

  @override
  State<PicturesDialog> createState() => _PicturesDialogState();
}

class _PicturesDialogState extends State<PicturesDialog> {
  late final Api _api = context.app.session.api;

  /// Je Art („poster“, „backdrop“) und je Staffel die Antwort des Servers
  final _found = <String, Future<Json>>{};

  /// „poster“, „backdrop“, „logo“ oder „season“
  late String _kind = widget.logo
      ? 'logo'
      : widget.backdrop
      ? 'backdrop'
      : 'poster';

  /// Für welche Staffel der Reiter „Staffeln“ gerade wählt; zuerst die erste richtige
  late Season? _season =
      widget.title.seasons.where((s) => s.number > 0).firstOrNull ??
      widget.title.seasons.firstOrNull;

  /// Anzahl der Bilder je Art, sobald der Server geantwortet hat
  final _counts = <String, int>{};

  @override
  void initState() {
    super.initState();
    // Beide Arten gleich holen: Die Reiter nennen ihre Anzahl
    for (final kind in ['poster', 'backdrop', 'logo']) {
      _load(kind).then((found) {
        if (mounted) {
          setState(() => _counts[kind] = (found['pictures'] as List).length);
        }
      }, onError: (_) {});
    }
  }

  /// Sprachfilter: `null` alle, sonst „de“, „en“ oder „“ für ohne Schrift
  String? _language;
  Json? _picked;
  bool _busy = false;
  bool _changed = false;

  /// In dieser Sitzung gesetzte Bilder (Art und Staffel): Dafür gilt nicht mehr, was der
  /// Titel beim Öffnen gemeldet hat
  final _saved = <String>{};
  String? _error;

  bool get _backdrop => _kind == 'backdrop';
  bool get _logo => _kind == 'logo';

  /// Art und, beim Cover einer Staffel, deren Nummer: so fragt und schreibt die App
  Map<String, String> _slot(String kind) => {
    'kind': kind,
    if (kind == 'season') 'season': '${_season!.number}',
  };

  Future<Json> _load(String kind) =>
      _found[_slot(kind).values.join(' ')] ??= _api.get<Json>(
        '/titles/${widget.title.id}/images',
        {..._slot(kind), ...widget.from},
      );

  Future<void> _run(Future<void> Function() work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
      // Die App hält Bilder im Arbeitsspeicher; das alte soll nicht stehen bleiben
      ApiImage.clear();
      widget.onSaved();
      // Das Blatt bleibt offen: So lassen sich mehrere Bilder nacheinander setzen
      if (mounted) {
        setState(() {
          _changed = true;
          _saved.add(_slot(_kind).values.join(' '));
          _picked = null;
          _busy = false;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorText(context, e);
        });
      }
    }
  }

  Future<void> _apply() => _run(
    () => _api.post<void>('/titles/${widget.title.id}/images', {
      'kind': _kind,
      if (_kind == 'season') 'season': _season!.number,
      'url': _picked!['url'],
    }),
  );

  Future<void> _removeLogo() =>
      _run(() => _api.delete<void>('/titles/${widget.title.id}/logo'));

  Future<void> _upload() async {
    final bytes = await pickImage();
    if (bytes == null || !mounted) return;
    await _run(
      () => _api.request<void>(
        'POST',
        '/titles/${widget.title.id}/images/upload',
        query: _slot(_kind),
        // Als Datenstrom, damit die Bytes unverändert ankommen
        body: Stream.value(bytes),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final title = widget.title;
    final ratio = _logo ? logoRatio : (_backdrop ? 16 / 9 : 2 / 3);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final season = _kind == 'season' ? _season : null;
    String seasonName(Season s) =>
        s.number == 0 ? l.specials : l.seasonNumber(s.number);
    // Das Bild, das gerade gilt, und bei einer Datei neben dem Titel deren Name
    final fresh = _saved.contains(_slot(_kind).values.join(' '));
    final (bool has, String path, String? file) = switch (_kind) {
      'season' => (
        season!.hasCover,
        season.coverPath(title.id),
        season.coverFile,
      ),
      'backdrop' => (title.hasBackdrop, title.backdropPath, title.backdropFile),
      'logo' => (title.hasLogo, title.logoPath, title.logoFile),
      _ => (title.hasPoster, title.posterPath, title.posterFile),
    };
    // Ein eben gesetztes Bild gilt vor dem neben der Datei
    final current = has || fresh ? path : null;
    final currentFile = fresh ? null : file;

    Widget tab(String kind, String label) => InkWell(
      onTap: _busy
          ? null
          : () => setState(() {
              _kind = kind;
              _picked = null;
              _language = null;
            }),
      child: Container(
        height: 44,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              width: 3,
              color: _kind == kind ? skin.accent : Colors.transparent,
            ),
          ),
        ),
        child: Text(
          [
            label,
            // Der Reiter „Staffeln“ nennt, wie viele Staffeln es gibt
            ?(kind == 'season' ? title.seasons.length : _counts[kind])
                ?.toString(),
          ].join('  '),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _kind == kind ? skin.text : skin.muted,
          ),
        ),
      ),
    );

    Widget tile({
      required Widget child,
      required String line,
      String? badge,
      bool selected = false,
      VoidCallback? onTap,
      Key? key,
    }) => PictureTile(
      key: key,
      ratio: ratio,
      line: line,
      badge: badge,
      selected: selected,
      onTap: onTap,
      child: child,
    );

    final grid = FutureBuilder(
      future: _load(_kind),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text(errorText(context, snapshot.error!)));
        }
        final found = snapshot.data;
        if (found == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = (found['pictures'] as List).cast<Json>();
        final errors = [
          for (final e in (found['errors'] as List).cast<Json>())
            '${pictureSource({'source': e['source']})}: ${errorText(context, ApiException(e['code'] as String))}',
        ];
        final shown = [
          for (final p in all)
            if (_language == null || (p['language'] ?? '') == _language) p,
        ];
        Widget chip(String label, String? language) {
          final on = _language == language;
          final count = language == null
              ? all.length
              : all.where((p) => (p['language'] ?? '') == language).length;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text('$label  $count'),
              selected: on,
              onSelected: (_) => setState(() {
                _language = language;
                _picked = null;
              }),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (season != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(
                          l.picturesFor,
                          style: TextStyle(fontSize: 13, color: skin.muted),
                        ),
                      ),
                      for (final s in title.seasons)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(seasonName(s)),
                            selected: s == season,
                            onSelected: _busy
                                ? null
                                : (_) => setState(() {
                                    _season = s;
                                    _picked = null;
                                    _language = null;
                                  }),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            LayoutBuilder(
              builder: (context, box) {
                final sources = Text(
                  l.picturesSources,
                  style: TextStyle(fontSize: 13, color: skin.muted),
                );
                // Zu schmal für Filter und Quellen in einer Zeile (iPad hochkant):
                // Die Quellen rutschen darunter, statt die Filter abzuschneiden
                final roomy = box.maxWidth >= 820;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                chip(l.picturesAll, null),
                                chip(l.languageGerman, 'de'),
                                chip(l.languageEnglish, 'en'),
                                chip(l.picturesTextless, ''),
                              ],
                            ),
                          ),
                        ),
                        if (_logo && current != null)
                          TextButton.icon(
                            onPressed: _busy ? null : _removeLogo,
                            icon: const Icon(
                              Icons.hide_image_outlined,
                              size: 18,
                            ),
                            label: Text(l.logoRemove),
                          ),
                        if (wide && roomy) sources,
                      ],
                    ),
                    if (wide && !roomy)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: sources,
                      ),
                  ],
                );
              },
            ),
            for (final error in errors)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error,
                  style: const TextStyle(color: Color(0xFFE5484D)),
                ),
              ),
            if (_logo)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l.logoHint,
                  style: TextStyle(fontSize: 13, color: skin.muted),
                ),
              ),
            if (all.isEmpty && errors.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l.picturesNone,
                  style: TextStyle(fontSize: 13, color: skin.muted),
                ),
              ),
            const SizedBox(height: 16),
            Expanded(
              child: GridView(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: _backdrop || _logo ? 300 : 160,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 16,
                  // Bild plus zwei Zeilen Text darunter
                  childAspectRatio: _logo
                      ? 300 / (300 / logoRatio + 49)
                      : (_backdrop ? 300 / 224 : 160 / 300),
                ),
                children: [
                  tile(
                    line: l.picturesOwnFormats,
                    onTap: _busy ? null : _upload,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.upload_outlined, size: 26),
                        const SizedBox(height: 8),
                        Text(
                          l.picturesOwn,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (current != null)
                    tile(
                      line: currentFile == null
                          ? ''
                          : l.picturesBeside(currentFile),
                      badge: l.picturesCurrent,
                      child: _logo ? LogoOnChecker(current) : ApiImage(current),
                    ),
                  for (final p in shown)
                    tile(
                      key: ValueKey(p['url'] as String),
                      line:
                          '${pictureLanguage(context, p)} · ${pictureSource(p)}\n${p['width']} × ${p['height']}',
                      selected: identical(p, _picked),
                      onTap: _busy ? null : () => setState(() => _picked = p),
                      child: _logo
                          ? LogoOnChecker(picturePreview(p))
                          : ApiImage(picturePreview(p)),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );

    final choice = PictureChoice(
      picked: _picked,
      wide: wide,
      backdrop: _backdrop,
      logo: _logo,
      error: _error,
      onApply: _picked == null || _busy ? null : _apply,
      saved: _changed,
      onCancel: _busy ? null : () => Navigator.of(context).pop(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.picturesTitle,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: skin.muted,
                      ),
                    ),
                    Text.rich(
                      TextSpan(
                        text: title.title,
                        children: [
                          if (season != null)
                            TextSpan(
                              text: '  ${seasonName(season)}',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                color: skin.muted,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l.close,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 10, 28, 0),
          // Vier Reiter passen schmal nicht nebeneinander
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                tab('poster', l.fieldCover),
                const SizedBox(width: 26),
                tab('backdrop', l.fieldBackdrop),
                const SizedBox(width: 26),
                tab('logo', l.fieldLogo),
                if (_season != null) ...[
                  const SizedBox(width: 26),
                  tab('season', l.seasonsHeading),
                ],
              ],
            ),
          ),
        ),
        Divider(height: 1, color: skin.text.withValues(alpha: .08)),
        Expanded(
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 20, 28, 20),
                        child: grid,
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      color: skin.text.withValues(alpha: .08),
                    ),
                    SizedBox(
                      width: 330,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                        child: choice,
                      ),
                    ),
                  ],
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: Column(
                    children: [
                      Expanded(child: grid),
                      const SizedBox(height: 12),
                      choice,
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
