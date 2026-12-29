import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';

/// Die Staffeln einer Serie als Reihe großer Cover nach dem Entwurf; die gewählte trägt
/// einen Ring, die Extras stehen als letzte Kachel dahinter.
class SeasonCovers extends StatelessWidget {
  const SeasonCovers(
    this.title, {
    super.key,
    required this.selected,
    required this.onSelect,
    required this.onExtras,
  });

  final TitleDetail title;

  /// Stelle der gewählten Staffel; `null`, solange die Extras offen sind
  final int? selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onExtras;

  static const _width = 132.0;
  static const _height = 198.0;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final extras = title.extras.length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      // Platz für den Ring um die gewählte Staffel
      padding: const EdgeInsets.all(3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 18,
        children: [
          for (final (i, season) in title.seasons.indexed)
            _Tile(
              name: season.number == 0
                  ? l.specials
                  : l.seasonNumber(season.number),
              line: _line(context, season),
              selected: i == selected,
              onTap: () => onSelect(i),
              child: season.hasCover
                  ? ApiImage(season.coverPath(title.id))
                  : _Placeholder(title, season),
            ),
          Opacity(
            opacity: extras == 0 ? .45 : 1,
            child: _Tile(
              name: l.tabExtras,
              line: l.extrasVideos(extras),
              selected: selected == null,
              onTap: extras == 0 ? null : onExtras,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: skin.text.withValues(alpha: .2)),
                ),
                child: Icon(Icons.add, size: 26, color: skin.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// „8 Folgen · gesehen“, „8 Folgen · 4 gesehen“ oder nur „8 Folgen“
  static String _line(BuildContext context, Season season) {
    final l = context.l;
    final seen = season.episodes.where((e) => e.seen).length;
    return [
      l.seasonEpisodes(season.episodes.length),
      if (seen == season.episodes.length && seen > 0)
        l.seasonAllSeen
      else if (seen > 0)
        l.seasonSomeSeen(seen),
    ].join(' · ');
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.name,
    required this.line,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String name;
  final String line;
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Semantics(
      button: true,
      selected: selected,
      label: '$name, $line',
      excludeSemantics: true,
      // Die ganze Kachel wählt, auch die Zeilen unter dem Cover
      child: InkWell(
        onTap: selected ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: SeasonCovers._width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    if (selected)
                      BoxShadow(color: skin.accent, spreadRadius: 3),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: SeasonCovers._width,
                    height: SeasonCovers._height,
                    child: child,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                line,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: skin.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Solange für eine Staffel kein Cover gewählt ist: Name der Serie und große Nummer auf
/// der Farbe des Titels.
class _Placeholder extends StatelessWidget {
  const _Placeholder(this.title, this.season);

  final TitleDetail title;
  final Season season;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final ink = skin.text.withValues(alpha: .92);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(title.color ?? skin.accent, skin.background, .35)!,
            skin.background,
          ],
          stops: const [0, .75],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 14, 13, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title.title.toUpperCase(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.8,
                color: ink.withValues(alpha: .8),
              ),
            ),
            if (season.number > 0)
              Text(
                '${season.number}',
                style: TextStyle(
                  fontSize: 83,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
