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
    this.compact = false,
  });

  /// Kleiner, für das Handy
  final bool compact;

  final TitleDetail title;

  /// Stelle der gewählten Staffel; `null`, solange die Extras offen sind
  final int? selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onExtras;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final extras = title.extras.length;
    final width = compact ? 96.0 : 132.0;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      // Platz für den Ring um die gewählte Staffel
      padding: const EdgeInsets.all(3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: compact ? 14 : 18,
        children: [
          for (final (i, season) in title.seasons.indexed)
            _Tile(
              name: season.number == 0
                  ? l.specials
                  : l.seasonNumber(season.number),
              line: _line(context, season),
              selected: i == selected,
              width: width,
              onTap: () => onSelect(i),
              child: season.hasCover
                  ? ApiImage(season.coverPath(title.id))
                  : _Placeholder(title, season, width: width),
            ),
          // Ohne Extras gibt es die Kachel nicht
          if (extras > 0)
            _Tile(
              name: l.tabExtras,
              line: l.extrasVideos(extras),
              selected: selected == null,
              width: width,
              onTap: onExtras,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(compact ? 12 : 14),
                  border: Border.all(color: skin.text.withValues(alpha: .2)),
                ),
                child: Icon(Icons.add, size: 26, color: skin.muted),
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
    required this.width,
    required this.onTap,
    required this.child,
  });

  /// 132 breit, auf dem Handy 96; das Cover ist anderthalbmal so hoch
  final double width;

  final String name;
  final String line;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final small = width < 132;
    final radius = BorderRadius.circular(small ? 12 : 14);
    return Semantics(
      button: true,
      selected: selected,
      label: '$name, $line',
      excludeSemantics: true,
      // Die ganze Kachel wählt, auch die Zeilen unter dem Cover
      child: InkWell(
        onTap: selected ? null : onTap,
        borderRadius: radius,
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: [
                    if (selected)
                      BoxShadow(color: skin.accent, spreadRadius: 3),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: SizedBox(
                    width: width,
                    height: width * 1.5,
                    child: child,
                  ),
                ),
              ),
              SizedBox(height: small ? 6 : 8),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: small ? 13 : 14,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                line,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: small ? 11 : 12, color: skin.muted),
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
  const _Placeholder(this.title, this.season, {required this.width});

  final TitleDetail title;
  final Season season;
  final double width;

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
        padding: EdgeInsets.fromLTRB(width * .1, width * .1, width * .1, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title.title.toUpperCase(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: width * .1,
                fontWeight: FontWeight.w800,
                letterSpacing: width * .014,
                color: ink.withValues(alpha: .8),
              ),
            ),
            if (season.number > 0)
              Text(
                '${season.number}',
                style: TextStyle(
                  fontSize: width * .63,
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
