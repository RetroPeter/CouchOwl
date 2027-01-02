import 'package:flutter/material.dart';

import '../core/texts.dart';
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
/// Zeile mit Titel, Hinweis und Bedienelement. Mit [info] steht ein „i“ am Titel, das
/// eine Erklärung unter dem Hinweis auf- und zuklappt.
class SettingLine extends StatefulWidget {
  const SettingLine(
    this.title,
    this.hint, {
    super.key,
    required this.control,
    this.last = false,
    this.info,
  });

  final String title;
  final String hint;
  final Widget control;
  final bool last;
  final String? info;

  @override
  State<SettingLine> createState() => _SettingLineState();
}

class _SettingLineState extends State<SettingLine> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final info = widget.info;
    final title = Text(
      widget.title,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: widget.last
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
              if (info == null)
                title
              else
                Row(
                  children: [
                    Flexible(child: title),
                    const SizedBox(width: 8),
                    InfoButton(
                      open: _open,
                      onTap: () => setState(() => _open = !_open),
                    ),
                  ],
                ),
              const SizedBox(height: 3),
              Text(
                widget.hint,
                style: TextStyle(fontSize: 13, color: skin.muted),
              ),
              if (info != null && _open) InfoText(info),
            ],
          );
          // Auf dem Handy rutscht das Bedienelement unter den Text
          return box.maxWidth < 520
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [text, const SizedBox(height: 8), widget.control],
                )
              : Row(
                  children: [
                    Expanded(child: text),
                    const SizedBox(width: 16),
                    widget.control,
                  ],
                );
        },
      ),
    );
  }
}

/// Die aufgeklappte Erklärung unter einer Zeile
class InfoText extends StatelessWidget {
  const InfoText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: skin.fill.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          height: 1.45,
          color: skin.text.withValues(alpha: .8),
        ),
      ),
    );
  }
}

/// Kleines „i“ im Kreis; orange, solange die Erklärung offen ist
class InfoButton extends StatelessWidget {
  const InfoButton({super.key, required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final color = open ? skin.fill : skin.muted;
    return Semantics(
      button: true,
      expanded: open,
      label: context.l.explanation,
      child: InkResponse(
        onTap: onTap,
        radius: 18,
        child: Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: open ? skin.fill : skin.text.withValues(alpha: .3),
            ),
          ),
          child: Text(
            'i',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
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
