import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';

/// Darstellung: System folgt Hell/Dunkel des Geräts; OLED ist Dunkel mit echtem Schwarz.
enum Appearance { system, light, dark, oled }

/// Einstellungen dieses Geräts. Mit „Auf allen Geräten gleich“ liegen sie zusätzlich
/// beim Konto auf dem Server (`/me/preferences`) und gelten überall, wo es angemeldet ist.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs);

  static const _appearanceKey = 'appearance';
  static const _localeKey = 'locale';
  static const _glowKey = 'glow_strength';
  static const _accentKey = 'accent';
  static const _titleColorKey = 'title_color';
  static const _autoplayKey = 'autoplay_next';
  static const _audioKey = 'audio_language';
  static const _subtitleKey = 'subtitle_language';
  static const _homeContinueKey = 'home_continue';
  static const _homeMusicKey = 'home_music';
  static const _syncKey = 'sync';
  static const _maxHeightKey = 'max_height';
  static const _bufferKey = 'buffer_mb';
  static const _waitKey = 'server_wait_min';

  /// Wählbare Bildhöhen für „Qualität“; 0 = Original
  static const qualities = [0, 1080, 720, 480];

  /// Wählbare Größen des Puffers voraus in MB; die erste ist die Vorgabe
  static const buffers = [256, 512, 1024, 2048];

  /// Puffer auf dem Gerätespeicher statt im Arbeitsspeicher (nur Apps), in MB
  static const diskBuffers = [4096, 8192, 16384];

  /// Wählbare Wartezeiten auf den Server in Minuten; Vorgabe 2. Der Server wartet höchstens
  /// so lange wie die längste (`FIRST_CHUNK` in `routes/transcode.rs`).
  static const waits = [1, 2, 5, 10];
  static const defaultWait = 2;

  /// Was mit dem Konto wandert
  static const _shared = [
    _appearanceKey,
    _localeKey,
    _glowKey,
    _accentKey,
    _titleColorKey,
    _autoplayKey,
    _audioKey,
    _subtitleKey,
    _homeContinueKey,
    _homeMusicKey,
  ];

  /// Stärke des Farbscheins, wenn nichts eingestellt ist (so wie im Entwurf)
  static const defaultGlow = .7;
  static const supportedLanguages = ['de', 'en'];

  /// Sprachen für Ton und Untertitel, wie die Dateien sie nennen; leer = keine Vorgabe
  static const trackLanguages = ['', 'de', 'en'];

  final SharedPreferences _prefs;
  Api? _api;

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

  /// Nach einer Folge läuft die nächste von selbst
  bool get autoplayNext => _prefs.getBool(_autoplayKey) ?? true;

  /// Bevorzugte Sprache der Tonspur; leer: die der Datei
  String get audioLanguage => _prefs.getString(_audioKey) ?? '';

  /// Untertitel in dieser Sprache einschalten; leer: aus
  String get subtitleLanguage => _prefs.getString(_subtitleKey) ?? '';

  /// Höchste Bildhöhe beim Abspielen auf diesem Gerät; `null`: Original. Gilt je Gerät,
  /// weil das Handy unterwegs anderes braucht als der Rechner zu Hause.
  int? get maxHeight => switch (_prefs.getInt(_maxHeightKey)) {
    null || 0 => null,
    final height => height,
  };

  Future<void> setMaxHeight(int? height) async {
    await _prefs.setInt(_maxHeightKey, height ?? 0);
    notifyListeners();
  }

  /// Puffer voraus beim Abspielen in MB. Gilt je Gerät, weil der Arbeitsspeicher je Gerät
  /// verschieden ist.
  int get bufferMb => switch (_prefs.getInt(_bufferKey)) {
    final mb? when buffers.contains(mb) || diskBuffers.contains(mb) => mb,
    _ => buffers.first,
  };

  /// Liegt der Puffer auf dem Gerätespeicher? Vorgabe: nein
  bool get bufferOnDisk => diskBuffers.contains(bufferMb);

  Future<void> setBufferMb(int mb) async {
    await _prefs.setInt(_bufferKey, mb);
    notifyListeners();
  }

  /// So lange wartet der Player, bis der Server das erste Stück einer Umwandlung liefert.
  /// Gilt je Gerät wie der Puffer.
  int get serverWaitMin => switch (_prefs.getInt(_waitKey)) {
    final min? when waits.contains(min) => min,
    _ => defaultWait,
  };

  Future<void> setServerWaitMin(int min) async {
    await _prefs.setInt(_waitKey, min);
    notifyListeners();
  }

  bool get homeContinue => _prefs.getBool(_homeContinueKey) ?? true;
  bool get homeMusic => _prefs.getBool(_homeMusicKey) ?? true;

  bool get sameOnAllDevices => _prefs.getBool(_syncKey) ?? false;

  Future<void> setTitleColor(bool value) => _set(_titleColorKey, value);
  Future<void> setGlow(double value) => _set(_glowKey, value);
  Future<void> setAccent(int index) => _set(_accentKey, index);
  Future<void> setAppearance(Appearance value) =>
      _set(_appearanceKey, value.name);
  Future<void> setLanguage(String code) => _set(_localeKey, code);
  Future<void> setAutoplayNext(bool value) => _set(_autoplayKey, value);
  Future<void> setAudioLanguage(String code) => _set(_audioKey, code);
  Future<void> setSubtitleLanguage(String code) => _set(_subtitleKey, code);
  Future<void> setHomeContinue(bool value) => _set(_homeContinueKey, value);
  Future<void> setHomeMusic(bool value) => _set(_homeMusicKey, value);

  Future<bool> _store(String key, Object value) => switch (value) {
    final bool v => _prefs.setBool(key, v),
    final int v => _prefs.setInt(key, v),
    final double v => _prefs.setDouble(key, v),
    final String v => _prefs.setString(key, v),
    _ => Future.value(false),
  };

  Future<void> _set(String key, Object value) async {
    await _store(key, value);
    notifyListeners();
    if (sameOnAllDevices) await _send({key: value});
  }

  /// Schickt Einstellungen zum Konto. Ohne Netz bleibt es beim Gerät; beim nächsten
  /// Ändern geht der Wert wieder mit.
  Future<void> _send(Json values) async {
    try {
      await _api?.patch<void>('/me/preferences', values);
    } on ApiException {
      // Die Einstellung gilt auf diesem Gerät trotzdem
    }
  }

  /// Nach der Anmeldung: Hat das Konto „Auf allen Geräten gleich“ an, gelten seine
  /// Einstellungen auch hier.
  Future<void> attach(Api api) async {
    _api = api;
    try {
      final remote = await api.get<Json>('/me/preferences');
      if (remote[_syncKey] != true) return;
      for (final key in _shared) {
        final value = remote[key];
        // Der Farbschein kann als ganze Zahl ankommen
        if (key == _glowKey && value is num) {
          await _prefs.setDouble(key, value.toDouble());
        } else if (value is bool || value is int || value is String) {
          await _store(key, value as Object);
        }
      }
      await _prefs.setBool(_syncKey, true);
      notifyListeners();
    } on ApiException {
      // Ohne Antwort bleiben die Einstellungen des Geräts
    }
  }

  /// Nach dem Abmelden gehen keine Einstellungen mehr an den Server.
  void detach() => _api = null;

  Future<void> setSameOnAllDevices(bool on) async {
    await _prefs.setBool(_syncKey, on);
    notifyListeners();
    await _send({
      _syncKey: on,
      if (on)
        for (final key in _shared)
          if (_prefs.get(key) case final value?) key: value,
    });
  }
}
