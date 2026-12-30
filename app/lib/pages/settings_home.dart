import 'dart:ui' show ImageFilter;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api.dart';
import '../core/app_settings.dart';
import '../core/media.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';
import '../widgets/setting_parts.dart';
import 'settings_panels.dart' show say;

/// Bild vom Gerät wählen. iPad, iPhone und Android: aus den Fotos (Auswahl des Systems,
/// fragt beim ersten Mal nach dem Zugriff); Browser und Rechner: aus den Dateien
/// (JPG, PNG, WebP). `null`: abgebrochen.
Future<Uint8List?> pickImage() async {
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android)) {
    final photo = await ImagePicker().pickImage(source: ImageSource.gallery);
    return photo?.readAsBytes();
  }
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
  return file?.readAsBytes();
}

/// Schickt Bildbytes unverändert als Datenstrom an den Server.
Future<void> uploadImage(Api api, String path, Uint8List bytes) =>
    api.request<void>('PUT', path, body: Stream.value(bytes));

/// Startseite anpassen: Hintergrund und Reihen (ein/aus, Reihenfolge per Ziehen)
class HomePanel extends StatefulWidget {
  const HomePanel({super.key});

  @override
  State<HomePanel> createState() => _HomePanelState();
}

class _HomePanelState extends State<HomePanel> {
  bool _busy = false;

