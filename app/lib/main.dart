import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:media_kit/media_kit.dart';

import 'core/app_info.dart';
import 'core/app_settings.dart';
import 'core/downloads.dart';
import 'core/music.dart' show MusicPlayer;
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
  // Die Musik gleicht die Lautstärke nach der Einstellung an, auch wenn sie sich ändert
  void normalize() => MusicPlayer.instance.normalize = settings.normalize;
  normalize();
  settings.addListener(normalize);
  // Downloads laufen über das System weiter; nach dem Start gelten die Einstellungen
  final downloads = Downloads.instance;
  if (downloads.supported) {
    unawaited(
      downloads.start().then((_) {
        void apply() => downloads.configure(
          wifiOnly: settings.downloadsWifiOnly,
          limitGb: settings.downloadLimitGb,
        );
        apply();
        settings.addListener(apply);
      }),
    );
  }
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
      ThemeData themed(Skin skin) {
        final theme = skin.themed(accent, settings.glow).toTheme();
        return settings.reduceMotion
            ? theme.copyWith(pageTransitionsTheme: _still)
            : theme;
      }

      return AppScope(
        session: session,
        settings: settings,
        child: MaterialApp(
          // Mit eigenem Servernamen heißt der Browser-Tab so
          title: switch (session.system?.serverName) {
            final name? when name.isNotEmpty => name,
            _ => appName,
          },
          navigatorKey: appNavigator,
          // Die Musikleiste schwebt über jeder Seite, nicht nur über der Musik
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              // Textgröße der App über die des Systems; „Bewegungen reduzieren“ schaltet
              // Übergänge ab wie die Einstellung des Systems
              data: media.copyWith(
                textScaler: TextScaler.linear(
                  media.textScaler.scale(1) * settings.textScale,
                ),
                disableAnimations:
                    media.disableAnimations || settings.reduceMotion,
              ),
              child: MusicBarHost(child: child!),
            );
          },
          debugShowCheckedModeBanner: false,
          theme: themed(Skin.light),
          darkTheme: themed(
            appearance == Appearance.oled ? Skin.oled : Skin.dark,
          ),
          // Ohne Bewegung: Seitenwechsel ohne Übergang
          themeAnimationDuration: settings.reduceMotion
              ? Duration.zero
              : kThemeAnimationDuration,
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

/// „Bewegungen reduzieren“: Seiten erscheinen ohne Übergang
final _still = PageTransitionsTheme(
  builders: {
    for (final platform in TargetPlatform.values) platform: _NoTransition(),
  },
);

class _NoTransition extends PageTransitionsBuilder {
  const _NoTransition();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
