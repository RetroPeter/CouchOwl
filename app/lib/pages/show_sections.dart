import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import 'person_panel.dart';
import 'play_actions.dart';
import 'title_parts.dart';
import 'title_tabs.dart';

/// Unterer Teil der Serienseite: Staffeln mit Folgen, darunter „Über die Serie“ mit der
/// vollen Handlung und der Besetzung (auf dem Handy als Reihe wie bei Filmen, sonst als
/// Raster). Die Pille darüber springt zu den
/// Abschnitten; „Extras“ zeigt bei den Staffeln die Extras statt der Folgen.
class ShowSections extends StatefulWidget {
  const ShowSections(
    this.title, {
    super.key,
    required this.library,
    required this.actions,
    this.phone = false,
  });

  final TitleDetail title;

  /// Handy: kleinere Überschriften, Rand von 20 innen, Besetzung als Reihe bis zum Rand
  final bool phone;
  final List<TitleSummary> library;
  final TitleActions actions;

  @override
  State<ShowSections> createState() => _ShowSectionsState();
}

class _ShowSectionsState extends State<ShowSections> {
  final _seasons = GlobalKey<SeasonsState>();
  final _about = GlobalKey();
  final _cast = GlobalKey();
  int _tab = 0;

  void _jump(GlobalKey key) {
    if (key.currentContext case final target?) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final title = widget.title;
    // Folgen, Übersicht, Besetzung; Extras nur, wenn es welche gibt
    final targets = [
      (l.tabEpisodes, _seasons),
      (l.tabOverview, _about),
      (l.tabCast, _cast),
      if (title.extras.isNotEmpty) (l.tabExtras, _seasons),
    ];
    final phone = widget.phone;
    final side = EdgeInsets.symmetric(horizontal: phone ? 20 : 0);
    Widget padded(Widget child) => Padding(padding: side, child: child);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        padded(
          Align(
            alignment: Alignment.centerLeft,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: PillTabs(
                labels: [for (final (label, _) in targets) label],
                selected: _tab,
                onSelect: (i) {
                  setState(() => _tab = i);
                  if (i == 3) _seasons.currentState?.showExtras();
                  _jump(targets[i].$2);
                },
              ),
            ),
          ),
        ),
        SizedBox(height: phone ? 20 : 28),
        padded(Seasons(title, key: _seasons, actions: widget.actions)),
        SizedBox(height: phone ? 28 : 40),
        padded(
          Divider(color: context.skin.text.withValues(alpha: .08), height: 1),
        ),
        SizedBox(height: phone ? 24 : 32),
        padded(
          Text(
            l.aboutShow,
            key: _about,
            style: TextStyle(
              fontSize: phone ? 19 : 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (title.plot case final plot?) ...[
          SizedBox(height: phone ? 14 : 20),
          padded(
            phone
                ? Text(
                    l.plotHeading,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : RowHeading(l.plotHeading),
          ),
          const SizedBox(height: 10),
          padded(
            Text(
              plot,
              style: TextStyle(
                fontSize: phone ? 14 : 15,
                height: phone ? 1.55 : 1.6,
                color: context.skin.body,
              ),
            ),
          ),
        ],
        SizedBox(height: phone ? 20 : 28),
        padded(
          phone
              ? Text(
                  l.tabCast,
                  key: _cast,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                )
              : RowHeading(l.tabCast, key: _cast),
        ),
        SizedBox(height: phone ? 12 : 14),
        // Auf dem Handy die Reihe wie bei Filmen; sonst das Raster, das „Alle anzeigen“
        // hier ganz aufklappt (die Serie hat keinen Reiter „Besetzung“)
        if (phone && title.cast.isNotEmpty)
          PhoneCast(title, library: widget.library)
        else
          // Ohne Abgleich zeigt sie blasse Platzhalter
          padded(CastSection(title, library: widget.library)),
      ],
    );
  }
}
