import 'package:flutter/material.dart';

import '../theme/skin.dart';

const _muted = Color(0xFFA6AAB3);

/// Öffnet eine Fläche unten rechts im Player, über der Knopfleiste. Durchsichtig dahinter,
/// damit das Bild sichtbar bleibt; ein Tipp daneben schließt sie.
Future<void> showPlayerPanel(BuildContext context, WidgetBuilder builder) =>
    showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (context) => SafeArea(
        child: Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 32, 96),
            child: builder(context),
          ),
        ),
      ),
    );

/// Die Fläche selbst: Überschrift in Großbuchstaben, darunter die Einträge, am Ende ein
/// Hinweis. Aussehen wie die Auswahl der Qualität.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({
    super.key,
    required this.title,
    required this.children,
    this.note,
  });

  final String title;
  final List<Widget> children;
  final String? note;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xE0121216),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: Colors.white.withValues(alpha: .1)),
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 340,
        maxHeight: MediaQuery.sizeOf(context).height * .75,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: _muted,
              ),
            ),
            ...children,
            if (note case final note?)
              Text(
                note,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: _muted,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Ein Eintrag der Fläche: Kästchen mit Name und Zusatz. Der gewählte hat einen Rand in der
/// Akzentfarbe und einen Haken; [value] steht rechts (Einstellungen mit ihrem Stand).
/// Ohne [onTap] ist es eine reine Angabe ohne Rand.
class PlayerOption extends StatelessWidget {
  const PlayerOption({
    super.key,
    required this.title,
    this.subtitle,
    this.value,
    this.selected = false,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final String? value;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.skin.accent;
    return Material(
      color: selected
          ? Colors.white.withValues(alpha: .05)
          : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected
              ? accent
              : Colors.white.withValues(alpha: onTap == null ? 0 : .08),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    if (subtitle case final subtitle?)
                      Text(
                        subtitle,
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                  ],
                ),
              ),
              if (value case final value?) ...[
                const SizedBox(width: 12),
                Text(
                  value,
                  style: const TextStyle(fontSize: 13, color: _muted),
                ),
                const Icon(Icons.chevron_right, size: 18, color: _muted),
              ],
              if (selected) Icon(Icons.check, size: 18, color: accent),
            ],
          ),
        ),
      ),
    );
  }
}
