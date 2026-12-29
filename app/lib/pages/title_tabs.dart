import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/playback.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import 'play_actions.dart';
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
          1 => [_People(title)],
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
          3 => [
            for (final extra in title.extras)
              _Entry(
                icon: extra.isTrailer ? Icons.movie_outlined : Icons.video_file,
                title: extra.name,
                trailing: extra.isTrailer ? l.trailer : '',
                onTap: () => widget.actions.open(extraRequest(title, extra)),
              ),
          ],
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
                  itemBuilder: (_, i) =>
                      SizedBox(width: 96, child: _PersonTile(cast[i])),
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
PlayRequest extraRequest(TitleDetail title, Extra extra) => PlayRequest(
  title: title.title,
  plot: null,
  color: title.color,
  items: [PlayItem(MediaFile.extra(extra))],
);

class _PersonTile extends StatelessWidget {
  const _PersonTile(this.person);

  final Person person;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PersonAvatar(person),
      const SizedBox(height: 10),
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
  const _People(this.title);

  final TitleDetail title;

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
              SizedBox(width: 96, child: _PersonTile(person)),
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
