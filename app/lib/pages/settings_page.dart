import 'package:flutter/material.dart';

import '../core/app_settings.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/profile_menu.dart';
import '../widgets/setting_parts.dart';
import 'auto_review_page.dart';
import 'libraries_page.dart';
import 'login_settings_page.dart';
import 'maintenance_panels.dart';
import 'settings_admin.dart';
import 'rename_panel.dart';
import 'settings_home.dart';
import 'settings_more.dart';
import 'about_panel.dart';
import 'settings_panels.dart';
import 'trailer_settings_page.dart';

/// Die Bereiche der Einstellungen.
enum SettingsArea {
  account,
  appearance,
  playback,
  home,
  more,
  libraries,
  sources,
  trailers,
  matching,
  cleanup,
  rename,
  review,
  users,
  userDefaults,
  loginPage,
  tasks,
  backup,
  about;

  /// Nur für den Verwalter
  bool get adminOnly => const {
    libraries,
    sources,
    trailers,
    matching,
    cleanup,
    rename,
    review,
    users,
    userDefaults,
    loginPage,
    tasks,
    backup,
  }.contains(this);

  IconData get icon => switch (this) {
    account => Icons.person_outline,
    appearance => Icons.palette_outlined,
    playback => Icons.play_circle_outline,
    home => Icons.home_outlined,
    more => Icons.more_horiz,
    libraries => Icons.video_library_outlined,
    sources => Icons.cloud_outlined,
    trailers => Icons.smart_display_outlined,
    matching => Icons.description_outlined,
    cleanup => Icons.cleaning_services_outlined,
    rename => Icons.drive_file_rename_outline,
    review => Icons.fact_check_outlined,
    users => Icons.group_outlined,
    userDefaults => Icons.person_add_alt,
    loginPage => Icons.login,
    tasks => Icons.autorenew,
    backup => Icons.backup_outlined,
    about => Icons.info_outline,
  };

  Widget get panel => switch (this) {
    account => const AccountPanel(),
    appearance => const _Appearance(),
    playback => const PlaybackPanel(),
    home => const HomePanel(),
    more => const MorePanel(),
    userDefaults => const UserDefaultsPanel(),
    sources => const SourcesPanel(),
    trailers => const TrailersPanel(),
    matching => const MatchingPanel(),
    cleanup => const CleanupPanel(),
    rename => const RenamePanel(),
    review => const AutoReviewPanel(),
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
                    // Die Leiste als eigene Karte (Entwurf ES-2)
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 0, 16 + under),
                      child: Container(
                        width: 300,
                        decoration: BoxDecoration(
                          color: skin.panel,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: skin.text.withValues(alpha: .07),
                          ),
                        ),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(12, 20, 12, 20),
                          child: _Areas(
                            selected: _area,
                            onSelect: (a) => _select(a, wide: true),
                          ),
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

/// Die Liste der Bereiche. Was nur der Verwalter darf, sehen andere Konten nicht. Breit
/// stehen die Gruppen in Kästen und der gewählte Bereich ist orange (ES-2); schmal ist jede
/// Gruppe eine Liste mit Symbolkacheln und Pfeil (ES-3).
class _Areas extends StatefulWidget {
  const _Areas({
    required this.selected,
    required this.onSelect,
    this.showBack = true,
  });

  final bool showBack;
  final SettingsArea selected;
  final ValueChanged<SettingsArea> onSelect;

  @override
  State<_Areas> createState() => _AreasState();
}

class _AreasState extends State<_Areas> {
  late final bool _admin = context.app.session.user?.isAdmin ?? false;

