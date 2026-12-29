import 'package:flutter/material.dart';

import '../core/app_settings.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import 'libraries_page.dart';
import 'login_settings_page.dart';

/// Einstellungen nach dem Entwurf: links die Bereiche, rechts „Darstellung“.
/// Bereiche ohne Seite stehen schon in der Liste, blass und ohne Funktion.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 300,
                      decoration: BoxDecoration(
                        border: Border(
                          right: BorderSide(
                            color: skin.text.withValues(alpha: .07),
                          ),
                        ),
                      ),
                      child: const SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 28,
                        ),
                        child: _Areas(),
                      ),
                    ),
                    const Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: 56,
                          vertical: 40,
                        ),
                        child: _Appearance(),
                      ),
                    ),
                  ],
                )
              // Schmal: erst die Darstellung, darunter die Bereiche
              : const SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Back(),
                      SizedBox(height: 8),
                      _Appearance(),
                      SizedBox(height: 28),
                      _Areas(showBack: false),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back();

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => Navigator.of(context).maybePop(),
        style: TextButton.styleFrom(foregroundColor: skin.muted),
        icon: const Icon(Icons.chevron_left, size: 20),
        label: Text(context.l.back),
      ),
    );
  }
}

/// Die Liste der Bereiche.
class _Areas extends StatelessWidget {
  const _Areas({this.showBack = true});

  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final admin = context.app.session.user?.isAdmin ?? false;
    void open(Widget page) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showBack) ...[const _Back(), const SizedBox(height: 14)],
        _Section(l.sectionPersonal),
        _Area(l.navAccount),
        _Area(l.appearance, selected: true),
        _Area(l.playback),
        _Area(l.navCustomizeHome),
        _Section(l.sectionLibrary),
        _Area(
          l.menuLibraries,
          onTap: admin ? () => open(const LibrariesPage()) : null,
        ),
        _Area(l.navMetadataSources),
        _Area(l.navMatching),
        _Section(l.sectionServer),
        _Area(l.navUsers),
        // Nicht im Entwurf: Die Einstellungen der Anmeldeseite brauchen einen Platz
        _Area(
          l.loginSettingsTitle,
          onTap: admin ? () => open(const LoginSettingsPage()) : null,
        ),
        _Area(l.navTasks),
        _Area(l.navBackup),
        _Area(l.navAbout),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 18, 10, 6),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        color: context.skin.muted,
      ),
    ),
  );
}

class _Area extends StatelessWidget {
  const _Area(this.label, {this.selected = false, this.onTap});

  final String label;
  final bool selected;

  /// Ohne: Diesen Bereich gibt es noch nicht.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final row = Material(
      color: selected ? skin.text.withValues(alpha: .09) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 42,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? skin.text : skin.body,
            ),
          ),
        ),
      ),
    );
    return selected || onTap != null ? row : NotYet(child: row);
  }
}

