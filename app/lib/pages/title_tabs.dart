import 'package:flutter/material.dart';

import '../widgets/side_column.dart';
import '../core/media.dart';
import '../core/playback.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'play_actions.dart';
import 'person_panel.dart';
import 'title_page.dart';

/// „12:40“ oder „1:02:40“
String clock(double seconds) {
  final total = seconds.round();
  String two(int n) => n.toString().padLeft(2, '0');
  final (h, m, s) = (total ~/ 3600, total % 3600 ~/ 60, total % 60);
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

/// Runder Kopf eines Menschen: sein Bild, sonst die Anfangsbuchstaben.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.person, {super.key, this.size = 84});

  final Person person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final letters = Container(
      color: skin.text.withValues(alpha: .12),
      alignment: Alignment.center,
      child: Text(
        person.initials,
        style: TextStyle(fontSize: size * .26, fontWeight: FontWeight.w800),
      ),
    );
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: person.imagePath == null
            ? letters
            : ApiImage(person.imagePath!, fallback: letters),
      ),
    );
  }
}

/// Die Reiter unter dem Kopf eines Films: Übersicht, Besetzung, Kapitel, Extras.
class TitleTabs extends StatefulWidget {
  const TitleTabs(
    this.title, {
    super.key,
    required this.library,
    required this.actions,
  });

  final TitleDetail title;
  final List<TitleSummary> library;
  final TitleActions actions;

  @override
  State<TitleTabs> createState() => _TitleTabsState();
}

class _TitleTabsState extends State<TitleTabs> {
  int _tab = 0;

  /// Der aufgeklappte Mensch aus der Besetzung
  Person? _person;

  void _toggle(Person person) =>
      setState(() => _person = _person == person ? null : person);

  /// Die Köpfe stehen in mehreren Zeilen; wo die Spitze hingehört, zeigt erst die fertige
  /// Anordnung
  final _tileKey = GlobalKey();
  final _panelKey = GlobalKey();
  double? _tabPointer;

  void _measurePointer() {
    _tabPointer = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tile = _tileKey.currentContext?.findRenderObject() as RenderBox?;
      final panel = _panelKey.currentContext?.findRenderObject() as RenderBox?;
      if (!mounted || tile == null || panel == null) return;
      final center = tile.localToGlobal(Offset(tile.size.width / 2, 0)).dx;
      setState(
        () => _tabPointer = center - panel.localToGlobal(Offset.zero).dx,
      );
    });
  }

  Widget _panel(Person person, {double? pointer}) => PointedPersonPanel(
    person,
    pointer: pointer,
    titleId: widget.title.id,
    library: widget.library,
    onClose: () => setState(() => _person = null),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final title = widget.title;
    final file = mainFile(title);
    final chapters = file?.media?.chapters ?? const <Chapter>[];
    final labels = [l.tabOverview, l.tabCast, l.tabChapters, l.tabExtras];
    // Kapitel und Extras erscheinen nur, wenn es welche gibt
    Widget clear(Widget child) => SideRoom.clear(context, child);
    final tabs = [
      0,
      1,
      if (chapters.isNotEmpty) 2,
      if (title.extras.isNotEmpty) 3,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        clear(
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: PillTabs(
              labels: [for (final i in tabs) labels[i]],
              selected: tabs.indexOf(_tab),
              onSelect: (n) => setState(() => _tab = tabs[n]),
            ),
          ),
        ),
        const SizedBox(height: 28),
        ...switch (_tab) {
          1 when title.people.isEmpty => [clear(const NoCast())],
          1 => [
            clear(
              _People(
                title,
                selected: _person,
                selectedKey: _tileKey,
                onTap: (person) {
                  _toggle(person);
                  _measurePointer();
                },
              ),
            ),
            if (_person case final person?)
              SideAware(
                child: KeyedSubtree(
                  key: _panelKey,
                  child: _panel(person, pointer: _tabPointer),
                ),
              ),
          ],
          2 => [
            for (final (i, chapter) in chapters.indexed)
              clear(
                _Entry(
                  leading: '${i + 1}',
                  title: chapter.title ?? l.chapterNumber(i + 1),
                  trailing: clock(chapter.startS),
                  onTap: () => widget.actions.open(
                    PlayRequest(
                      title: title.title,
                      plot: title.plot,
                      color: title.color,
                      items: [PlayItem(file!)],
                      startAt: Duration(
                        milliseconds: (chapter.startS * 1000).round(),
                      ),
                    ),
                  ),
                ),
              ),
          ],
          3 => [clear(ExtrasList(title, actions: widget.actions))],
          _ => [
            // Oben im Kopf steht der Text gekürzt; hier ganz
            if (title.plot case final plot?) ...[
              clear(RowHeading(l.plotHeading)),
              const SizedBox(height: 10),
              clear(
                Text(
                  plot,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.6,
                    color: context.skin.body,
                  ),
                ),
              ),
              const SizedBox(height: 28),
            ],
            clear(RowHeading(l.tabCast)),
            const SizedBox(height: 14),
            CastSection(
              title,
              library: widget.library,
              onAll: () => setState(() => _tab = 1),
            ),
            const SizedBox(height: 28),
            SideAware(child: SimilarRow(title, library: widget.library)),
          ],
        },
      ],
    );
  }
}

