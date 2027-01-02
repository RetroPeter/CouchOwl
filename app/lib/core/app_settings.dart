import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'api.dart';
import 'image_store.dart';
import 'models.dart';

/// Intro oder Abspann: Knopf zeigen, von selbst springen oder nichts tun.
enum SkipMode { button, auto, off }

/// Lautstärke angleichen über ReplayGain-Werte aus den Tags
enum Normalize { off, track, album }

/// Hintergrund der Startseite
enum HomeBackground { plain, wall, title, custom }

/// Reihen der Startseite, die sich ein- und ausblenden und sortieren lassen
enum HomeRow {
  continueWatching,
  upNext,
  recommendations,
  newMovies,
  newShows,
  favorites,
  watchlist,
  stale,
  music;

  /// Wie bisher: alles an außer den neuen Reihen, die es vorher nicht gab
  static const defaults = [
    continueWatching,
    upNext,
    recommendations,
    newMovies,
    newShows,
    watchlist,
    music,
  ];
}

/// Darstellung: System folgt Hell/Dunkel des Geräts; OLED ist Dunkel mit echtem Schwarz.
enum Appearance { system, light, dark, oled }

/// Einstellungen dieses Geräts. Mit „Auf allen Geräten gleich“ liegen sie zusätzlich
/// beim Konto auf dem Server (`/me/preferences`) und gelten überall, wo es angemeldet ist.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs);

  static const _appearanceKey = 'appearance';
  static const _localeKey = 'locale';
  static const _glowKey = 'glow_strength';
  static const _oledGlowKey = 'glow_strength_oled';
  static const _accentKey = 'accent';
  static const _titleColorKey = 'title_color';
  static const _titleLogoKey = 'title_logo';
  static const _qualityBadgeKey = 'quality_badge';
  static const _autoplayKey = 'autoplay_next';
  static const _audioKey = 'audio_language';
  static const _subtitleKey = 'subtitle_language';
  static const _homeContinueKey = 'home_continue';
  static const _homeMusicKey = 'home_music';
  static const _syncKey = 'sync';
  static const _maxHeightKey = 'max_height';
  static const _bufferKey = 'buffer_mb';
  static const _waitKey = 'server_wait_min';
  static const _introKey = 'skip_intro';
  static const _creditsKey = 'skip_credits';
  static const _countdownKey = 'next_countdown';
  static const _seenAtKey = 'seen_at';
  static const _wifiKey = 'downloads_wifi_only';
  static const _downloadLimitKey = 'downloads_limit_gb';
  static const _imageCacheKey = 'image_cache_mb';
  static const _textScaleKey = 'text_scale';
  static const _motionKey = 'reduce_motion';
  static const _normalizeKey = 'normalize';
  static const _homeRowsKey = 'home_rows';
  static const _homeBackgroundKey = 'home_background';
  static const _homeDimKey = 'home_dim';
  static const _homeBlurKey = 'home_blur';

  /// Wählbare Grenzen für „Als gesehen markieren ab“ in Prozent; Vorgabe 90
  static const seenAts = [80, 85, 90, 95, 100];

  /// Höchstens so viele GB Downloads auf dem Gerät; 0 = keine Grenze
  static const downloadLimits = [0, 16, 32, 64, 128, 256];

  /// Wählbare Längen des Countdowns zur nächsten Folge in Sekunden; Vorgabe 10
  static const countdowns = [5, 10, 15, 20, 30];

  /// Wählbare Bildhöhen für „Qualität“; 0 = Original
  static const qualities = [0, 1080, 720, 480];

  /// Wählbare Größen des Puffers voraus in MB; die erste ist die Vorgabe. Mehr als 1024 MB
  /// im Arbeitsspeicher bringt iOS an die Speichergrenze der App.
  static const buffers = [256, 512, 1024];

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
    _oledGlowKey,
    _accentKey,
    _titleColorKey,
    _titleLogoKey,
    _qualityBadgeKey,
    _autoplayKey,
    _introKey,
    _creditsKey,
    _countdownKey,
    _seenAtKey,
    _textScaleKey,
    _motionKey,
    _normalizeKey,
    _homeRowsKey,
    _homeBackgroundKey,
    _homeDimKey,
    _homeBlurKey,
    _audioKey,
    _subtitleKey,
  ];

  /// Stärke des Farbscheins, wenn nichts eingestellt ist (so wie im Entwurf)
  static const defaultGlow = .7;

  /// Sprachen der App: jede Datei `lib/l10n/app_<code>.arb` ist eine; eine neue Sprache
  /// braucht hier nichts
  static List<String> get supportedLanguages => [
    for (final locale in L.supportedLocales) locale.languageCode,
  ];

  /// Name jeder Sprache in ihr selbst, für die Auswahl. Fehlt eine, steht ihr Kürzel da.
  static const languageNames = {
    'de': 'Deutsch',
    'en': 'English',
    'fr': 'Français',
    'es': 'Español',
    'it': 'Italiano',
    'nl': 'Nederlands',
    'pl': 'Polski',
    'pt': 'Português',
    'sv': 'Svenska',
    'cs': 'Čeština',
    'tr': 'Türkçe',
  };

  /// Sprachen für Ton und Untertitel, wie die Dateien sie nennen; leer = keine Vorgabe
  static const trackLanguages = ['', 'de', 'en'];

  final SharedPreferences _prefs;
  Api? _api;

  static Future<AppSettings> load() async {
    final settings = AppSettings._(await SharedPreferences.getInstance());
    ImageStore.limitMb = settings.imageCacheMb;
    return settings;
  }

  Appearance get appearance =>
      Appearance.values.asNameMap()[_prefs.getString(_appearanceKey)] ??
      Appearance.system;

  /// `null` = Sprache des Geräts
  Locale? get locale {
    final code = _prefs.getString(_localeKey);
    return code == null || code.isEmpty ? null : Locale(code);
  }

  /// Stärke des Farbscheins von 0 (aus) bis 1. OLED hat einen eigenen Wert, der bei 0
  /// beginnt, damit der Grund dort ganz schwarz bleibt.
  double get glow => appearance == Appearance.oled
      ? (_prefs.getDouble(_oledGlowKey) ?? 0).clamp(0, 1)
      : (_prefs.getDouble(_glowKey) ?? defaultGlow).clamp(0, 1);

  /// Nummer der festen Akzentfarbe in `Skin.accents`
  int get accent => _prefs.getInt(_accentKey) ?? 0;

  /// Seiten eines Titels färben sich nach seinem Plakat
  bool get titleColor => _prefs.getBool(_titleColorKey) ?? true;

  /// Logo statt Titelschrift auf der Titelseite, wenn der Titel eines hat
  bool get titleLogo => _prefs.getBool(_titleLogoKey) ?? true;

  /// Schild mit der Auflösung (HD, 4K) auf den Covern der Bibliothek
  bool get qualityBadge => _prefs.getBool(_qualityBadgeKey) ?? true;

  /// Nach einer Folge läuft die nächste von selbst
  bool get autoplayNext => _prefs.getBool(_autoplayKey) ?? true;

  SkipMode get skipIntro =>
      SkipMode.values.asNameMap()[_prefs.getString(_introKey)] ??
      SkipMode.button;
  SkipMode get skipCredits =>
      SkipMode.values.asNameMap()[_prefs.getString(_creditsKey)] ??
      SkipMode.button;

  /// So lange zählt die Karte „Nächste Folge“ herunter
  int get nextCountdown => switch (_prefs.getInt(_countdownKey)) {
    final s? when countdowns.contains(s) => s,
    _ => 10,
  };

  /// Ab so viel Prozent gilt eine Datei als gesehen
  int get seenAt => switch (_prefs.getInt(_seenAtKey)) {
    final p? when seenAts.contains(p) => p,
    _ => 90,
  };

  /// Downloads nur im WLAN; gilt je Gerät
  bool get downloadsWifiOnly => _prefs.getBool(_wifiKey) ?? true;

  /// Höchstens so viele GB Downloads; 0 = keine Grenze. Gilt je Gerät.
  int get downloadLimitGb => switch (_prefs.getInt(_downloadLimitKey)) {
    final gb? when downloadLimits.contains(gb) => gb,
    _ => 0,
  };

  /// Größe der Bild-Ablage auf dem Gerät in MB; 0 = aus. Gilt je Gerät.
  int get imageCacheMb => switch (_prefs.getInt(_imageCacheKey)) {
    final mb? when ImageStore.sizes.contains(mb) => mb,
    _ => ImageStore.defaultMb,
  };

  /// Textgröße der App als Faktor, 0,8 bis 1,4
  double get textScale =>
      (_prefs.getDouble(_textScaleKey) ?? 1).clamp(.8, 1.4).toDouble();

  /// Keine Übergänge und Einblendungen
  bool get reduceMotion => _prefs.getBool(_motionKey) ?? false;

  /// Lautstärke angleichen über ReplayGain: aus, je Lied oder je Album
  Normalize get normalize =>
      Normalize.values.asNameMap()[_prefs.getString(_normalizeKey)] ??
      Normalize.album;

  /// Reihen der Startseite, die zu sehen sind, in eigener Reihenfolge
  List<HomeRow> get homeRows => [
    for (final (row, on) in homeRowsAll)
      if (on) row,
  ];

  /// Alle Reihen in Reihenfolge, ausgeblendete mit `false`. Reihen einer späteren Version
  /// stehen hinten und sind an. Ohne gespeicherte Reihenfolge gelten die Vorgaben und die
  /// beiden Schalter der Version davor (Weiterschauen, Musik).
  List<(HomeRow, bool)> get homeRowsAll {
    final saved = _prefs.getStringList(_homeRowsKey);
    final rows = HomeRow.values.asNameMap();
    final listed = <HomeRow, bool>{
      for (final name in saved ?? const <String>[])
        ?rows[name.replaceFirst('-', '')]: !name.startsWith('-'),
    };
    bool before(HomeRow row) => switch (row) {
      HomeRow.continueWatching => _prefs.getBool(_homeContinueKey) ?? true,
      HomeRow.music => _prefs.getBool(_homeMusicKey) ?? true,
      _ => HomeRow.defaults.contains(row),
    };
    for (final row in HomeRow.values) {
      listed.putIfAbsent(row, () => saved == null ? before(row) : true);
    }
    return [for (final e in listed.entries) (e.key, e.value)];
  }

  /// Speichert Reihenfolge und Sichtbarkeit; ausgeblendete mit „-“ davor
  Future<void> setHomeRows(List<(HomeRow, bool)> rows) => _set(_homeRowsKey, [
    for (final (row, on) in rows) on ? row.name : '-${row.name}',
  ]);

  HomeBackground get homeBackground =>
      HomeBackground.values.asNameMap()[_prefs.getString(_homeBackgroundKey)] ??
      HomeBackground.plain;

  /// Abdunkeln des Hintergrunds 0 bis 0,9
  double get homeDim =>
      (_prefs.getDouble(_homeDimKey) ?? .55).clamp(0, .9).toDouble();

  /// Unschärfe des Hintergrunds 0 bis 1
  double get homeBlur =>
      (_prefs.getDouble(_homeBlurKey) ?? .3).clamp(0, 1).toDouble();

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

  bool get sameOnAllDevices => _prefs.getBool(_syncKey) ?? false;

  Future<void> setTitleColor(bool value) => _set(_titleColorKey, value);
  Future<void> setTitleLogo(bool value) => _set(_titleLogoKey, value);
  Future<void> setQualityBadge(bool value) => _set(_qualityBadgeKey, value);
  Future<void> setGlow(double value) =>
      _set(appearance == Appearance.oled ? _oledGlowKey : _glowKey, value);
  Future<void> setAccent(int index) => _set(_accentKey, index);
  Future<void> setAppearance(Appearance value) =>
      _set(_appearanceKey, value.name);
  Future<void> setLanguage(String code) => _set(_localeKey, code);
  Future<void> setAutoplayNext(bool value) => _set(_autoplayKey, value);
  Future<void> setAudioLanguage(String code) => _set(_audioKey, code);
  Future<void> setSkipIntro(SkipMode mode) => _set(_introKey, mode.name);
  Future<void> setSkipCredits(SkipMode mode) => _set(_creditsKey, mode.name);
  Future<void> setNextCountdown(int seconds) => _set(_countdownKey, seconds);
  Future<void> setSeenAt(int percent) => _set(_seenAtKey, percent);
  Future<void> setTextScale(double value) => _set(_textScaleKey, value);
  Future<void> setReduceMotion(bool value) => _set(_motionKey, value);
  Future<void> setNormalize(Normalize value) => _set(_normalizeKey, value.name);
  Future<void> setHomeBackground(HomeBackground value) =>
      _set(_homeBackgroundKey, value.name);
  Future<void> setHomeDim(double value) => _set(_homeDimKey, value);
  Future<void> setHomeBlur(double value) => _set(_homeBlurKey, value);

  // Downloads gelten je Gerät und wandern nicht mit dem Konto
  Future<void> setDownloadsWifiOnly(bool value) async {
    await _prefs.setBool(_wifiKey, value);
    notifyListeners();
  }

  Future<void> setImageCacheMb(int mb) async {
    await _prefs.setInt(_imageCacheKey, mb);
    ImageStore.limitMb = mb;
    // Kleiner gestellt: gleich auf die neue Größe bringen
    await (await ImageStore.open())?.trim();
    notifyListeners();
  }

  Future<void> setDownloadLimitGb(int gb) async {
    await _prefs.setInt(_downloadLimitKey, gb);
    notifyListeners();
  }

  Future<void> setSubtitleLanguage(String code) => _set(_subtitleKey, code);

  Future<bool> _store(String key, Object value) => switch (value) {
    final bool v => _prefs.setBool(key, v),
    final int v => _prefs.setInt(key, v),
    final double v => _prefs.setDouble(key, v),
    final String v => _prefs.setString(key, v),
    final List<String> v => _prefs.setStringList(key, v),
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
      if (remote[_syncKey] != true) {
        // Vorgaben des Verwalters für neue Konten: nur, wo dieses Gerät noch nichts hat
        var changed = false;
        for (final key in const [_audioKey, _subtitleKey]) {
          if (remote[key] case final String value
              when !_prefs.containsKey(key)) {
            await _prefs.setString(key, value);
            changed = true;
          }
        }
        if (changed) notifyListeners();
        return;
      }
      for (final key in _shared) {
        final value = remote[key];
        // Der Farbschein kann als ganze Zahl ankommen
        if (const [
              _glowKey,
              _oledGlowKey,
              _textScaleKey,
              _homeDimKey,
              _homeBlurKey,
            ].contains(key) &&
            value is num) {
          await _prefs.setDouble(key, value.toDouble());
        } else if (value is List) {
          await _store(key, [for (final v in value) '$v']);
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
        for (final key in _shared) key: ?_prefs.get(key),
    });
  }
}
