import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:couchowl/core/app_info.dart';
import 'package:couchowl/core/app_settings.dart';
import 'package:couchowl/core/session.dart';
import 'package:couchowl/main.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    PackageInfo.setMockInitialValues(
      appName: appName,
      packageName: 'test',
      version: '0.1.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await loadAppInfo();
    // Mit der echten Schrift messen; die Testschrift ist viel breiter
    final font = File('assets/fonts/Manrope.ttf').readAsBytesSync();
    await (FontLoader(
      'Manrope',
    )..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  for (final appearance in Appearance.values) {
    testWidgets('Anmeldeseite auf dem Handy, Darstellung ${appearance.name}', (
      tester,
    ) async {
      // Kleines Handy; ein Überlauf ließe den Test scheitern
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'appearance': appearance.name,
        'locale': 'de',
      });
      FlutterSecureStorage.setMockInitialValues({});
      final (session, settings) = await tester
          .runAsync(
            () async => (await Session.load(), await AppSettings.load()),
          )
          .then((v) => v!);
      await tester.pumpWidget(MediaApp(session: session, settings: settings));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(appName), findsOneWidget);
      expect(find.text('Server-Adresse'), findsOneWidget);
      // Ohne Server gibt es keine Felder für Benutzername und Passwort
      expect(find.text('Passwort'), findsNothing);

      // Leere Adresse: Hinweis am Feld, keine Anfrage
      await tester.tap(find.text('Verbinden'));
      await tester.pumpAndSettle();
      expect(find.text('Bitte ausfüllen'), findsOneWidget);
    });
  }
}
