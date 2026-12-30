import 'package:couchowl/core/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<AppSettings> load(Map<String, Object> values) {
    SharedPreferences.setMockInitialValues(values);
    return AppSettings.load();
  }

  test('Farbschein: OLED hat einen eigenen Wert, der bei 0 beginnt', () async {
    final settings = await load({'appearance': 'oled', 'glow_strength': .9});
    expect(settings.glow, 0);
    await settings.setGlow(.4);
    expect(settings.glow, .4);
    await settings.setAppearance(Appearance.dark);
    expect(settings.glow, .9);
  });

  test('Startseite: Vorgaben, alte Schalter und eigene Reihenfolge', () async {
    var settings = await load({});
    expect(settings.homeRows, HomeRow.defaults);
    // Die Schalter der Version davor gelten weiter, bis jemand sortiert
    settings = await load({'home_continue': false, 'home_music': false});
    expect(settings.homeRows, isNot(contains(HomeRow.continueWatching)));
    expect(settings.homeRows, isNot(contains(HomeRow.music)));
    await settings.setHomeRows([
      (HomeRow.music, true),
      (HomeRow.continueWatching, false),
    ]);
    // Gespeichert: Musik vorn, Weiterschauen aus, alles Übrige hinten und an
    expect(settings.homeRowsAll.take(2), [
      (HomeRow.music, true),
      (HomeRow.continueWatching, false),
    ]);
    expect(settings.homeRows.first, HomeRow.music);
    expect(settings.homeRows, contains(HomeRow.stale));
  });

  test('Werte außerhalb der Auswahl fallen auf die Vorgabe zurück', () async {
    final settings = await load({
      'seen_at': 42,
      'next_countdown': 7,
      'text_scale': 3.0,
      'downloads_limit_gb': 5,
    });
    expect(settings.seenAt, 90);
    expect(settings.nextCountdown, 10);
    expect(settings.textScale, 1.4);
    expect(settings.downloadLimitGb, 0);
    expect(settings.locale, isNull);
  });
}