  Future<void> _upload() async {
    final api = context.app.session.api;
    final settings = context.app.settings;
    final bytes = await pickImage();
    if (bytes == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await uploadImage(api, '/me/background', bytes);
      ApiImage.clear();
      await settings.setHomeBackground(HomeBackground.custom);
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final settings = context.app.settings;
    String name(HomeRow row) => switch (row) {
      HomeRow.continueWatching => l.continueWatching,
      HomeRow.upNext => l.upNext,
      HomeRow.recommendations => l.recommendations,
      HomeRow.newMovies => l.newIn(l.kindMovies),
      HomeRow.newShows => l.newIn(l.kindShows),
      HomeRow.favorites => l.favorites,
      HomeRow.watchlist => l.navWatchlist,
      HomeRow.stale => l.recStale,
      HomeRow.music => l.navMusic,
    };
    String? hint(HomeRow row) => switch (row) {
      HomeRow.upNext => l.upNextHint,
      HomeRow.recommendations => l.recommendationsHint,
      HomeRow.music => l.homeMusicHint,
      _ => null,
    };
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final rows = settings.homeRowsAll;
        final background = settings.homeBackground;
        Widget option(HomeBackground value, String label, Widget preview) =>
            Semantics(
              button: true,
              selected: background == value,
              label: label,
              child: GestureDetector(
                onTap: () => value == HomeBackground.custom
                    ? _upload()
                    : settings.setHomeBackground(value),
                child: Column(
                  children: [
                    Container(
                      width: 150,
                      height: 90,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: background == value
                              ? skin.accent
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: preview,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PanelTitle(l.navCustomizeHome, l.homeIntro),
            SettingCard(
              title: l.homeBackground,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Wrap(
                    spacing: 18,
                    runSpacing: 14,
                    children: [
                      option(
                        HomeBackground.plain,
                        l.backgroundPlain,
                        ColoredBox(color: skin.text.withValues(alpha: .05)),
                      ),
                      option(
                        HomeBackground.wall,
                        l.backgroundWall,
                        const _Stripes(),
                      ),
                      option(
                        HomeBackground.title,
                        l.backgroundTitle,
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF5A3A2A), Color(0xFF111214)],
                            ),
                          ),
                        ),
                      ),
                      option(
                        HomeBackground.custom,
                        l.backgroundCustom,
                        background == HomeBackground.custom
                            ? const ApiImage('/me/background')
                            : const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xFF2A4A5A),
                                      Color(0xFF3A2A4A),
                                    ],
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                SettingLine(
                  l.backgroundCustom,
                  l.backgroundCustomHint,
                  control: FilledButton(
                    onPressed: _busy ? null : _upload,
                    child: Text(l.chooseImage),
                  ),
                ),
                SettingLine(
                  l.backgroundDim,
                  l.backgroundDimHint,
                  control: _Percent(
                    settings.homeDim,
                    max: .9,
                    settings.setHomeDim,
                  ),
                ),
                SettingLine(
                  l.backgroundBlur,
                  '',
                  last: true,
                  control: _Percent(settings.homeBlur, settings.setHomeBlur),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Text(
                l.backgroundTitleHint,
                style: TextStyle(fontSize: 13, color: skin.muted),
              ),
            ),
            const SizedBox(height: 16),
            SettingCard(
              title: l.homeRowsHeading,
              children: [
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorder: (from, to) {
                    final next = [...rows];
                    final row = next.removeAt(from);
                    next.insert(to > from ? to - 1 : to, row);
                    settings.setHomeRows(next);
                  },
                  children: [
                    for (final (i, (row, on)) in rows.indexed)
                      Row(
                        key: ValueKey(row),
                        children: [
                          ReorderableDragStartListener(
                            index: i,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Icon(
                                Icons.drag_indicator,
                                color: skin.muted,
                              ),
                            ),
                          ),
                          Expanded(
                            child: SettingLine(
                              name(row),
                              hint(row) ?? '',
                              last: i == rows.length - 1,
                              control: SettingSwitch(
                                label: name(row),
                                on: on,
                                onTap: () => settings.setHomeRows([
                                  for (final (r, o) in rows)
                                    (r, r == row ? !o : o),
                                ]),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Regler mit Prozentangabe
class _Percent extends StatelessWidget {
  const _Percent(this.value, this.onChanged, {this.max = 1});

  final double value;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 260,
    child: Row(
      children: [
        Expanded(
          child: Slider(value: value, max: max, onChanged: onChanged),
        ),
        SizedBox(
          width: 44,
          child: Text('${(value * 100).round()} %', textAlign: TextAlign.end),
        ),
      ],
    ),
  );
}

/// Vorschau „Plakatwand“: farbige Streifen wie Plakate nebeneinander
class _Stripes extends StatelessWidget {
  const _Stripes();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final c in const [
        Color(0xFF3B5B8C),
        Color(0xFF8C3B3B),
        Color(0xFF5B8C3B),
        Color(0xFF8C7A3B),
        Color(0xFF3B8C84),
      ])
        Expanded(child: ColoredBox(color: c)),
    ],
  );
}

/// Hintergrund hinter der ganzen Startseite nach der Einstellung
class HomeBackdrop extends StatelessWidget {
  const HomeBackdrop({super.key, required this.titles, this.titleId});

  final List<TitleSummary> titles;

  /// Für „Aus dem Titel“: oben in „Weiterschauen“, sonst der Titel des Tages
  final int? titleId;

  @override
  Widget build(BuildContext context) {
    final settings = context.app.settings;
    final background = settings.homeBackground;
    final Widget? image = switch (background) {
      HomeBackground.plain => null,
      HomeBackground.custom => const ApiImage('/me/background'),
      HomeBackground.title => switch (titles
          .where((t) => t.id == titleId && t.hasBackdrop)
          .firstOrNull) {
        final t? => ApiImage(t.backdropPath),
        null => null,
      },
      HomeBackground.wall => LayoutBuilder(
        builder: (context, box) {
          final posters = titles.where((t) => t.hasPoster).take(60).toList();
          if (posters.isEmpty) return const SizedBox.shrink();
          const width = 110.0;
          final columns = (box.maxWidth / width).ceil().clamp(1, 30);
          return Wrap(
            children: [
              for (var i = 0; i < columns * 8; i++)
                SizedBox(
                  width: box.maxWidth / columns,
                  height: box.maxWidth / columns * 1.5,
                  child: ApiImage(posters[i % posters.length].posterPath),
                ),
            ],
          );
        },
      ),
    };
    if (image == null) return const SizedBox.shrink();
    final sigma = settings.homeBlur * 24;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: image,
            ),
          ),
          ColoredBox(
            color: context.skin.background.withValues(alpha: settings.homeDim),
          ),
        ],
      ),
    );
  }
}
