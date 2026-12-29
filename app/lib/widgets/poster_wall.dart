import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/skin.dart';

/// Hintergrund der Anmeldeseite: schräge Wand aus Plakaten der eigenen Bibliothek,
/// gleichmäßig abgedunkelt, unten ein Verlauf für die Fußzeile. Ohne Bilder nur die Grundfarbe.
class PosterWall extends StatelessWidget {
  const PosterWall({super.key, required this.images});

  /// Vollständige Adressen der Plakate. Der Server liefert sie ohne Titel.
  final List<String> images;

  @override
  Widget build(BuildContext context) {
    final background = context.skin.background;
    if (images.isEmpty) return ColoredBox(color: background);
    return ColoredBox(
      color: background,
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 600;
          final (width, height, gap) = wide
              ? (170.0, 255.0, 16.0)
              : (120.0, 180.0, 12.0);
          // Gedreht braucht die Wand mehr Fläche als der Bildschirm
          final side = box.maxWidth + box.maxHeight;
          final columns = (side / (width + gap)).ceil() + 1;
          final rows = (side / (height + gap)).ceil();
          return Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(
                child: OverflowBox(
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: Transform.rotate(
                    angle: -9 * math.pi / 180,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var row = 0; row < rows; row++)
                          Padding(
                            padding: EdgeInsets.only(bottom: gap),
                            // Jede zweite Reihe um ein halbes Plakat versetzt
                            child: Transform.translate(
                              offset: Offset(row.isOdd ? -width / 2 : 0, 0),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (
                                    var column = 0;
                                    column < columns;
                                    column++
                                  )
                                    Padding(
                                      padding: EdgeInsets.only(right: gap),
                                      child: _Poster(
                                        // Versetzt durchzählen, damit gleiche Plakate
                                        // nicht nebeneinander oder untereinander stehen
                                        images[(row * columns * 5 +
                                                column * 5 +
                                                row * 3) %
                                            images.length],
                                        width: width,
                                        height: height,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: background.withValues(alpha: .5),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: const Alignment(0, .55),
                    colors: [background, background.withValues(alpha: 0)],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster(this.url, {required this.width, required this.height});

  final String url;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: Image.network(
      url,
      width: width,
      height: height,
      fit: BoxFit.cover,
      // Nur so groß laden, wie die Wand es zeigt
      cacheWidth: (width * 2).round(),
      excludeFromSemantics: true,
      // Halb durchscheinend, ohne für jedes Plakat eine eigene Ebene anzulegen
      color: const Color(0x8CFFFFFF),
      colorBlendMode: BlendMode.modulate,
      errorBuilder: (_, _, _) => SizedBox(width: width, height: height),
    ),
  );
}