  /// Offene Titel in „Abgleich prüfen“, einmal beim Öffnen geholt
  late final Future<int>? _review = _admin ? reviewCount(context) : null;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final list = !widget.showBack;
    List<(SettingsArea, String)> visible(List<(SettingsArea, String)> all) => [
      for (final a in all)
        if (!a.$1.adminOnly || _admin) a,
    ];
    final groups = [
      (
        l.sectionPersonal,
        visible([
          (SettingsArea.account, l.navAccount),
          (SettingsArea.appearance, l.appearance),
          (SettingsArea.playback, l.playback),
          (SettingsArea.home, l.navCustomizeHome),
          (SettingsArea.more, l.navMore),
        ]),
      ),
      (
        l.sectionLibrary,
        visible([
          (SettingsArea.libraries, l.menuLibraries),
          (SettingsArea.sources, l.navMetadataSources),
          (SettingsArea.trailers, l.trailersTitle),
          (SettingsArea.review, l.reviewTitle),
          (SettingsArea.matching, l.navMatching),
          (SettingsArea.cleanup, l.cleanupTitle),
          (SettingsArea.rename, l.renameMenu),
        ]),
      ),
      (
        l.sectionServer,
        visible([
          (SettingsArea.users, l.navUsers),
          (SettingsArea.userDefaults, l.navUserDefaults),
          // Nicht im Entwurf: Die Einstellungen der Anmeldeseite brauchen einen Platz
          (SettingsArea.loginPage, l.loginSettingsTitle),
          (SettingsArea.tasks, l.navTasks),
          (SettingsArea.backup, l.navBackup),
          (SettingsArea.about, l.navAbout),
        ]),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showBack) ...[const _Back(), const SizedBox(height: 4)],
        for (final (title, areas) in groups)
          if (areas.isNotEmpty) ...[
            _Section(title),
            Container(
              padding: EdgeInsets.all(list ? 0 : 6),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: skin.text.withValues(alpha: list ? .05 : .04),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (area, label)) in areas.indexed)
                    _Area(
                      label,
                      icon: area.icon,
                      selected: !list && area == widget.selected,
                      list: list,
                      last: i == areas.length - 1,
                      badge: area == SettingsArea.review ? _review : null,
                      onTap: () => widget.onSelect(area),
                    ),
                ],
              ),
            ),
          ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 18, 12, 6),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.3,
        color: context.skin.muted,
      ),
    ),
  );
}

class _Area extends StatelessWidget {
  const _Area(
    this.label, {
    required this.icon,
    required this.selected,
    required this.onTap,
    this.list = false,
    this.last = false,
    this.badge,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  /// Schmal: Zeile mit Symbolkachel, Trennlinie und Pfeil
  final bool list;
  final bool last;
  final Future<int>? badge;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final count = badge == null
        ? const SizedBox.shrink()
        : FutureBuilder(
            future: badge,
            builder: (context, snapshot) => switch (snapshot.data) {
              final n? when n > 0 => CountBadge(n, inverted: selected),
              _ => const SizedBox.shrink(),
            },
          );
    if (list) {
      return InkWell(
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            border: last
                ? null
                : Border(
                    bottom: BorderSide(color: skin.text.withValues(alpha: .07)),
                  ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: skin.accent.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: skin.accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(label, style: const TextStyle(fontSize: 15)),
              ),
              count,
              const SizedBox(width: 6),
              Icon(Icons.chevron_right, color: skin.muted),
            ],
          ),
        ),
      );
    }
    final fg = selected ? skin.onFill : skin.body;
    return Material(
      color: selected ? skin.fill : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: selected ? skin.onFill : skin.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              count,
            ],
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
                l.logoInsteadOfTitle,
                l.logoInsteadOfTitleHint,
                control: SettingSwitch(
                  label: l.logoInsteadOfTitle,
                  on: settings.titleLogo,
                  onTap: () => settings.setTitleLogo(!settings.titleLogo),
                ),
              ),
              SettingLine(
                l.qualityBadge,
                l.qualityBadgeHint,
                control: SettingSwitch(
                  label: l.qualityBadge,
                  on: settings.qualityBadge,
                  onTap: () => settings.setQualityBadge(!settings.qualityBadge),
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
