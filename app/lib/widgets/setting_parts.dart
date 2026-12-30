import 'package:flutter/material.dart';

import '../theme/skin.dart';

/// Überschrift und Einleitung eines Bereichs der Einstellungen.
class PanelTitle extends StatelessWidget {
  const PanelTitle(this.title, this.intro, {super.key});

  final String title;
  final String intro;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          letterSpacing: -.7,
        ),
      ),
      const SizedBox(height: 6),
      Text(intro, style: TextStyle(fontSize: 15, color: context.skin.muted)),
      const SizedBox(height: 26),
    ],
  );
}

/// Die abgerundete Karte, in der die Zeilen eines Bereichs stehen.
class SettingCard extends StatelessWidget {
  const SettingCard({super.key, required this.children, this.title});

  final List<Widget> children;

  /// Kleine Überschrift über den Zeilen, z. B. „INTRO UND ABSPANN“
  final String? title;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    decoration: BoxDecoration(
      color: context.skin.text.withValues(alpha: .05),
      borderRadius: BorderRadius.circular(20),
    ),
    // Eigene Fläche für die Zeilen: Sonst verdeckte die Karte deren Tipp-Effekt
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title case final title?)
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text(
                title.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: context.skin.muted,
                ),
              ),
            ),
          ...children,
        ],
      ),
    ),
  );
}

/// Zeile der Einstellungskarte: Name und Erklärung links, Bedienelement rechts.
class SettingLine extends StatelessWidget {
  const SettingLine(
    this.title,
    this.hint, {
    super.key,
    required this.control,
    this.last = false,
  });

  final String title;
  final String hint;
  final Widget control;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(color: skin.text.withValues(alpha: .06)),
              ),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final text = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(hint, style: TextStyle(fontSize: 13, color: skin.muted)),
            ],
          );
          // Auf dem Handy rutscht das Bedienelement unter den Text
          return box.maxWidth < 520
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [text, const SizedBox(height: 8), control],
                )
              : Row(
                  children: [
                    Expanded(child: text),
                    const SizedBox(width: 16),
                    control,
                  ],
                );
        },
      ),
    );
  }
}

class SettingSwitch extends StatelessWidget {
  const SettingSwitch({
    super.key,
    required this.on,
    required this.onTap,
    this.label,
  });

  /// Für Vorlesehilfen; fehlt nur bei Schaltern, die noch nichts tun
  final String? label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Semantics(
      label: label,
      toggled: on,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 52,
          height: 30,
          padding: const EdgeInsets.all(3),
          alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          decoration: ShapeDecoration(
            color: on ? skin.fill : skin.text.withValues(alpha: .18),
            shape: const StadiumBorder(),
          ),
          child: const SizedBox.square(
            dimension: 24,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
