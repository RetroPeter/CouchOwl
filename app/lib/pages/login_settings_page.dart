import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';

/// Verwalter: was die Anmeldeseite ohne Anmeldung zeigt. Jede Änderung wird sofort
/// gespeichert. Ein Bereich der Einstellungen.
class LoginSettingsPanel extends StatefulWidget {
  const LoginSettingsPanel({super.key});

  @override
  State<LoginSettingsPanel> createState() => _LoginSettingsPanelState();
}

class _LoginSettingsPanelState extends State<LoginSettingsPanel> {
  static const _path = '/settings/login-page';
  static const _minTitles = [5, 10, 20, 30, 50, 100];

  LoginPageSettings? _settings;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final json = await context.app.session.api.get<Json>(_path);
      if (mounted) setState(() => _settings = LoginPageSettings.fromJson(json));
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    }
  }

  /// Zeigt die Änderung gleich; lehnt der Server sie ab, gilt wieder der alte Stand.
  Future<void> _save(LoginPageSettings next) async {
    final before = _settings;
    setState(() {
      _settings = next;
      _saving = true;
      _error = null;
    });
    try {
      final json = await context.app.session.api.put<Json>(
        _path,
        next.toJson(),
      );
      if (mounted) setState(() => _settings = LoginPageSettings.fromJson(json));
    } catch (e) {
      if (mounted) {
        setState(() {
          _settings = before;
          _error = errorText(context, e);
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final settings = _settings;
    Widget choice({
      required int value,
      required List<int> values,
      required String Function(int) label,
      required ValueChanged<int>? onChanged,
    }) => DropdownButton<int>(
      value: value,
      underline: const SizedBox.shrink(),
      borderRadius: BorderRadius.circular(14),
      dropdownColor: context.skin.panel,
      onChanged: onChanged == null ? null : (v) => onChanged(v!),
      items: [
        for (final v in values)
          DropdownMenuItem(value: v, child: Text(label(v))),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.loginSettingsTitle, l.loginSettingsIntro),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: const TextStyle(color: Skin.danger)),
          ),
        if (settings == null && _error == null)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (settings != null)
          SettingCard(
            children: [
              SettingLine(
                l.loginShowAccounts,
                l.loginShowAccountsHint,
                control: SettingSwitch(
                  label: l.loginShowAccounts,
                  on: settings.showAccounts,
                  onTap: () {
                    if (!_saving) {
                      _save(
                        settings.copyWith(showAccounts: !settings.showAccounts),
                      );
                    }
                  },
                ),
              ),
              SettingLine(
                l.loginShowWall,
                l.loginShowWallHint,
                control: SettingSwitch(
                  label: l.loginShowWall,
                  on: settings.showWall,
                  onTap: () {
                    if (!_saving) {
                      _save(settings.copyWith(showWall: !settings.showWall));
                    }
                  },
                ),
              ),
              SettingLine(
                l.loginWallMaxAge,
                l.loginWallMaxAgeHint,
                control: choice(
                  value: settings.wallMaxAge,
                  values: LoginPageSettings.ages,
                  label: (age) => age == LoginPageSettings.noAgeLimit
                      ? l.ageNoLimit
                      : l.ageRating(age),
                  onChanged: _saving || !settings.showWall
                      ? null
                      : (v) => _save(settings.copyWith(wallMaxAge: v)),
                ),
              ),
              SettingLine(
                l.loginWallMinTitles,
                l.loginWallMinTitlesHint,
                last: true,
                control: choice(
                  value: settings.wallMinTitles,
                  // Ein auf anderem Weg gespeicherter Wert bleibt wählbar
                  values: {..._minTitles, settings.wallMinTitles}.toList()
                    ..sort(),
                  label: l.titlesCount,
                  onChanged: _saving || !settings.showWall
                      ? null
                      : (v) => _save(settings.copyWith(wallMinTitles: v)),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