/// Der Auftrag, ein Extra abzuspielen.
/// Trailer und Zusatzmaterial eines Titels als Zeilen.
class ExtrasList extends StatelessWidget {
  const ExtrasList(this.title, {super.key, required this.actions});

  final TitleDetail title;
  final TitleActions actions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final extra in title.extras)
        _Entry(
          icon: extra.isTrailer ? Icons.movie_outlined : Icons.video_file,
          title: extra.name,
          trailing: extra.isTrailer ? context.l.trailer : '',
          onTap: () => actions.open(extraRequest(title, extra)),
        ),
    ],
  );
}

PlayRequest extraRequest(TitleDetail title, Extra extra) => PlayRequest(
  title: title.title,
  plot: null,
  color: title.color,
  items: [PlayItem(MediaFile.extra(extra))],
);

class _PersonTile extends StatelessWidget {
  const _PersonTile(this.person, {required this.selected, required this.onTap});

  final Person person;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: _content(context),
    ),
  );

  Widget _content(BuildContext context) => Column(
    children: [
      // Der gewählte Kopf trägt einen Ring in der Akzentfarbe
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            width: 3,
            color: selected ? context.skin.accent : Colors.transparent,
          ),
        ),
        child: PersonAvatar(person, size: 78),
      ),
      const SizedBox(height: 4),
      Text(
        person.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      if (person.role case final role?)
        Text(
          role,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: context.skin.muted),
        ),
    ],
  );
}

class _People extends StatelessWidget {
  const _People(
    this.title, {
    required this.selected,
    required this.selectedKey,
    required this.onTap,
  });

  final TitleDetail title;
  final Person? selected;

