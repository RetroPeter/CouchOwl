import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Darstellung: System folgt Hell/Dunkel des Geräts; OLED ist Dunkel mit echtem Schwarz.
enum Appearance { system, light, dark, oled }

/// Einstellungen dieses Geräts.
// shortcut: nur pro Gerät; der Abgleich über den Server (`/me/preferences`) kommt mit der Einstellungsseite.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs);

  static const _appearanceKey = 'appearance';
  static const _localeKey = 'locale';
  static const _glowKey = 'glow_strength';
  static const _accentKey = 'accent';
  static const _titleColorKey = 'title_color';

  /// Stärke des Farbscheins, wenn nichts eingestellt ist (so wie im Entwurf)
  static const defaultGlow = .7;
  static const supportedLanguages = ['de', 'en'];

  final SharedPreferences _prefs;

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

  Appearance get appearance =>
      Appearance.values.asNameMap()[_prefs.getString(_appearanceKey)] ??
      Appearance.system;

  /// `null` = Sprache des Geräts
  Locale? get locale {
    final code = _prefs.getString(_localeKey);
    return code == null ? null : Locale(code);
  }

  /// Stärke des Farbscheins von 0 (aus) bis 1
  double get glow => (_prefs.getDouble(_glowKey) ?? defaultGlow).clamp(0, 1);

  /// Nummer der festen Akzentfarbe in `Skin.accents`
  int get accent => _prefs.getInt(_accentKey) ?? 0;

  /// Seiten eines Titels färben sich nach seinem Plakat
  bool get titleColor => _prefs.getBool(_titleColorKey) ?? true;

  Future<void> setTitleColor(bool value) async {
    await _prefs.setBool(_titleColorKey, value);
    notifyListeners();
  }

  Future<void> setGlow(double value) async {
    await _prefs.setDouble(_glowKey, value);
    notifyListeners();
  }

  Future<void> setAccent(int index) async {
    await _prefs.setInt(_accentKey, index);
    notifyListeners();
  }

  Future<void> setAppearance(Appearance value) async {
    await _prefs.setString(_appearanceKey, value.name);
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    await _prefs.setString(_localeKey, code);
    notifyListeners();
  }
}
