import 'package:flutter/material.dart';

import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';
import 'match_page.dart';

/// Ein Feld im Vergleich: jetzt und neu als Text; `null` = die Quelle weiß nichts dazu.
typedef MatchRow = ({String field, String label, String now, String? next});

class SourceChip extends StatelessWidget {
  const SourceChip(
    this.name, {
    super.key,
    required this.on,
    this.failed = false,
  });

  final String name;
  final bool on;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: ShapeDecoration(
        color: (on ? skin.accent : skin.text).withValues(alpha: on ? .16 : .06),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: failed
                  ? const Color(0xFFE5484D)
                  : on
                  ? const Color(0xFF6FE0A0)
                  : skin.muted,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            name,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: on ? skin.text : skin.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bild einer Quelle, durch den eigenen Server gereicht.
class RemoteImage extends StatelessWidget {
  const RemoteImage(this.url, {super.key});

  final String url;

  @override
  Widget build(BuildContext context) =>
      ApiImage('/meta/image?url=${Uri.encodeQueryComponent(url)}');
}

class MatchHit extends StatelessWidget {
  const MatchHit(
    this.candidate, {
    super.key,
    required this.selected,
    required this.exact,
    required this.sameTitleOnly,
    required this.onTap,
  });

  final MatchCandidate candidate;
  final bool selected;
  final bool exact;
  final bool sameTitleOnly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? skin.accent.withValues(alpha: .14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 56,
                    height: 84,
                    child: candidate.image == null
                        ? ColoredBox(color: skin.text.withValues(alpha: .08))
                        : RemoteImage(candidate.image!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        candidate.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          ?candidate.year?.toString(),
                          sourceName(candidate.source),
                        ].join(' · '),
                        style: TextStyle(fontSize: 12, color: skin.muted),
                      ),
                      const SizedBox(height: 4),
                      if (exact)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: ShapeDecoration(
                            color: const Color(
                              0xFF6FE0A0,
                            ).withValues(alpha: .18),
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            l.matchExact,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      else if (sameTitleOnly)
                        Text(
                          l.matchTitleOnly,
                          style: TextStyle(fontSize: 11, color: skin.muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CompareRow extends StatelessWidget {
  const CompareRow(
    this.row, {
    super.key,
    required this.source,
    required this.locked,
    required this.taken,
    required this.newImage,
    required this.onChanged,
    required this.stacked,
    this.onPickImage,
  });

  /// Bei Cover und Hintergrundbild: öffnet die Bildauswahl für dieses Feld
  final VoidCallback? onPickImage;

  final MatchRow row;
  final String source;
  final bool locked;
  final bool taken;
  final String? newImage;
  final ValueChanged<bool> onChanged;

  /// Auf dem Handy stehen „Jetzt“ und „Neu“ untereinander
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final dash = l.unknownValue;
    final muted = TextStyle(fontSize: 13, color: skin.muted);
    final nowText = Text(
      row.now.isEmpty ? dash : row.now,
      maxLines: 5,
      overflow: TextOverflow.ellipsis,
      style: row.now.isEmpty ? muted : const TextStyle(fontSize: 13),
    );
    final now = onPickImage == null
        ? nowText
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              nowText,
              TextButton.icon(
                onPressed: onPickImage,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: Text(l.picturesTitle),
              ),
            ],
          );
    final next = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (newImage case final image?)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: row.field == 'cover' ? 84 : 168,
                height: row.field == 'cover' ? 126 : 94,
                // Ein Klick auf das Bild öffnet die Auswahl aller Bilder
                child: InkWell(onTap: onPickImage, child: RemoteImage(image)),
              ),
            ),
          )
        else
          Text(
            row.next ?? dash,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: locked || row.next == null
                ? muted
                : const TextStyle(fontSize: 13),
          ),
        if (locked) Text(l.matchLocked, style: muted.copyWith(fontSize: 12)),
      ],
    );
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            row.label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
        if (locked) ...[
          const SizedBox(width: 6),
          Icon(Icons.lock, size: 14, color: skin.muted),
        ],
      ],
    );
    final check = Checkbox(
      value: taken && !locked,
      onChanged: locked || row.next == null
          ? null
          : (v) => onChanged(v ?? false),
      semanticLabel: l.matchTake(row.label),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: stacked
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                check,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      label,
                      const SizedBox(height: 4),
                      Text(l.matchNow, style: muted.copyWith(fontSize: 11)),
                      now,
                      const SizedBox(height: 6),
                      Text(
                        l.matchNewFrom(source),
                        style: muted.copyWith(fontSize: 11),
                      ),
                      next,
                    ],
                  ),
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                check,
                SizedBox(
                  width: 150,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: label,
                  ),
                ),
                Expanded(
                  flex: 36,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12, right: 12),
                    child: now,
                  ),
                ),
                Expanded(
                  flex: 42,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: next,
                  ),
                ),
              ],
            ),
    );
  }
}

/// Suchfeld der Abgleich-Fenster; Enter sucht
class MatchSearchField extends StatelessWidget {
  const MatchSearchField(
    this.controller, {
    super.key,
    required this.onSearch,
    this.hint,
  });

  final TextEditingController controller;
  final VoidCallback onSearch;
  final String? hint;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    textInputAction: TextInputAction.search,
    onSubmitted: (_) => onSearch(),
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search, size: 20),
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: context.skin.text.withValues(alpha: .07),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: BorderSide.none,
      ),
    ),
  );
}

/// Rahmen der Abgleich-Fenster für Titel und Alben: Kopf, Fortschritt, Fehler, links die
/// Treffer und rechts der Vergleich (schmal untereinander), unten die Knöpfe.
class MatchFrame extends StatelessWidget {
  const MatchFrame({
    super.key,
    required this.wide,
    required this.busy,
    required this.error,
    required this.maxHeight,
    required this.hitsWidth,
    required this.header,
    required this.hits,
    required this.compare,
    required this.footer,
  });

  final bool wide;
  final bool busy;
  final Object? error;
  final double maxHeight;
  final double hitsWidth;
  final Widget header;
  final Widget hits;
  final Widget compare;
  final Widget footer;

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: EdgeInsets.all(wide ? 40 : 10),
    backgroundColor: context.skin.panel,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    clipBehavior: Clip.antiAlias,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 1300, maxHeight: maxHeight),
      child: Column(
        children: [
          header,
          if (busy) const LinearProgressIndicator(minHeight: 2),
          if (error case final error?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Text(
                errorText(context, error),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: hitsWidth,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(18),
                          child: hits,
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(6, 18, 24, 18),
                          child: compare,
                        ),
                      ),
                    ],
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [hits, const SizedBox(height: 18), compare],
                    ),
                  ),
          ),
          footer,
        ],
      ),
    ),
  );
}
