import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'settings_home.dart' show pickImage, uploadImage;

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
        if (settings != null) ...[
          SettingCard(
            title: l.serverHeading,
            children: [
              SettingLine(
                l.serverName,
                l.serverNameHint,
                last: true,
                control: _TextSetting(
                  value: settings.serverName,
                  hint: 'CouchOwl',
                  onSave: (v) => _save(settings.copyWith(serverName: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingCard(
            title: l.homeBackground,
            children: [
              SettingLine(
                l.homeBackground,
                l.loginBackgroundHint,
                control: DropdownButton<int>(
                  value: settings.customBackground
                      ? 1
                      : settings.showWall
                      ? 0
                      : 2,
                  underline: const SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(value: 0, child: Text(l.backgroundWall)),
                    DropdownMenuItem(value: 1, child: Text(l.backgroundCustom)),
                    DropdownMenuItem(value: 2, child: Text(l.backgroundPlain)),
                  ],
                  onChanged: _saving
                      ? null
                      : (v) => _save(
                          settings.copyWith(
                            customBackground: v == 1,
                            showWall: v == 0 || (v == 1 && settings.showWall),
                          ),
                        ),
                ),
              ),
              SettingLine(
                l.backgroundCustom,
                l.backgroundCustomHint,
                control: FilledButton(
                  onPressed: _saving ? null : () => _upload(settings),
                  child: Text(l.chooseImage),
                ),
              ),
              SettingLine(
                l.backgroundDim,
                '',
                last: true,
                control: SizedBox(
                  width: 260,
                  child: Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: settings.dim.toDouble(),
                          max: 90,
                          divisions: 18,
                          onChanged: (v) => setState(
                            () => _settings = settings.copyWith(dim: v.round()),
                          ),
                          onChangeEnd: (v) =>
                              _save(settings.copyWith(dim: v.round())),
                        ),
                      ),
                      Text('${settings.dim} %'),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingCard(
            title: l.greetingHeading,
            children: [
              SettingLine(
                l.greeting,
                l.greetingHint,
                last: true,
                control: _TextSetting(
                  value: settings.greeting,
                  hint: l.loginWho,
                  onSave: (v) => _save(settings.copyWith(greeting: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingCard(
            title: l.asBefore,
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
      ],
    );
  }

  /// Eigenes Hintergrundbild hochladen und gleich verwenden
  Future<void> _upload(LoginPageSettings settings) async {
    final bytes = await pickImage();
    if (bytes == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await uploadImage(
        context.app.session.api,
        '/settings/login-page/background',
        bytes,
      );
      if (mounted) setState(() => _saving = false);
      await _save(settings.copyWith(customBackground: true));
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(context, e);
        });
      }
    }
  }
}

/// Textfeld, das beim Bestätigen oder Verlassen speichert
class _TextSetting extends StatefulWidget {
  const _TextSetting({
    required this.value,
    required this.hint,
    required this.onSave,
  });

  final String value;
  final String hint;
  final ValueChanged<String> onSave;

  @override
  State<_TextSetting> createState() => _TextSettingState();
}

class _TextSettingState extends State<_TextSetting> {
  late final _controller = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  void _commit() {
    final text = _controller.text.trim();
    if (text != widget.value) widget.onSave(text);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 240,
    child: TextField(
      controller: _controller,
      focusNode: _focus,
      maxLength: 60,
      decoration: InputDecoration(
        hintText: widget.hint,
        counterText: '',
        isDense: true,
      ),
      onSubmitted: (_) => _commit(),
    ),
  );
}
