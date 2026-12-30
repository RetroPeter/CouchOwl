import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:media_kit/media_kit.dart';

import 'core/app_info.dart';
import 'core/app_settings.dart';
import 'core/music_controls.dart';
import 'core/scope.dart';
import 'core/session.dart';
import 'l10n/app_localizations.dart';
import 'pages/home_page.dart';
import 'pages/login_page.dart';
import 'pages/now_playing.dart';
import 'theme/skin.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final (session, settings, _) = await (
    Session.load(),
    AppSettings.load(),
    loadAppInfo(),
  ).wait;
  await MusicControls.init();
  runApp(MediaApp(session: session, settings: settings));
}

class MediaApp extends StatelessWidget {
  const MediaApp({super.key, required this.session, required this.settings});

  final Session session;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([session, settings]),
    builder: (context, _) {
      final appearance = settings.appearance;
      final accent = Skin.accents[settings.accent % Skin.accents.length];
      Skin themed(Skin skin) => skin.themed(accent, settings.glow);
      return AppScope(
        session: session,
        settings: settings,
        child: MaterialApp(
          title: appName,
          navigatorKey: appNavigator,
          // Die Musikleiste schwebt über jeder Seite, nicht nur über der Musik
          builder: (context, child) => MusicBarHost(child: child!),
          debugShowCheckedModeBanner: false,
          theme: themed(Skin.light).toTheme(),
          darkTheme: themed(
            appearance == Appearance.oled ? Skin.oled : Skin.dark,
          ).toTheme(),
          themeMode: switch (appearance) {
            Appearance.system => ThemeMode.system,
            Appearance.light => ThemeMode.light,
            Appearance.dark || Appearance.oled => ThemeMode.dark,
          },
          locale: settings.locale,
          supportedLocales: L.supportedLocales,
          localizationsDelegates: const [
            L.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // Ein Wechsel der Anmeldung baut alles neu auf, damit keine Daten des vorigen Kontos bleiben.
          home: session.signedIn
              ? HomePage(key: ValueKey(session.user!.id))
              : const LoginPage(),
        ),
      );
    },
  );
}