class _Appearance extends StatelessWidget {
  const _Appearance();

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final settings = context.app.settings;
    final schemes = [
      (Appearance.system, l.schemeSystem),
      (Appearance.dark, l.themeDark),
      (Appearance.oled, l.schemeOled),
      (Appearance.light, l.themeLight),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.appearance,
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -.7,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l.appearanceIntro,
          style: TextStyle(fontSize: 15, color: skin.muted),
        ),
        const SizedBox(height: 26),
        Text(
          l.colorScheme,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) {
            // Vier nebeneinander, auf dem Handy zwei
            final columns = box.maxWidth >= 560 ? 4 : 2;
            final width = (box.maxWidth - 16 * (columns - 1)) / columns;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final (appearance, label) in schemes)
                  SizedBox(
                    width: width,
                    child: _Scheme(
                      appearance,
                      label: label,
                      selected: settings.appearance == appearance,
                      onTap: () => settings.setAppearance(appearance),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 26),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            color: skin.text.withValues(alpha: .05),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              _Line(
                l.colorFromTitle,
                l.colorFromTitleHint,
                control: _Switch(
                  label: l.colorFromTitle,
                  on: settings.titleColor,
                  onTap: () => settings.setTitleColor(!settings.titleColor),
                ),
              ),
              _Line(
                l.glowStrength,
                l.glowStrengthHint,
                control: SizedBox(
                  width: 220,
                  child: Slider(
                    value: settings.glow,
                    activeColor: skin.fill,
                    semanticFormatterCallback: (v) => '${(v * 100).round()} %',
                    onChanged: settings.setGlow,
                  ),
                ),
              ),
              _Line(
                l.fixedAccent,
                l.fixedAccentHint,
                control: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, accent) in Skin.accents.indexed)
                      _AccentDot(
                        accent.color,
                        label: l.accentName(i + 1),
                        selected: settings.accent == i,
                        onTap: () => settings.setAccent(i),
                      ),
                  ],
                ),
              ),
              // Nicht im Entwurf: Die Sprache war bisher nur auf der Anmeldeseite wählbar
              _Line(
                l.languageSetting,
                l.languageHint,
                control: SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    foregroundColor: skin.body,
                    selectedForegroundColor: skin.onFill,
                    selectedBackgroundColor: skin.fill,
                    side: BorderSide(color: skin.line),
                  ),
                  segments: [
                    for (final code in AppSettings.supportedLanguages)
                      ButtonSegment(
                        value: code,
                        label: Text(code.toUpperCase()),
                      ),
                  ],
                  selected: {
                    settings.locale?.languageCode ??
                        Localizations.localeOf(context).languageCode,
                  },
                  onSelectionChanged: (v) => settings.setLanguage(v.first),
                ),
              ),
              _Line(
                l.sameOnAllDevices,
                l.sameOnAllDevicesHint,
                last: true,
                control: NotYet(child: _Switch(on: false, onTap: () {})),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Vorschau eines Farbschemas; das gewählte trägt einen Ring in der Akzentfarbe.
class _Scheme extends StatelessWidget {
  const _Scheme(
    this.appearance, {
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Appearance appearance;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final accent =
        Skin.accents[context.app.settings.accent % Skin.accents.length];
    final preview = switch (appearance) {
      Appearance.system => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: ColoredBox(color: Skin.dark.background)),
          Expanded(child: ColoredBox(color: Skin.light.background)),
        ],
      ),
      Appearance.dark => _Mini(Skin.dark.themed(accent, 1)),
      Appearance.oled => _Mini(Skin.oled.themed(accent, 1)),
      Appearance.light => _Mini(Skin.light.themed(accent, 1)),
    };
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 140,
              // Ring mit Abstand um das gewählte Schema
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                border: Border.all(
                  width: 2,
                  color: selected ? skin.fill : Colors.transparent,
                ),
              ),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: skin.text.withValues(alpha: .12)),
                ),
                child: SizedBox.expand(child: preview),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.check, size: 16, color: skin.text),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Kleine Ansicht einer Variante: Grundfarbe, Farbschein und eine Bildkarte.
class _Mini extends StatelessWidget {
  const _Mini(this.skin);

  final Skin skin;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: skin.background,
    child: Stack(
      children: [
        Positioned(
          left: -20,
          top: -40,
          width: 200,
          height: 160,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [skin.glow, skin.glow.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
        Positioned(
          left: 14,
          bottom: 14,
          width: 120,
          height: 68,
          // shortcut: Farbfläche statt des Szenenbilds aus dem Entwurf; die App liefert
          // kein eigenes Bild mit.
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [skin.fill, skin.fill.withValues(alpha: .35)],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Zeile der Einstellungskarte: Name und Erklärung links, Bedienelement rechts.
class _Line extends StatelessWidget {
  const _Line(
    this.title,
    this.hint, {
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

class _Switch extends StatelessWidget {
  const _Switch({required this.on, required this.onTap, this.label});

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

class _AccentDot extends StatelessWidget {
  const _AccentDot(
    this.color, {
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      // Tippfläche größer als der Punkt
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Container(
          width: 34,
          height: 34,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              width: 2,
              color: selected ? context.skin.text : Colors.transparent,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    ),
  );
}