  /// Sitzt am gewählten Kopf, damit sich seine Lage messen lässt
  final Key selectedKey;
  final void Function(Person) onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    // Regie, Buch und Erfinder: ein Tipp auf den Namen zeigt Lebensdaten und Biografie
    final crew = [
      for (final (kind, label) in [
        ('creator', l.creator),
        ('director', l.director),
        ('writer', l.writer),
      ])
        if (title.people.where((p) => p.kind == kind).toList() case final people
            when people.isNotEmpty)
          (label, people),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, people) in crew)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text('$label  ', style: TextStyle(color: skin.muted)),
                for (final (i, person) in people.indexed)
                  InkWell(
                    key: person == selected ? selectedKey : null,
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => onTap(person),
                    child: Text(
                      '${person.name}${i < people.length - 1 ? ',' : ''}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: person == selected ? skin.accent : null,
                        decoration: TextDecoration.underline,
                        decorationColor: skin.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 18,
          runSpacing: 18,
          children: [
            for (final person in title.cast)
              SizedBox(
                key: person == selected ? selectedKey : null,
                width: 96,
                child: _PersonTile(
                  person,
                  selected: person == selected,
                  onTap: () => onTap(person),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Die Darsteller-Infos unter der Besetzung, mit einer Spitze unter dem gewählten Kopf.
class PointedPersonPanel extends StatelessWidget {
  const PointedPersonPanel(
    this.person, {
    super.key,
    required this.pointer,
    required this.titleId,
    required this.library,
    required this.onClose,
  });

  final Person person;
  final double? pointer;
  final int titleId;
  final List<TitleSummary> library;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PersonPanel(
            person,
            titleId: titleId,
            library: library,
            onClose: onClose,
          ),
          if (pointer case final pointer?)
            Positioned(
              left: pointer - 8,
              top: -8,
              child: Transform.rotate(
                angle: .785398,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      skin.text.withValues(alpha: .06),
                      skin.background,
                    ),
                    border: Border(
                      left: BorderSide(color: skin.text.withValues(alpha: .08)),
                      top: BorderSide(color: skin.text.withValues(alpha: .08)),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Besetzung als Raster (höchstens zwei Zeilen) samt Darsteller-Infos unter dem gewählten
/// Kopf. Steht in der Übersicht eines Films und unter „Über die Serie“. Ohne Abgleich gibt
/// es noch keine Besetzung; dann stehen blasse Platzhalter da.
class CastSection extends StatefulWidget {
  const CastSection(this.title, {super.key, required this.library, this.onAll});

  final TitleDetail title;
  final List<TitleSummary> library;

  /// „Alle anzeigen“: zur ganzen Besetzung. Ohne klappt das Raster hier ganz auf.
  final VoidCallback? onAll;

  @override
  State<CastSection> createState() => _CastSectionState();
}

class _CastSectionState extends State<CastSection> {
  Person? _person;
  bool _all = false;
  final _tileKey = GlobalKey();
  final _panelKey = GlobalKey();
  double? _pointer;

  /// Wo die Spitze hingehört, zeigt erst die fertige Anordnung
  void _toggle(Person person) {
    setState(() {
      _person = _person == person ? null : person;
      _pointer = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tile = _tileKey.currentContext?.findRenderObject() as RenderBox?;
      final panel = _panelKey.currentContext?.findRenderObject() as RenderBox?;
      if (!mounted || tile == null || panel == null) return;
      final center = tile.localToGlobal(Offset(tile.size.width / 2, 0)).dx;
      setState(() => _pointer = center - panel.localToGlobal(Offset.zero).dx);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cast = widget.title.cast;
    if (cast.isEmpty) return const NoCast();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SideRoom.clear(
          context,
          _CastGrid(
            cast,
            selected: _person,
            selectedKey: _tileKey,
            onTap: _toggle,
            rows: _all ? null : 2,
            onAll: widget.onAll ?? () => setState(() => _all = true),
          ),
        ),
        if (_person case final person? when cast.contains(person))
          SideAware(
            child: KeyedSubtree(
              key: _panelKey,
              child: PointedPersonPanel(
                person,
                pointer: _pointer,
                titleId: widget.title.id,
                library: widget.library,
                onClose: () => setState(() => _person = null),
              ),
            ),
          ),
      ],
    );
  }
}

/// Die Besetzung in der Übersicht: so viele Köpfe je Zeile, wie hineinpassen, höchstens
/// zwei Zeilen. Gibt es mehr, führt „Alle anzeigen“ in den Reiter „Besetzung“.
class _CastGrid extends StatelessWidget {
  const _CastGrid(
    this.cast, {
    required this.selected,
    required this.selectedKey,
    required this.onTap,
    required this.onAll,
    required this.rows,
  });

  final List<Person> cast;

  /// Höchstens so viele Zeilen; `null`: alle
  final int? rows;
  final Person? selected;
  final Key selectedKey;
  final void Function(Person) onTap;
  final VoidCallback onAll;

  static const _tile = 96.0;
  static const _gap = 18.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final perRow = ((box.maxWidth + _gap) / (_tile + _gap)).floor().clamp(
        1,
        100,
      );
      final shown = rows == null ? cast : cast.take(perRow * rows!).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var start = 0; start < shown.length; start += perRow)
            Padding(
              padding: EdgeInsets.only(
                bottom: start + perRow < shown.length ? _gap : 0,
              ),
              // Gleichmäßig verteilt; eine kurze letzte Zeile behält die Spalten
              child: Row(
                children: [
                  for (var i = start; i < start + perRow; i++)
                    Expanded(
                      child: Center(
                        child: i < shown.length
                            ? SizedBox(
                                key: shown[i] == selected ? selectedKey : null,
                                width: _tile,
                                child: _PersonTile(
                                  shown[i],
                                  selected: shown[i] == selected,
                                  onTap: () => onTap(shown[i]),
                                ),
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          if (cast.length > shown.length)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton(
                onPressed: onAll,
                style: TextButton.styleFrom(
                  foregroundColor: context.skin.accent,
                ),
                child: Text(context.l.castShowAll(cast.length)),
              ),
            ),
        ],
      );
    },
  );
}

/// Zeile in „Kapitel“ und „Extras“.
class _Entry extends StatelessWidget {
  const _Entry({
    required this.title,
    required this.trailing,
    required this.onTap,
    this.leading,
    this.icon,
  });

  final String title;
  final String trailing;
  final String? leading;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: skin.text.withValues(alpha: .04),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  child: icon != null
                      ? Icon(icon, size: 20, color: skin.muted)
                      : Text(
                          leading ?? '',
                          style: TextStyle(color: skin.muted),
                        ),
                ),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  trailing,
                  style: TextStyle(fontSize: 13, color: skin.muted),
                ),
                const SizedBox(width: 8),
                Icon(Icons.play_arrow, size: 20, color: skin.text),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ohne Besetzung: ein kurzer Hinweis statt leerer Köpfe
class NoCast extends StatelessWidget {
  const NoCast({super.key});

  @override
  Widget build(BuildContext context) => Text(
    context.l.castNone,
    style: TextStyle(fontSize: 15, color: context.skin.muted),
  );
}
