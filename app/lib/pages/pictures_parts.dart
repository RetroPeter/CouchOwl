import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';

/// Vorschau eines Bilds einer Quelle, ausgeliefert vom eigenen Server.
String picturePreview(Json picture) =>
    '/meta/image?url=${Uri.encodeQueryComponent(picture['preview'] as String)}';

String pictureLanguage(BuildContext context, Json picture) =>
    switch (picture['language']) {
      'de' => context.l.languageGerman,
      'en' => context.l.languageEnglish,
      null => context.l.picturesTextless,
      final String other => other,
      _ => '',
    };

String pictureSource(Json picture) => switch (picture['source']) {
  'tvdb' => 'TheTVDB',
  'fanart' => 'fanart.tv',
  _ => 'TMDB',
};

/// Seitenverhältnis der Kacheln für Logos (sie sind meist etwa 2,5-mal so breit wie hoch)
const logoRatio = 2.4;

/// Ein Logo auf Karos: So sieht man, wo es durchsichtig ist.
class LogoOnChecker extends StatelessWidget {
  const LogoOnChecker(this.path, {super.key});

  final String path;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Checker(),
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: ApiImage(path, fit: BoxFit.contain),
    ),
  );
}

class _Checker extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const cell = 8.0;
    final dark = Paint()..color = const Color(0xFF1F2024);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF2A2B30),
    );
    for (var y = 0; y * cell < size.height; y++) {
      for (var x = y.isEven ? 0 : 1; x * cell < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), dark);
      }
    }
  }

  @override
  bool shouldRepaint(_Checker old) => false;
}

/// Eine Kachel der Bildauswahl: das Bild, darunter eine oder zwei Zeilen.
class PictureTile extends StatelessWidget {
  const PictureTile({
    super.key,
    required this.ratio,
    required this.child,
    required this.line,
    this.badge,
    this.selected = false,
    this.onTap,
  });

  /// Seitenverhältnis des Bilds: Cover 2:3, Hintergrundbild 16:9
  final double ratio;
  final Widget child;
  final String line;

  /// Schildchen oben links („Aktuell“)
  final String? badge;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: ratio,
          child: Material(
            color: skin.text.withValues(alpha: .06),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: selected
                  ? BorderSide(color: skin.accent, width: 3)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  child,
                  if (badge case final badge?)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        height: 24,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        decoration: ShapeDecoration(
                          color: Colors.black.withValues(alpha: .75),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          badge,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  if (selected)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: skin.fill,
                        child: Icon(Icons.check, size: 18, color: skin.onFill),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          line,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: skin.muted),
        ),
      ],
    );
  }
}

/// Rechte Spalte der Bildauswahl: das gewählte Bild mit seinen Angaben, der Hinweis auf
/// die Sperre und die Knöpfe. Schmal bleiben nur Hinweis und Knöpfe.
class PictureChoice extends StatelessWidget {
  const PictureChoice({
    super.key,
    required this.picked,
    required this.wide,
    required this.backdrop,
    this.logo = false,
    required this.error,
    required this.onApply,
    required this.onCancel,
    this.saved = false,
  });

  /// Es ist schon etwas gespeichert: Der zweite Knopf schließt dann nur noch
  final bool saved;

  final Json? picked;
  final bool wide;
  final bool backdrop;
  final bool logo;
  final String? error;
  final VoidCallback? onApply;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final picked = this.picked;
    final ratio = logo ? logoRatio : (backdrop ? 16 / 9 : 2 / 3);
    final info = [
      if (wide) ...[
        Text(
          l.picturesYourChoice,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        if (picked != null)
          Center(
            child: SizedBox(
              width: backdrop || logo ? 280 : 200,
              child: AspectRatio(
                aspectRatio: ratio,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: logo
                      ? LogoOnChecker(picturePreview(picked))
                      : ApiImage(picturePreview(picked)),
                ),
              ),
            ),
          )
        else
          Text(
            l.picturesPickOne,
            style: TextStyle(fontSize: 13, color: skin.muted),
          ),
        const SizedBox(height: 14),
        if (picked != null)
          for (final (name, value) in [
            (l.picturesLanguage, pictureLanguage(context, picked)),
            (l.picturesSize, '${picked['width']} × ${picked['height']}'),
            (l.picturesSource, pictureSource(picked)),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 80,
                    child: Text(
                      name,
                      style: TextStyle(fontSize: 13, color: skin.muted),
                    ),
                  ),
                  Text(value, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
        const SizedBox(height: 14),
      ],
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFC46B).withValues(alpha: .14),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.lock_outline, size: 16),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l.picturesLockNote,
                style: const TextStyle(fontSize: 13, height: 1.45),
              ),
            ),
          ],
        ),
      ),
      if (error case final error?)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(error, style: const TextStyle(color: Color(0xFFE5484D))),
        ),
    ];
    final buttons = [
      FilledButton(
        onPressed: onApply,
        child: Text(
          logo
              ? l.picturesApplyLogo
              : (backdrop ? l.picturesApplyBackdrop : l.picturesApply),
        ),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: onCancel,
        child: Text(saved ? l.picturesDone : l.cancel),
      ),
    ];
    // Breit: Die Angaben scrollen, die Knöpfe bleiben unten immer sichtbar
    if (wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: info,
              ),
            ),
          ),
          const SizedBox(height: 12),
          ...buttons,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [...info, const SizedBox(height: 12), ...buttons],
    );
  }
}
