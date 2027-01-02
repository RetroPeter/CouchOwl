import 'package:flutter/material.dart';

import '../core/library_query.dart';
import '../core/media.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/seen_badge.dart';
import 'home_sections.dart';

typedef GridSpec = ({
  int columns,
  double rowExtent,
  double crossGap,
  double mainGap,
});

/// Platz rechts neben einem Raster für die Buchstabenleiste
double letterGutter({required bool phone}) => phone ? 14 : 40;

/// Raster der Bibliothek: auf dem Handy drei Spalten, sonst so viele, wie mit höchstens
/// 190 breiten Plakaten passen. Raster und Sprung zu einem Buchstaben rechnen damit gleich.
GridSpec libraryGrid(double width, {required bool phone}) {
  final crossGap = phone ? 10.0 : 18.0;
  final columns = phone
      ? 3
      : ((width + crossGap) / (190 + crossGap)).ceil().clamp(2, 12);
  final cell = (width - crossGap * (columns - 1)) / columns;
  return (
    columns: columns,
    // Plakat im Format 2:3, darunter Titel und Jahr
    rowExtent: cell * 1.5 + (phone ? 40 : 46),
    crossGap: crossGap,
    mainGap: phone ? 14 : 22,
  );
}

/// Überschrift, Filter und Sortierung über dem Raster.
class LibraryHeader extends StatelessWidget {
  const LibraryHeader({
    super.key,
    required this.heading,
    required this.query,
    required this.titles,
    required this.count,
    required this.layout,
    this.onSearch,
  });

  /// Öffnet die Suche über alles (Knopf im Kopf am Handy)
  final VoidCallback? onSearch;

  /// Wie viele Titel nach den Filtern bleiben, ausgeschrieben („8 Filme“)
  final String count;
  final Layout layout;

  final String heading;
  final LibraryQuery query;

  /// Alle Titel dieser Ansicht, ungefiltert: daraus entstehen Genres und Jahrzehnte
  final List<TitleSummary> titles;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final genres = {for (final t in titles) ...t.genres}.toList()..sort();
    final decades = {for (final t in titles) ?LibraryQuery.decadeOf(t)}.toList()
      ..sort((a, b) => b.compareTo(a));
    final sortNames = {
      LibrarySort.added: l.sortAdded,
      LibrarySort.title: l.sortTitle,
      LibrarySort.year: l.sortYear,
    };
    final phone = layout == Layout.phone;
    final edge = EdgeInsets.symmetric(horizontal: layout.edge);
    final sortMenu = PopupMenuButton<LibrarySort>(
      tooltip: phone ? l.sortAndView : '',
      color: skin.panel,
      initialValue: query.sort,
      onSelected: (s) => query.sort = s,
      itemBuilder: (_) => [
        for (final MapEntry(:key, :value) in sortNames.entries)
          PopupMenuItem(value: key, child: Text(value)),
      ],
      child: phone
          ? const _Round(Icons.more_horiz)
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l.sortBy(sortNames[query.sort]!),
                    style: TextStyle(fontSize: 14, color: skin.body),
                  ),
                  Icon(Icons.arrow_drop_down, size: 20, color: skin.body),
                ],
              ),
            ),
    );
    final pills = [
      FilterPill(
        l.filterAll,
        active: query.isAll,
        onTap: query.clearFilters,
        compact: phone,
      ),
      FilterPill(
        l.filterUnseen,
        active: query.unseen,
        onTap: () => query.unseen = !query.unseen,
        compact: phone,
      ),
      FilterPill(
        '4K',
        active: query.only4k,
        onTap: () => query.only4k = !query.only4k,
        compact: phone,
      ),
      _MenuPill<String>(
        label: query.genre ?? l.filterGenre,
        active: query.genre != null,
        all: l.filterAll,
        values: genres,
        name: (g) => g,
        onSelected: (g) => query.genre = g,
        compact: phone,
      ),
      _MenuPill<int>(
        label: query.decade == null
            ? l.filterDecade
            : l.decadeName('${query.decade}'),
        active: query.decade != null,
        all: l.filterAll,
        values: decades,
        name: (d) => l.decadeName('$d'),
        onSelected: (d) => query.decade = d,
        compact: phone,
      ),
      FilterPill(
        l.filterNoMetadata,
        active: query.noMetadata,
        onTap: () => query.noMetadata = !query.noMetadata,
        compact: phone,
      ),
    ];
    if (phone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: edge,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    heading,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.5,
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: l.navSearch,
                  child: InkWell(
                    onTap: onSearch,
                    customBorder: const CircleBorder(),
                    child: const _Round(Icons.search),
                  ),
                ),
                const SizedBox(width: 8),
                sortMenu,
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Die Filter laufen wie im Entwurf über den rechten Rand hinaus
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: edge,
            child: Row(
              children: [
                for (final (i, pill) in pills.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  pill,
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: edge,
            child: Text(
              '$count · ${sortNames[query.sort]}',
              style: TextStyle(fontSize: 12, color: skin.muted),
            ),
          ),
        ],
      );
    }
    // Die Sortierung steht wie im Entwurf am rechten Rand
    return Padding(
      padding: edge,
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Text(
                    heading,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.6,
                    ),
                  ),
                ),
                ...pills,
              ],
            ),
          ),
          const SizedBox(width: 12),
          sortMenu,
        ],
      ),
    );
  }
}

