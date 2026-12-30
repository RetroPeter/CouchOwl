import 'package:couchowl/l10n/app_localizations.dart';
import 'package:couchowl/pages/player_settings.dart';
import 'package:couchowl/theme/skin.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Einstellungen im Player: Auswahl öffnet sich an derselben Stelle, '
    'das Menü endet erst danach',
    (tester) async {
      double? rate;
      var done = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: Skin.dark.toTheme(),
          locale: const Locale('de'),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  await showPlayerSettings(
                    context,
                    fit: PlayerFit.auto,
                    rate: 1,
                    repeat: false,
                    quality: null,
                    onFit: (_) {},
                    onRate: (r) => rate = r,
                    onRepeat: (_) {},
                    onQuality: null,
                    info: () async => [('Weg', 'Direkt abgespielt')],
                  );
                  done = true;
                },
                child: const Text('öffnen'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('öffnen'));
      await tester.pumpAndSettle();
      // Ohne Umwandlung keine Qualität
      expect(find.text('Qualität'), findsNothing);
      expect(find.text('1×'), findsOneWidget);
      await tester.tap(find.text('Geschwindigkeit'));
      await tester.pumpAndSettle();
      // Die Auswahl ist offen, das Menü gilt noch nicht als fertig
      expect(done, false);
      await tester.tap(find.text('1,5×'));
      await tester.pumpAndSettle();
      expect((rate, done), (1.5, true));
      // Wiedergabeinformationen: reine Angaben
      await tester.tap(find.text('öffnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wiedergabeinformationen'));
      await tester.pumpAndSettle();
      expect(find.text('Direkt abgespielt'), findsOneWidget);
    },
  );
}
