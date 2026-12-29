import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';

/// Öffnet die Bildauswahl eines Titels. `true`: Ein Bild wurde übernommen.
Future<bool> openPictures(
  BuildContext context,
  TitleDetail title, {
  bool backdrop = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: context.skin.panel,
        insetPadding: const EdgeInsets.all(20),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1300, maxHeight: 800),
          child: PicturesDialog(title, backdrop: backdrop),
        ),
      ),
    ) ??
    false;

/// Cover, Hintergrundbild und die Cover der Staffeln von Hand wählen: was die Quellen
/// haben, oder eine eigene Datei. Das gewählte Bild sperrt sich gegen den nächsten Abgleich.
class PicturesDialog extends StatefulWidget {
  const PicturesDialog(this.title, {super.key, this.backdrop = false});

  final TitleDetail title;

  /// Öffnet gleich beim Hintergrundbild (Klick im Abgleich)
  final bool backdrop;

  @override
  State<PicturesDialog> createState() => _PicturesDialogState();
}

class _PicturesDialogState extends State<PicturesDialog> {
  late final Api _api = context.app.session.api;

  /// Je Art („poster“, „backdrop“) und je Staffel die Antwort des Servers
  final _found = <String, Future<Json>>{};

  /// „poster“, „backdrop“ oder „season“
  late String _kind = widget.backdrop ? 'backdrop' : 'poster';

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
    for (final kind in ['poster', 'backdrop']) {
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
  String? _error;

  bool get _backdrop => _kind == 'backdrop';

  /// Art und, beim Cover einer Staffel, deren Nummer: so fragt und schreibt die App
  Map<String, String> _slot(String kind) => {
    'kind': kind,
    if (kind == 'season') 'season': '${_season!.number}',
  };

  Future<Json> _load(String kind) => _found[_slot(kind).values.join(' ')] ??=
      _api.get<Json>('/titles/${widget.title.id}/images', _slot(kind));

  Future<void> _run(Future<void> Function() work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
      // Die App hält Bilder im Arbeitsspeicher; das alte soll nicht stehen bleiben
      ApiImage.clear();
      _changed = true;
      if (mounted) Navigator.of(context).pop(true);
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

  Future<void> _upload() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'JPG, PNG, WebP',
          extensions: ['jpg', 'jpeg', 'png', 'webp'],
          mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
          uniformTypeIdentifiers: ['public.image'],
        ),
      ],
    );
    if (file == null || !mounted) return;
    final Uint8List bytes = await file.readAsBytes();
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

  static String _preview(Json picture) =>
      '/meta/image?url=${Uri.encodeQueryComponent(picture['preview'] as String)}';

  String _languageName(Json picture) => switch (picture['language']) {
    'de' => context.l.languageGerman,
    'en' => context.l.languageEnglish,
    null => context.l.picturesTextless,
    final String other => other,
    _ => '',
  };

  static String _source(Json picture) =>
      picture['source'] == 'tvdb' ? 'TheTVDB' : 'TMDB';

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final title = widget.title;
    final ratio = _backdrop ? 16 / 9 : 2 / 3;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final season = _kind == 'season' ? _season : null;
    String seasonName(Season s) =>
        s.number == 0 ? l.specials : l.seasonNumber(s.number);
    // Das Bild, das gerade gilt, und bei einer Datei neben dem Titel deren Name
    final (String? current, String? currentFile) = switch (_kind) {
      'season' => (season!.hasCover ? season.coverPath(title.id) : null, null),
      'backdrop' => (
        title.hasBackdrop ? title.backdropPath : null,
        title.backdropFile,
      ),
      _ => (title.hasPoster ? title.posterPath : null, title.posterFile),
    };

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
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: ratio,
          child: Material(
            color: skin.text.withValues(alpha: .06),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: selected
                  ? BorderSide(color: skin.accent, width: 3)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: key,
              onTap: onTap,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  child,
                  if (badge != null)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        height: 24,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        decoration: ShapeDecoration(
                          color: Colors.black.withValues(alpha: .75),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          badge,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  if (selected)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: skin.fill,
                        child: Icon(Icons.check, size: 18, color: skin.onFill),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          line,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: skin.muted),
        ),
      ],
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
            '${_source({'source': e['source']})}: ${errorText(context, ApiException(e['code'] as String))}',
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
                if (wide)
                  Text(
                    l.picturesSources,
                    style: TextStyle(fontSize: 13, color: skin.muted),
                  ),
              ],
            ),
            for (final error in errors)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error,
                  style: const TextStyle(color: Color(0xFFE5484D)),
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
                  maxCrossAxisExtent: _backdrop ? 300 : 160,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 16,
                  // Bild plus zwei Zeilen Text darunter
                  childAspectRatio: _backdrop ? 300 / 224 : 160 / 300,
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
                      child: ApiImage(current),
                    ),
                  for (final p in shown)
                    tile(
                      key: ValueKey(p['url'] as String),
                      line:
                          '${_languageName(p)} · ${_source(p)}\n${p['width']} × ${p['height']}',
                      selected: identical(p, _picked),
                      onTap: _busy ? null : () => setState(() => _picked = p),
                      child: ApiImage(_preview(p)),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );

    final picked = _picked;
    final choice = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide) ...[
          Text(
            l.picturesYourChoice,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          if (picked != null)
            Center(
              child: SizedBox(
                width: _backdrop ? 280 : 200,
                child: AspectRatio(
                  aspectRatio: ratio,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ApiImage(_preview(picked)),
                  ),
                ),
              ),
            )
          else
            Text(
              l.picturesPickOne,
              style: TextStyle(fontSize: 13, color: skin.muted),
            ),
          const SizedBox(height: 14),
          if (picked != null)
            for (final (name, value) in [
              (l.picturesLanguage, _languageName(picked)),
              (l.picturesSize, '${picked['width']} × ${picked['height']}'),
              (l.picturesSource, _source(picked)),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 80,
                      child: Text(
                        name,
                        style: TextStyle(fontSize: 13, color: skin.muted),
                      ),
                    ),
                    Text(value, style: const TextStyle(fontSize: 13)),
                  ],
                ),
              ),
          const SizedBox(height: 14),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFC46B).withValues(alpha: .14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lock_outline, size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l.picturesLockNote,
                  style: const TextStyle(fontSize: 13, height: 1.45),
                ),
              ),
            ],
          ),
        ),
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              error,
              style: const TextStyle(color: Color(0xFFE5484D)),
            ),
          ),
        if (wide) const Spacer() else const SizedBox(height: 12),
        FilledButton(
          onPressed: picked == null || _busy ? null : _apply,
          child: Text(_backdrop ? l.picturesApplyBackdrop : l.picturesApply),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(_changed),
          child: Text(l.cancel),
        ),
      ],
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
                onPressed: () => Navigator.of(context).pop(_changed),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 10, 28, 0),
          child: Row(
            children: [
              tab('poster', l.fieldCover),
              const SizedBox(width: 26),
              tab('backdrop', l.fieldBackdrop),
              if (_season != null) ...[
                const SizedBox(width: 26),
                tab('season', l.seasonsHeading),
              ],
            ],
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
