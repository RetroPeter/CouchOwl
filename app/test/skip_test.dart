import 'package:couchowl/core/app_settings.dart';
import 'package:couchowl/core/media.dart';
import 'package:couchowl/pages/player_skip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const s = Duration(seconds: 1);
  final withSegments = MediaFile.fromJson({
    'id': 1,
    'name': 'a.mkv',
    'size': 1,
    'intro': [60, 120],
    'credits': 1250,
  });
  final plain = MediaFile.fromJson({'id': 2, 'name': 'b.mkv', 'size': 1});
  const length = Duration(seconds: 1300);

  Future<AppSettings> settings([Map<String, Object> values = const {}]) {
    SharedPreferences.setMockInitialValues(values);
    return AppSettings.load();
  }

  SkipOffer? at(
    AppSettings settings,
    int second, {
    MediaFile? file,
    bool next = true,
    bool cancelled = false,
  }) => skipOfferAt(
    position: s * second,
    duration: length,
    file: file ?? withSegments,
    hasNext: next,
    nextCancelled: cancelled,
    settings: settings,
  );

  test('Intro: Knopf nur innerhalb, automatisch nach Einstellung', () async {
    final normal = await settings();
    expect(at(normal, 30), isNull);
    expect(
      at(normal, 61),
      isA<SkipTo>()
          .having((o) => o.target, 'Ziel', s * 120)
          .having((o) => o.auto, 'auto', false),
    );
    expect(at(normal, 119), isNull);
    final auto = await settings({'skip_intro': 'auto'});
    expect(at(auto, 61), isA<SkipTo>().having((o) => o.auto, 'auto', true));
    expect(at(await settings({'skip_intro': 'off'}), 61), isNull);
  });

  test('Nächste Folge: ab dem Abspann, sonst kurz vor Schluss', () async {
    final normal = await settings();
    expect(
      at(normal, 1253),
      isA<NextUp>().having((o) => o.left, 'Rest', s * 7),
    );
    expect(
      at(normal, 1270),
      isA<NextUp>().having((o) => o.left, 'Rest', Duration.zero),
    );
    expect(at(normal, 1280, file: plain), isNull);
    expect(
      at(normal, 1295, file: plain),
      isA<NextUp>().having((o) => o.left, 'Rest', s * 5),
    );
    // Abgebrochen oder ohne Weiterspielen: Abspann überspringen statt Karte
    expect(
      at(normal, 1253, cancelled: true),
      isA<SkipTo>().having((o) => o.credits, 'Abspann', true),
    );
    expect(at(await settings({'autoplay_next': false}), 1253), isA<SkipTo>());
    expect(
      at(normal, 1253, next: false),
      isA<SkipTo>().having((o) => o.target, 'Ende', length),
    );
    expect(
      at(await settings({'next_countdown': 20}), 1253),
      isA<NextUp>().having((o) => o.left, 'Rest', s * 17),
    );
  });
}
