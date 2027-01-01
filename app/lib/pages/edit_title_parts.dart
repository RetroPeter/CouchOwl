import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';
import 'match_page.dart' show sourceName;
import 'pictures_page.dart';
import 'rating_text.dart';

/// „Aus dem Abgleich · nur sperren“: Bilder, Besetzung und Bewertungen, wie sie gerade
/// sind, je mit Schloss. Die Bilder wählt die bekannte Bildauswahl.
class EditFromMatch extends StatelessWidget {
  const EditFromMatch(
    this.title, {
    required this.lock,
    required this.onPictures,
    super.key,
  });

  final TitleDetail title;

  /// Das Schloss eines Felds, wie es der Dialog führt
  final Widget Function(String field) lock;

  /// Nach der Bildauswahl: `true`, wenn dort gespeichert wurde
  final ValueChanged<bool> onPictures;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final t = title;
    final muted = TextStyle(fontSize: 13, color: skin.muted);
    final phone = MediaQuery.sizeOf(context).width < 600;

    Future<void> pick({bool backdrop = false, bool logo = false}) async {
      onPictures(
        await openPictures(context, t, backdrop: backdrop, logo: logo),
      );
    }

    /// Vorschau und Herkunft eines Bilds
    List<Widget> image({
      required bool has,
      required String? file,
      required String path,
      required double width,
      required double height,
      required VoidCallback onPick,
    }) => [
      if (has)
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: width,
            height: height,
            child: ApiImage(path, fit: BoxFit.cover),
          ),
        ),
      Text(
        !has
            ? l.editNoImage
            : file != null
            ? l.editImageFile(file)
            : l.editImageNet,
        style: muted,
      ),
      OutlinedButton(onPressed: onPick, child: Text(l.picturesTitle)),
    ];

    final actors = [
      for (final p in t.people)
        if (p.kind == 'actor') p.name,
    ];
    final ratings = sortedRatings(t.ratings);
    final rows = <(String, String, List<Widget>)>[
      (
        'cover',
        l.fieldCover,
        image(
          has: t.hasPoster,
          file: t.posterFile,
          path: t.posterPath,
          width: 44,
          height: 66,
          onPick: pick,
        ),
      ),
      (
        'backdrop',
        l.fieldBackdrop,
        image(
          has: t.hasBackdrop,
          file: t.backdropFile,
          path: t.backdropPath,
          width: 96,
          height: 54,
          onPick: () => pick(backdrop: true),
        ),
      ),
      (
        'logo',
        l.fieldLogo,
        image(
          has: t.hasLogo,
          file: t.logoFile,
          path: t.logoPath,
          width: 96,
          height: 34,
          onPick: () => pick(logo: true),
        ),
      ),
      (
        'cast',
        l.tabCast,
        [
          if (t.people.isEmpty)
            Text(l.editNothing, style: muted)
          else ...[
            Text(
              l.editPeople(t.people.length),
              style: TextStyle(fontSize: 14, color: skin.body),
            ),
            if (actors.isNotEmpty)
              Text(
                '${actors.take(3).join(', ')}${actors.length > 3 ? ' …' : ''}',
                style: muted,
              ),
          ],
        ],
      ),
      (
        'ratings',
        l.fieldRatings,
        [
          if (ratings.isEmpty) Text(l.editNothing, style: muted),
          for (final e in ratings.entries)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: ShapeDecoration(
                color: skin.text.withValues(alpha: .08),
                shape: const StadiumBorder(),
              ),
              child: Text(
                '${sourceName(e.key)} ${ratingText(e.key, e.value)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: skin.body,
                ),
              ),
            ),
        ],
      ),
      if (t.isShow) ('episodes', l.fieldEpisodes, const <Widget>[]),
    ];

    Widget row((String, String, List<Widget>) entry, bool first) {
      final (field, label, value) = entry;
      final name = Text(
        label,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      );
      final shown = Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: value,
      );
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: skin.line)),
        ),
        child: phone
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: name),
                      lock(field),
                    ],
                  ),
                  if (value.isNotEmpty) shown,
                ],
              )
            : Row(
                children: [
                  SizedBox(width: 150, child: name),
                  Expanded(child: shown),
                  lock(field),
                ],
              ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Text(
          l.editFromMatch,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
            color: skin.muted,
          ),
        ),
        const SizedBox(height: 4),
        Text(l.editFromMatchHint, style: muted.copyWith(height: 1.5)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: skin.text.withValues(alpha: .05),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, entry) in rows.indexed) row(entry, i == 0),
            ],
          ),
        ),
      ],
    );
  }
}
