import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';

/// Verwalter: was die Anmeldeseite ohne Anmeldung zeigt. Jede Änderung wird sofort gespeichert.
class LoginSettingsPage extends StatefulWidget {
  const LoginSettingsPage({super.key});

  @override
  State<LoginSettingsPage> createState() => _LoginSettingsPageState();
}

class _LoginSettingsPageState extends State<LoginSettingsPage> {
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
    final skin = context.skin;
    final settings = _settings;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.loginSettingsTitle),
        backgroundColor: skin.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text(
                  l.loginSettingsIntro,
                  style: TextStyle(color: skin.body, height: 1.5),
                ),
                const SizedBox(height: 16),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Skin.danger),
                    ),
                  ),
                if (settings == null && _error == null)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (settings != null)
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: Text(l.loginShowAccounts),
                          subtitle: Text(l.loginShowAccountsHint),
                          value: settings.showAccounts,
                          onChanged: _saving
                              ? null
                              : (v) =>
                                    _save(settings.copyWith(showAccounts: v)),
                        ),
                        Divider(height: 1, color: skin.line),
                        SwitchListTile(
                          title: Text(l.loginShowWall),
                          subtitle: Text(l.loginShowWallHint),
                          value: settings.showWall,
                          onChanged: _saving
                              ? null
                              : (v) => _save(settings.copyWith(showWall: v)),
                        ),
                        Divider(height: 1, color: skin.line),
                        _Choice(
                          title: l.loginWallMaxAge,
                          hint: l.loginWallMaxAgeHint,
                          value: settings.wallMaxAge,
                          values: LoginPageSettings.ages,
                          label: (age) => age == LoginPageSettings.noAgeLimit
                              ? l.ageNoLimit
                              : l.ageRating(age),
                          onChanged: _saving || !settings.showWall
                              ? null
                              : (v) => _save(settings.copyWith(wallMaxAge: v)),
                        ),
                        Divider(height: 1, color: skin.line),
                        _Choice(
                          title: l.loginWallMinTitles,
                          hint: l.loginWallMinTitlesHint,
                          value: settings.wallMinTitles,
                          // Ein auf anderem Weg gespeicherter Wert bleibt wählbar
                          values: {
                            ..._minTitles,
                            settings.wallMinTitles,
                          }.toList()..sort(),
                          label: l.titlesCount,
                          onChanged: _saving || !settings.showWall
                              ? null
                              : (v) =>
                                    _save(settings.copyWith(wallMinTitles: v)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Zeile mit einer Auswahl aus festen Werten.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.hint,
    required this.value,
    required this.values,
    required this.label,
    required this.onChanged,
  });

  final String title;
  final String hint;
  final int value;
  final List<int> values;
  final String Function(int) label;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    subtitle: Text(hint),
    trailing: DropdownButton<int>(
      value: value,
      underline: const SizedBox.shrink(),
      borderRadius: BorderRadius.circular(14),
      dropdownColor: context.skin.panel,
      onChanged: onChanged == null ? null : (v) => onChanged!(v!),
      items: [
        for (final v in values)
          DropdownMenuItem(value: v, child: Text(label(v))),
      ],
    ),
  );
}