/// Runder Knopf im Kopf der Handy-Ansicht.
class _Round extends StatelessWidget {
  const _Round(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: skin.text.withValues(alpha: .08),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 18, color: skin.text),
    );
  }
}

/// Filterknopf in Kapselform; der gewählte ist hell ausgefüllt.
class FilterPill extends StatelessWidget {
  const FilterPill(
    this.label, {
    super.key,
    required this.active,
    required this.onTap,
    this.menu = false,
    this.compact = false,
  });

  /// Kleiner, für das Handy
  final bool compact;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  /// Mit kleinem Pfeil: öffnet eine Auswahl
  final bool menu;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final color = active ? skin.background : skin.text;
    return Material(
      color: active ? skin.text : skin.text.withValues(alpha: .08),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: compact ? 34 : 40,
          padding: EdgeInsets.only(
            left: compact ? 14 : 16,
            right: menu ? 8 : (compact ? 14 : 16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: compact ? 13 : 14,
                  fontWeight: compact
                      ? FontWeight.w800
                      : (active ? FontWeight.w700 : FontWeight.w600),
                  color: color,
                ),
              ),
              if (menu) Icon(Icons.arrow_drop_down, size: 20, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// Filterknopf mit Auswahl; der erste Eintrag hebt den Filter auf.
class _MenuPill<T> extends StatelessWidget {
  const _MenuPill({
    required this.label,
    required this.active,
    required this.all,
    required this.values,
    required this.name,
    required this.onSelected,
    required this.compact,
  });

  final bool compact;
  final String label;
  final bool active;
  final String all;
  final List<T> values;
  final String Function(T) name;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<(T?,)>(
    tooltip: '',
    color: context.skin.panel,
    // In einem Tupel: Sonst wäre „kein Filter“ (null) nicht von „Menü geschlossen“ zu
    // unterscheiden
    onSelected: (choice) => onSelected(choice.$1),
    itemBuilder: (_) => [
      PopupMenuItem(value: (null,), child: Text(all)),
      for (final value in values)
        PopupMenuItem(value: (value,), child: Text(name(value))),
    ],
    // Der Knopf selbst reagiert nicht: Das Menü fängt den Tipp ab
    child: IgnorePointer(
      child: FilterPill(
        label,
        active: active,
        onTap: () {},
        menu: true,
        compact: compact,
      ),
    ),
  );
}

/// Das Raster als Sliver: baut nur, was zu sehen ist.
class LibraryGrid extends StatelessWidget {
  const LibraryGrid({
    super.key,
    required this.titles,
    required this.grid,
    required this.compact,
    required this.onOpen,
  });

  final List<TitleSummary> titles;
  final GridSpec grid;

  /// Kleinere Schrift und Ecken, für das Handy
  final bool compact;
  final ValueChanged<TitleSummary> onOpen;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final showQuality = context.app.settings.qualityBadge;
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: grid.columns,
        mainAxisSpacing: grid.mainGap,
        crossAxisSpacing: grid.crossGap,
        mainAxisExtent: grid.rowExtent,
      ),
      itemCount: titles.length,
      itemBuilder: (context, i) {
        final title = titles[i];
        return Semantics(
          button: true,
          label: title.title,
          excludeSemantics: true,
          child: InkWell(
            onTap: () => onOpen(title),
            borderRadius: BorderRadius.circular(compact ? 12 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(compact ? 12 : 16),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PosterOrName(title),
                        if (title.quality case final quality? when showQuality)
                          Positioned(
                            left: compact ? 6 : 8,
                            top: compact ? 6 : 8,
                            child: Container(
                              height: compact ? 20 : 22,
                              padding: EdgeInsets.symmetric(
                                horizontal: compact ? 6 : 7,
                              ),
                              decoration: ShapeDecoration(
                                color: skin.background.withValues(alpha: .75),
                                shape: const StadiumBorder(),
                              ),
                              child: Center(
                                widthFactor: 1,
                                child: Text(
                                  quality,
                                  style: TextStyle(
                                    fontSize: compact ? 10 : 11,
                                    fontWeight: FontWeight.w800,
                                    color: skin.text,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (title.seen)
                          Positioned(
                            right: compact ? 6 : 8,
                            top: compact ? 6 : 8,
                            child: SeenBadge(size: compact ? 20 : 24),
                          ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: compact ? 6 : 8),
                Text(
                  title.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 13 : 14,
                    fontWeight: compact ? FontWeight.w800 : FontWeight.w700,
                  ),
                ),
                Text(
                  title.year?.toString() ?? '',
                  style: TextStyle(
                    fontSize: compact ? 11 : 12,
                    color: skin.muted,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Buchstabenleiste am rechten Rand. Zeigt nur Buchstaben, die vorkommen.
class LetterBar extends StatelessWidget {
  const LetterBar({
    super.key,
    required this.letters,
    required this.onLetter,
    this.compact = false,
  });

  /// Schmal und in der Akzentfarbe, für das Handy
  final bool compact;
  final List<String> letters;
  final ValueChanged<String> onLetter;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final letter in letters)
          Semantics(
            button: true,
            label: context.l.jumpToLetter(letter),
            excludeSemantics: true,
            child: InkWell(
              onTap: () => onLetter(letter),
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: compact ? 20 : 26,
                height: compact ? 14 : 20,
                child: Center(
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontSize: compact ? 9 : 11,
                      fontWeight: compact ? FontWeight.w800 : FontWeight.w700,
                      color: compact ? skin.accent : skin.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
