import 'package:flutter/material.dart';

import '../core/media.dart';
import 'api_image.dart';

/// Der Name eines Titels im Kopf seiner Seite: das Logo, wenn es eins gibt, sonst die
/// Titelschrift ([text]). Lädt das Logo nicht, bleibt die Schrift.
class TitleName extends StatelessWidget {
  const TitleName(
    this.title, {
    super.key,
    required this.text,
    required this.maxHeight,
    required this.maxWidth,
  });

  final TitleDetail title;
  final Widget text;
  final double maxHeight;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    if (!title.hasLogo) return text;
    return Semantics(
      label: title.title,
      header: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ApiImage(
          title.logoPath,
          fit: BoxFit.contain,
          alignment: Alignment.centerLeft,
          // Nur das Logo ist begrenzt; die Schrift darf umbrechen wie bisher
          imageHeight: maxHeight,
          fallback: text,
        ),
      ),
    );
  }
}
