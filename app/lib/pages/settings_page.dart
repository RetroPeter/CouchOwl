import 'package:flutter/material.dart';

import '../core/app_settings.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'libraries_page.dart';
import 'login_settings_page.dart';
import 'settings_admin.dart';
import 'settings_panels.dart';

/// Die Bereiche der Einstellungen.
enum SettingsArea {
  account,
  appearance,
  playback,
  home,
  libraries,
  sources,
  matching,
  users,
  loginPage,
  tasks,
  backup,
  about;

  /// Nur für den Verwalter
  bool get adminOnly => const {
    libraries,
    sources,
    matching,
    users,
    loginPage,
    tasks,
    backup,
  }.contains(this);

  Widget get panel => switch (this) {
    account => const AccountPanel(),
    appearance => const _Appearance(),
    playback => const PlaybackPanel(),
    home => const HomePanel(),
    sources => const SourcesPanel(),
    matching => const MatchingPanel(),
    users => const UsersPanel(),
    tasks => const TasksPanel(),
    backup => const BackupPanel(),
    about => const AboutPanel(),
    libraries => const LibrariesPanel(),
    loginPage => const LoginSettingsPanel(),
  };
}

/// Ab dieser Breite stehen die Bereiche links und der gewählte rechts daneben
const _wideFrom = 900;

/// Einstellungen nach dem Entwurf: links die Bereiche, rechts der gewählte. Auf dem
/// Handy öffnet jeder Bereich seine eigene Seite.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.area = SettingsArea.appearance});

  final SettingsArea area;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late SettingsArea _area = widget.area;

  void _select(SettingsArea area, {required bool wide}) {
    if (wide) {
      setState(() => _area = area);
      return;
    }
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => _AreaPage(area)));
  }

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final wide = MediaQuery.sizeOf(context).width >= _wideFrom;
    final under = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          bottom: false,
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
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(18, 28, 18, 28 + under),
                        child: _Areas(
                          selected: _area,
                          onSelect: (a) => _select(a, wide: true),
                        ),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        // Ein neuer Bereich beginnt oben und mit frischem Zustand
                        key: ValueKey(_area),
                        padding: EdgeInsets.fromLTRB(56, 40, 56, 40 + under),
                        child: _area.panel,
                      ),
                    ),
                  ],
                )
              // Schmal: erst die Darstellung, darunter die Bereiche
              : SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 32 + under),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Back(),
                      const SizedBox(height: 8),
                      const _Appearance(),
                      const SizedBox(height: 28),
                      _Areas(
                        showBack: false,
                        selected: SettingsArea.appearance,
                        onSelect: (a) => _select(a, wide: false),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// Öffnet einen Bereich direkt, etwa aus dem Menü der Startseite: breit mit der Liste der
/// Bereiche daneben, schmal als eigene Seite.
class SettingsAreaPage extends StatelessWidget {
  const SettingsAreaPage(this.area, {super.key});

  final SettingsArea area;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= _wideFrom
      ? SettingsPage(area: area)
      : _AreaPage(area);
}

/// Ein Bereich als eigene Seite, für schmale Bildschirme.
class _AreaPage extends StatelessWidget {
  const _AreaPage(this.area);

  final SettingsArea area;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: GlowBackground(
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [const _Back(), const SizedBox(height: 8), area.panel],
          ),
        ),
      ),
    ),
  );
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

/// Die Liste der Bereiche. Was nur der Verwalter darf, sehen andere Konten nicht.
class _Areas extends StatelessWidget {
  const _Areas({
    required this.selected,
    required this.onSelect,
    this.showBack = true,
  });

  final bool showBack;
  final SettingsArea selected;
  final ValueChanged<SettingsArea> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final admin = context.app.session.user?.isAdmin ?? false;
    Widget area(SettingsArea area, String label) => area.adminOnly && !admin
        ? const SizedBox.shrink()
        : _Area(label, selected: area == selected, onTap: () => onSelect(area));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showBack) ...[const _Back(), const SizedBox(height: 14)],
        _Section(l.sectionPersonal),
        area(SettingsArea.account, l.navAccount),
        area(SettingsArea.appearance, l.appearance),
        area(SettingsArea.playback, l.playback),
        area(SettingsArea.home, l.navCustomizeHome),
        if (admin) ...[
          _Section(l.sectionLibrary),
          area(SettingsArea.libraries, l.menuLibraries),
          area(SettingsArea.sources, l.navMetadataSources),
          area(SettingsArea.matching, l.navMatching),
        ],
        _Section(l.sectionServer),
        area(SettingsArea.users, l.navUsers),
        // Nicht im Entwurf: Die Einstellungen der Anmeldeseite brauchen einen Platz
        area(SettingsArea.loginPage, l.loginSettingsTitle),
        area(SettingsArea.tasks, l.navTasks),
        area(SettingsArea.backup, l.navBackup),
        area(SettingsArea.about, l.navAbout),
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
  const _Area(this.label, {required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Material(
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
              SettingLine(
                l.colorFromTitle,
                l.colorFromTitleHint,
                control: SettingSwitch(
                  label: l.colorFromTitle,
                  on: settings.titleColor,
                  onTap: () => settings.setTitleColor(!settings.titleColor),
                ),
              ),
              SettingLine(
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
              SettingLine(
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
              SettingLine(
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
              SettingLine(
                l.sameOnAllDevices,
                l.sameOnAllDevicesHint,
                last: true,
                control: SettingSwitch(
                  label: l.sameOnAllDevices,
                  on: settings.sameOnAllDevices,
                  onTap: () =>
                      settings.setSameOnAllDevices(!settings.sameOnAllDevices),
                ),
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
