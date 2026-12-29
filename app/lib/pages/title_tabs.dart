import 'package:flutter/material.dart';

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
  final _castScroll = ScrollController();

  @override
  void dispose() {
    _castScroll.dispose();
    super.dispose();
  }

  void _toggle(Person person) =>
      setState(() => _person = _person == person ? null : person);

  /// Im Reiter „Besetzung“ stehen die Köpfe in mehreren Zeilen; wo die Spitze hingehört,
  /// zeigt erst die fertige Anordnung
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

  /// Die Fläche unter der Besetzung, mit einer Spitze unter dem gewählten Kopf
  Widget _panel(Person person, {double? pointer}) {
    final skin = context.skin;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PersonPanel(
            person,
            titleId: widget.title.id,
            library: widget.library,
            onClose: () => setState(() => _person = null),
          ),
          if (pointer != null)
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

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final title = widget.title;
    final file = mainFile(title);
    final chapters = file?.media?.chapters ?? const <Chapter>[];
    final cast = title.cast;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: PillTabs(
            labels: [l.tabOverview, l.tabCast, l.tabChapters, l.tabExtras],
            selected: _tab,
            // Ein Reiter ohne Inhalt bleibt blass
            enabled: {
              0,
              if (title.people.isNotEmpty) 1,
              if (chapters.isNotEmpty) 2,
              if (title.extras.isNotEmpty) 3,
            },
            onSelect: (i) => setState(() => _tab = i),
          ),
        ),
        const SizedBox(height: 28),
        ...switch (_tab) {
          1 => [
            _People(
              title,
              selected: _person,
              selectedKey: _tileKey,
              onTap: (person) {
                _toggle(person);
                _measurePointer();
              },
            ),
            if (_person case final person?)
              KeyedSubtree(
                key: _panelKey,
                child: _panel(person, pointer: _tabPointer),
              ),
          ],
          2 => [
            for (final (i, chapter) in chapters.indexed)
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
          ],
          3 => [ExtrasList(title, actions: widget.actions)],
          _ => [
            RowHeading(l.tabCast),
            const SizedBox(height: 14),
            if (cast.isEmpty)
              // Die Besetzung kommt mit dem Abgleich
              NotYet(
                child: SizedBox(
                  height: 130,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 6,
                    separatorBuilder: (_, _) => const SizedBox(width: 18),
                    itemBuilder: (_, _) => const SizedBox(
                      width: 96,
                      child: Column(
                        children: [
                          Blank(width: 84, height: 84, circle: true),
                          SizedBox(height: 10),
                          Blank(width: 70, height: 10, radius: 5),
                          SizedBox(height: 6),
                          Blank(width: 48, height: 8, radius: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            else
              SizedBox(
                height: 150,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: cast.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 18),
                  controller: _castScroll,
                  itemBuilder: (_, i) => SizedBox(
                    width: 96,
                    child: _PersonTile(
                      cast[i],
                      selected: cast[i] == _person,
                      onTap: () => _toggle(cast[i]),
                    ),
                  ),
                ),
              ),
            if (_person case final person? when cast.contains(person))
              ListenableBuilder(
                listenable: _castScroll,
                builder: (context, _) => _panel(
                  person,
                  // Mitte des gewählten Kopfs: je Kopf 96 breit, 18 Abstand
                  pointer:
                      (cast.indexOf(person) * 114.0 +
                              48 -
                              (_castScroll.hasClients ? _castScroll.offset : 0))
                          .clamp(24.0, double.infinity),
                ),
              ),
            SimilarRow(title, library: widget.library),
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
    final crew = [
      for (final (kind, label) in [
        ('creator', l.creator),
        ('director', l.director),
        ('writer', l.writer),
      ])
        if (title.people
                .where((p) => p.kind == kind)
                .map((p) => p.name)
                .join(', ')
            case final names when names.isNotEmpty)
          (label, names),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, names) in crew)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$label  ',
                    style: TextStyle(color: skin.muted),
                  ),
                  TextSpan(
                    text: names,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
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
