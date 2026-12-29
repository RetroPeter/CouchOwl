import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../core/app_info.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';

/// Bausteine des Ambient-Entwurfs, die auf mehreren Seiten vorkommen.

/// Das Logo: Eule auf dem Sofa mit Schriftzug, passend zum hellen oder dunklen Grund.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
    Theme.of(context).brightness == Brightness.light
        ? 'assets/brand/querlogo-hell.png'
        : 'assets/brand/querlogo-dunkel.png',
    height: height,
    semanticLabel: appName,
    filterQuality: FilterQuality.medium,
  );
}

/// Milchglas hinter Text auf einem Bild: das Bild dahinter weichgezeichnet und in der
/// Grundfarbe getönt. Hell in der hellen Darstellung, dunkel in Dunkel und OLED.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(32, 28, 32, 28),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final light = Theme.of(context).brightness == Brightness.light;
    const radius = BorderRadius.all(Radius.circular(28));
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: skin.background.withValues(alpha: .74),
            borderRadius: radius,
            border: Border.all(
              color: light
                  ? Colors.white.withValues(alpha: .6)
                  : skin.text.withValues(alpha: .1),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Aufteilung einer Seite nach der Breite, wie auf der Canvas-Seite „Handy & iPad“:
/// Handy mit Leiste unten, iPad hochkant, iPad quer und Browser.
enum Layout {
  phone,
  tablet,
  wide;

  static Layout of(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width < 600
        ? phone
        : width < 1024
        ? tablet
        : wide;
  }

  /// Abstand des Inhalts zum Seitenrand
  double get edge => this == phone ? 20 : 48;
}

/// Färbt alles darunter nach einem Titel, wenn „Farbe aus dem Titel“ an ist.
class Tinted extends StatelessWidget {
  const Tinted({super.key, required this.color, required this.child});

  /// Ohne Farbe bleibt die feste Akzentfarbe
  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final settings = context.app.settings;
    final color = this.color;
    if (color == null || !settings.titleColor) return child;
    return Theme(
      data: context.skin.tinted(color, settings.glow).toTheme(),
      child: child,
    );
  }
}

/// Zeigt etwas aus dem Entwurf, das noch keine Funktion hat: sichtbar, blass, ohne Reaktion.
class NotYet extends StatelessWidget {
  const NotYet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.l.comingLater,
    child: ExcludeSemantics(
      child: IgnorePointer(child: Opacity(opacity: .45, child: child)),
    ),
  );
}

/// Reiter in einer hellen Kapsel; der gewählte ist ausgefüllt.
class PillTabs extends StatelessWidget {
  const PillTabs({
    super.key,
    required this.labels,
    required this.selected,
    this.onSelect,
    this.enabled,
    this.compact = false,
    this.expand = false,
  });

  /// Kleiner, für das Handy
  final bool compact;

  /// Alle Reiter gleich breit über die ganze Zeile
  final bool expand;

  final List<String> labels;
  final int selected;
  final ValueChanged<int>? onSelect;

  /// Welche Reiter schon etwas tun; ohne Angabe alle
  final Set<int>? enabled;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      padding: EdgeInsets.all(compact ? 4 : 5),
      decoration: ShapeDecoration(
        color: skin.text.withValues(alpha: .07),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (final (i, label) in labels.indexed)
            () {
              final active = i == selected;
              final tab = Material(
                color: active ? skin.text : Colors.transparent,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: active ? null : () => onSelect?.call(i),
                  child: Container(
                    height: compact ? 36 : 42,
                    alignment: Alignment.center,
                    padding: EdgeInsets.symmetric(
                      horizontal: expand ? 4 : (active ? 20 : 18),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 13 : 15,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        color: active ? skin.background : skin.body,
                      ),
                    ),
                  ),
                ),
              );
              final shown = active || (enabled?.contains(i) ?? true)
                  ? tab
                  : NotYet(child: tab);
              return expand ? Expanded(child: shown) : shown;
            }(),
        ],
      ),
    );
  }
}

/// Runder Knopf mit Rand über Bildern (Merkliste, Infos …).
class GhostCircle extends StatelessWidget {
  const GhostCircle({
    super.key,
    required this.icon,
    required this.label,
    this.size = 48,
    this.onTap,
    this.active = false,
  });

  /// Ausgefüllt: Der Zustand ist gesetzt (auf der Merkliste, gesehen)
  final bool active;
  final IconData icon;
  final String label;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: active ? skin.text : skin.background.withValues(alpha: .35),
        shape: CircleBorder(
          side: BorderSide(color: skin.text.withValues(alpha: .25)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Icon(
              icon,
              size: 20,
              color: active ? skin.background : skin.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// Der gefüllte Hauptknopf „Abspielen“.
class PlayButton extends StatelessWidget {
  const PlayButton({
    super.key,
    this.height = 48,
    this.onTap,
    this.expand = false,
    this.label,
  });

  /// Statt „Abspielen“, z. B. „Fortsetzen“
  final String? label;

  /// Über die ganze Breite, Inhalt mittig (Handy)
  final bool expand;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Material(
      color: skin.fill,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: height / 2),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.play_arrow_rounded, size: 22, color: skin.onFill),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label ?? context.l.play,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: height > 50 ? 16 : 15,
                    fontWeight: FontWeight.w800,
                    color: skin.onFill,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Überschrift einer Reihe mit kleinem Zusatz daneben.
class RowHeading extends StatelessWidget {
  const RowHeading(this.title, {super.key, this.trailing, this.large = false});

  final String title;
  final Widget? trailing;
  final bool large;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Flexible(
        child: Text(
          title,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: large ? 26 : 20,
            fontWeight: FontWeight.w800,
            letterSpacing: large ? -.5 : 0,
          ),
        ),
      ),
      if (trailing != null) ...[const SizedBox(width: 12), trailing!],
    ],
  );
}

/// Leere Fläche an einer Stelle, für die es noch keine Daten gibt.
class Blank extends StatelessWidget {
  const Blank({
    super.key,
    this.width,
    this.height,
    this.radius = 14,
    this.circle = false,
  });

  final double? width;
  final double? height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: context.skin.text.withValues(alpha: .07),
      shape: circle ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: circle ? null : BorderRadius.circular(radius),
    ),
  );
}

/// Kleine Marke wie „4K“ oder „HDR10“; mit Rand statt Fläche für die Altersfreigabe.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.outlined = false});

  final String text;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: outlined ? null : skin.text.withValues(alpha: .14),
        border: outlined
            ? Border.all(color: skin.text.withValues(alpha: .35))
            : null,
        borderRadius: BorderRadius.circular(6),
      ),
      // Nur so breit wie der Text: Eine Ausrichtung am Kasten selbst würde ihn auf die
      // ganze Zeile ziehen
      child: Center(
        widthFactor: 1,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: outlined ? FontWeight.w700 : FontWeight.w800,
            color: skin.text,
          ),
        ),
      ),
    );
  }
}

/// Laufzeit wie im Entwurf: „1 Std. 52 Min.“
String runtimeText(BuildContext context, int minutes) => minutes < 60
    ? context.l.minutes(minutes)
    : context.l.hoursMinutes(minutes ~/ 60, minutes % 60);
