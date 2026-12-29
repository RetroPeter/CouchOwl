import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:couchowl/core/media.dart';
import 'package:couchowl/theme/skin.dart';

/// Kontrast nach WCAG zwischen zwei Farben.
double contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return (la > lb ? la + .05 : lb + .05) / (la > lb ? lb + .05 : la + .05);
}

void main() {
  test('Farbe vom Server: nur „#RRGGBB“ zählt', () {
    Color? parse(Object? color) => TitleSummary.fromJson({
      'id': 1,
      'library_id': 1,
      'kind': 'movie',
      'title': 'T',
      'has_poster': false,
      'has_backdrop': false,
      'color': color,
    }).color;
    expect(parse('#D65C34'), const Color(0xFFD65C34));
    for (final bad in [null, '', 'D65C34', '#D65C3', '#GGGGGG', '#D65C3400']) {
      expect(parse(bad), isNull, reason: '$bad');
    }
  });

  test('Bei jedem Farbton bleiben Schrift und Knöpfe lesbar', () {
    for (var hue = 0.0; hue < 360; hue += 15) {
      final seed = HSLColor.fromAHSL(1, hue, .7, .5).toColor();
      for (final base in [Skin.dark, Skin.oled, Skin.light]) {
        final skin = base.tinted(seed, .7);
        final at = 'Farbton $hue, ${base.brightness}';
        expect(skin.brightness, base.brightness);
        expect(
          contrast(skin.text, skin.background),
          greaterThan(7),
          reason: at,
        );
        expect(
          contrast(skin.muted, skin.background),
          greaterThan(4.5),
          reason: at,
        );
        expect(
          contrast(skin.accent, skin.background),
          greaterThan(4.5),
          reason: at,
        );
        expect(contrast(skin.onFill, skin.fill), greaterThan(4.5), reason: at);
      }
    }
    // Der Farbton kommt vom Plakat; OLED bleibt schwarz
    final green = Skin.dark.tinted(const Color(0xFF1E9E6B), .7);
    expect(HSLColor.fromColor(green.accent).hue, closeTo(156, 1));
    expect(HSLColor.fromColor(green.background).hue, closeTo(156, 3));
    expect(
      Skin.oled.tinted(const Color(0xFF1E9E6B), .7).background,
      const Color(0xFF000000),
    );
  });
}
