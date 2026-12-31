import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/scope.dart';
import 'api_image.dart';

/// Der Name eines Titels im Kopf seiner Seite: das Logo, wenn es eins gibt, sonst die
/// Titelschrift ([text]). Lädt das Logo nicht oder ist es abgeschaltet, bleibt die Schrift.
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
    final settings = context.app.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) =>
          title.hasLogo && settings.titleLogo ? _logo() : text,
    );
  }

  Widget _logo() {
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
