import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'match_page.dart';
import 'settings_page.dart';

/// Eine Zeile alt → neu; schmal untereinander
class RenameRow extends StatelessWidget {
  const RenameRow(this.old, this.name, this.phone, {super.key});

  final String old;
  final String name;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final before = Text(
      old,
      style: TextStyle(
        fontSize: 14,
        color: skin.muted,
        decoration: TextDecoration.lineThrough,
        decorationColor: skin.muted,
      ),
    );
    final after = Text(name, style: TextStyle(fontSize: 14, color: skin.text));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: skin.line)),
      ),
      child: phone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [before, const SizedBox(height: 2), after],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: before),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text('→', style: TextStyle(color: skin.accent)),
                ),
                Expanded(child: after),
              ],
            ),
    );
  }
}

/// Fortschritt der Suche oder eines Laufs
class RenameProgress extends StatelessWidget {
  const RenameProgress(
    this.state,
    this.done,
    this.total, {
    this.title,
    this.hint,
    super.key,
  });

  final String state;
  final int done;
  final int total;
  final String? title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return SettingCard(
      children: [
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            children: [
              if (title case final title?)
                TextSpan(
                  text: '$title  ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: skin.text,
                  ),
                ),
              TextSpan(text: state),
            ],
          ),
          style: TextStyle(fontSize: 15, color: skin.muted),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            minHeight: 8,
            value: total > 0 ? done / total : null,
            color: skin.fill,
            backgroundColor: skin.line,
          ),
        ),
        if (hint case final hint?) ...[
          const SizedBox(height: 10),
          Text(hint, style: TextStyle(fontSize: 13, color: skin.muted)),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Kleine Überschrift in Großbuchstaben
class RenameCaption extends StatelessWidget {
  const RenameCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.6,
      color: context.skin.muted,
    ),
  );
}

/// Schild wie „Film · 4 Dateien“ oder „Gleicher Name“
class RenameTag extends StatelessWidget {
  const RenameTag(this.text, {this.warn = false, super.key});

  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: ShapeDecoration(
        color: (warn ? skin.accent : skin.text).withValues(
          alpha: warn ? .16 : .08,
        ),
        shape: const StadiumBorder(),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: warn ? skin.accent : skin.body,
        ),
      ),
    );
  }
}

/// Hinweis im Kasten
class RenameNote extends StatelessWidget {
  const RenameNote(this.text, {this.warn = false, super.key});

  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: (warn ? skin.accent : skin.text).withValues(
          alpha: warn ? .14 : .05,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          height: 1.5,
          color: warn ? skin.text : skin.muted,
        ),
      ),
    );
  }
}

/// Was nicht umbenannt wird, mit Grund; doppelt Abgeglichenes mit „Selbst suchen“
class RenameSkipped extends StatelessWidget {
  const RenameSkipped(
    this.skipped,
    this.unmatched, {
    required this.shown,
    super.key,
  });

  final List<Json> skipped;
  final int unmatched;

  /// So viele Einträge stehen in der Liste
  final int shown;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    (String, String) text(Json s) {
      final title = s['title'] as String;
      final path = s['path'] as String;
      return switch (s['reason']) {
        'same_name' => (l.renameReasonSameName, l.renameSameName(title, path)),
        'duplicate' => (
          l.renameReasonDuplicate,
          l.renameDuplicate(title, path, s['other'] as String? ?? ''),
        ),
        'episode_kept' => (
          l.renameReasonEpisodeKept,
          l.renameEpisodeKept(title, path.split('/').last),
        ),
        'playing' => (l.renameReasonPlaying, l.renamePlaying(title)),
        'no_year' => (l.renameReasonNoYear, l.renameNoYear(title)),
        'no_end' => (l.renameReasonNoEnd, l.renameNoEnd(title)),
        'bad_name' => (l.renameReasonBadName, l.renameBadName(title)),
        _ => (l.renameReasonStale, l.renameStale(path)),
      };
    }

    final style = TextStyle(fontSize: 14, color: skin.body);
    Widget link(String label, VoidCallback onTap) => InkWell(
      onTap: onTap,
      child: Text(label, style: TextStyle(fontSize: 14, color: skin.accent)),
    );
    return SettingCard(
      children: [
        const SizedBox(height: 10),
        RenameCaption(l.renameSkippedTitle(skipped.length)),
        const SizedBox(height: 6),
        for (final s in skipped.take(shown))
          RenameLine(
            text(s).$1,
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                Text(text(s).$2, style: style),
                if (s['reason'] == 'duplicate')
                  link(
                    l.reviewSearch,
                    () => openMatch(context, [s['id'] as int]),
                  ),
              ],
            ),
          ),
        if (skipped.length > shown)
          Text(
            l.renameMoreEntries(skipped.length - shown),
            style: TextStyle(fontSize: 13, color: skin.muted),
          ),
        if (unmatched > 0)
          RenameLine(
            l.renameReasonUnmatched,
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${l.renameUnmatched(unmatched)} ', style: style),
                link(
                  l.reviewTitle,
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          const SettingsAreaPage(SettingsArea.review),
                    ),
                  ),
                ),
              ],
            ),
            warn: false,
          ),
        const SizedBox(height: 10),
      ],
    );
  }
}

/// Sammelordner beim Auflösen: wird gelöscht oder bleibt, und warum
class RenameCollections extends StatelessWidget {
  const RenameCollections(this.collections, {super.key});

  final List<Json> collections;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final style = TextStyle(fontSize: 14, color: skin.body);
    String left(Json c) {
      final names = [for (final n in c['left'] as List) '„$n“'];
      final more = (c['left_count'] as int) - names.length;
      return [names.join(', '), if (more > 0) l.renameAndMore(more)].join(' ');
    }

    return SettingCard(
      children: [
        const SizedBox(height: 10),
        RenameCaption(l.renameCollectionsTitle(collections.length)),
        const SizedBox(height: 6),
        for (final c in collections)
          if ((c['left'] as List).isEmpty)
            RenameLine(
              l.renameCollectionGone,
              Text(
                l.renameCollectionGoneText(c['path'] as String),
                style: style,
              ),
              warn: false,
            )
          else if (c['titles'] == 0)
            RenameLine(
              l.renameCollectionKept,
              Text(
                l.renameCollectionHeld(
                  c['path'] as String,
                  (c['left'] as List).first as String,
                ),
                style: style,
              ),
            )
          else
            RenameLine(
              l.renameCollectionKept,
              Text(
                l.renameCollectionLeft(c['path'] as String, left(c)),
                style: style,
              ),
            ),
        const SizedBox(height: 10),
      ],
    );
  }
}

/// Eine Zeile mit Schild vorn
class RenameLine extends StatelessWidget {
  const RenameLine(this.tag, this.child, {this.warn = true, super.key});

  final String tag;
  final Widget child;
  final bool warn;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RenameTag(tag, warn: warn),
        const SizedBox(width: 10),
        Expanded(child: child),
      ],
    ),
  );
}
