import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L
/// returned by `L.of(context)`.
///
/// Applications need to include `L.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L.localizationsDelegates,
///   supportedLocales: L.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L.supportedLocales
/// property.
abstract class L {
  L(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L of(BuildContext context) {
    return Localizations.of<L>(context, L)!;
  }

  static const LocalizationsDelegate<L> delegate = _LDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appearance.
  ///
  /// In de, this message translates to:
  /// **'Darstellung'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In de, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In de, this message translates to:
  /// **'Hell'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In de, this message translates to:
  /// **'Dunkel'**
  String get themeDark;

  /// No description provided for @themeOled.
  ///
  /// In de, this message translates to:
  /// **'OLED'**
  String get themeOled;

  /// No description provided for @languageSetting.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get languageSetting;

  /// No description provided for @serverAddress.
  ///
  /// In de, this message translates to:
  /// **'Server-Adresse'**
  String get serverAddress;

  /// No description provided for @serverAddressHint.
  ///
  /// In de, this message translates to:
  /// **'z. B. 192.168.178.30:7070 oder https://medien.example.org'**
  String get serverAddressHint;

  /// No description provided for @connect.
  ///
  /// In de, this message translates to:
  /// **'Verbinden'**
  String get connect;

  /// No description provided for @username.
  ///
  /// In de, this message translates to:
  /// **'Benutzername'**
  String get username;

  /// No description provided for @password.
  ///
  /// In de, this message translates to:
  /// **'Passwort'**
  String get password;

  /// No description provided for @passwordRepeat.
  ///
  /// In de, this message translates to:
  /// **'Passwort wiederholen'**
  String get passwordRepeat;

  /// No description provided for @displayName.
  ///
  /// In de, this message translates to:
  /// **'Anzeigename'**
  String get displayName;

  /// No description provided for @login.
  ///
  /// In de, this message translates to:
  /// **'Anmelden'**
  String get login;

  /// No description provided for @logout.
  ///
  /// In de, this message translates to:
  /// **'Abmelden'**
  String get logout;

  /// No description provided for @loginWelcome.
  ///
  /// In de, this message translates to:
  /// **'Willkommen zurück'**
  String get loginWelcome;

  /// No description provided for @setupTitle.
  ///
  /// In de, this message translates to:
  /// **'Server einrichten'**
  String get setupTitle;

  /// No description provided for @setupIntro.
  ///
  /// In de, this message translates to:
  /// **'Lege das erste Konto an. Es wird der Verwalter des Servers.'**
  String get setupIntro;

  /// No description provided for @setupCreate.
  ///
  /// In de, this message translates to:
  /// **'Konto anlegen'**
  String get setupCreate;

  /// No description provided for @passwordsDiffer.
  ///
  /// In de, this message translates to:
  /// **'Die Passwörter stimmen nicht überein.'**
  String get passwordsDiffer;

  /// No description provided for @fieldRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte ausfüllen'**
  String get fieldRequired;

  /// No description provided for @changeServer.
  ///
  /// In de, this message translates to:
  /// **'Server wechseln'**
  String get changeServer;

  /// No description provided for @appVersion.
  ///
  /// In de, this message translates to:
  /// **'App {version}'**
  String appVersion(String version);

  /// No description provided for @serverVersion.
  ///
  /// In de, this message translates to:
  /// **'Server {version}'**
  String serverVersion(String version);

  /// No description provided for @roleAdmin.
  ///
  /// In de, this message translates to:
  /// **'Verwalter'**
  String get roleAdmin;

  /// No description provided for @roleUser.
  ///
  /// In de, this message translates to:
  /// **'Benutzer'**
  String get roleUser;

  /// No description provided for @errorNetwork.
  ///
  /// In de, this message translates to:
  /// **'Server nicht erreichbar. Prüfe die Adresse und deine Verbindung.'**
  String get errorNetwork;

  /// No description provided for @errorApp.
  ///
  /// In de, this message translates to:
  /// **'In der App ist ein unerwarteter Fehler aufgetreten. Bitte versuche es noch einmal.'**
  String get errorApp;

  /// No description provided for @errorAppWeb.
  ///
  /// In de, this message translates to:
  /// **'In der App ist ein unerwarteter Fehler aufgetreten. Einzelheiten stehen in der Konsole des Browsers (F12).'**
  String get errorAppWeb;

  /// No description provided for @errorGeneric.
  ///
  /// In de, this message translates to:
  /// **'Etwas ist schiefgelaufen ({code}).'**
  String errorGeneric(String code);

  /// No description provided for @err_wrong_server.
  ///
  /// In de, this message translates to:
  /// **'Dies ist kein {name}.'**
  String err_wrong_server(String name);

  /// No description provided for @err_invalid_credentials.
  ///
  /// In de, this message translates to:
  /// **'Benutzername oder Passwort ist falsch.'**
  String get err_invalid_credentials;

  /// No description provided for @err_too_many_attempts.
  ///
  /// In de, this message translates to:
  /// **'Zu viele Fehlversuche. Bitte warte 15 Minuten.'**
  String get err_too_many_attempts;

  /// No description provided for @err_unauthorized.
  ///
  /// In de, this message translates to:
  /// **'Bitte melde dich erneut an.'**
  String get err_unauthorized;

  /// No description provided for @err_forbidden.
  ///
  /// In de, this message translates to:
  /// **'Dafür fehlen dir die Rechte.'**
  String get err_forbidden;

  /// No description provided for @err_already_exists.
  ///
  /// In de, this message translates to:
  /// **'Das gibt es schon.'**
  String get err_already_exists;

  /// No description provided for @err_already_set_up.
  ///
  /// In de, this message translates to:
  /// **'Der Server ist schon eingerichtet.'**
  String get err_already_set_up;

  /// No description provided for @err_password_too_short.
  ///
  /// In de, this message translates to:
  /// **'Das Passwort ist zu kurz (mindestens 8 Zeichen).'**
  String get err_password_too_short;

  /// No description provided for @err_password_too_long.
  ///
  /// In de, this message translates to:
  /// **'Das Passwort ist zu lang.'**
  String get err_password_too_long;

  /// No description provided for @err_invalid_username.
  ///
  /// In de, this message translates to:
  /// **'Ungültiger Benutzername.'**
  String get err_invalid_username;

  /// No description provided for @err_network_not_allowed.
  ///
  /// In de, this message translates to:
  /// **'Der Server nimmt nur Anmeldungen aus dem Heimnetz oder per VPN an.'**
  String get err_network_not_allowed;

  /// No description provided for @err_http_not_local.
  ///
  /// In de, this message translates to:
  /// **'Unverschlüsselt (http) verbindet die App nur ins eigene Netz. Für diese Adresse bitte https verwenden.'**
  String get err_http_not_local;

  /// No description provided for @err_invalid_server_url.
  ///
  /// In de, this message translates to:
  /// **'Das ist keine gültige Server-Adresse.'**
  String get err_invalid_server_url;

  /// No description provided for @err_certificate.
  ///
  /// In de, this message translates to:
  /// **'Das Zertifikat des Servers ist ungültig. Die App verbindet deshalb nicht.'**
  String get err_certificate;

  /// No description provided for @loginWho.
  ///
  /// In de, this message translates to:
  /// **'Wer schaut heute?'**
  String get loginWho;

  /// No description provided for @loginGo.
  ///
  /// In de, this message translates to:
  /// **'Los'**
  String get loginGo;

  /// No description provided for @loginOtherAccount.
  ///
  /// In de, this message translates to:
  /// **'Anderes Konto'**
  String get loginOtherAccount;

  /// No description provided for @loginBackToAccounts.
  ///
  /// In de, this message translates to:
  /// **'Zurück zu den Konten'**
  String get loginBackToAccounts;

  /// No description provided for @loginPasswordFor.
  ///
  /// In de, this message translates to:
  /// **'Passwort für {name}'**
  String loginPasswordFor(String name);

  /// No description provided for @loginSettingsTitle.
  ///
  /// In de, this message translates to:
  /// **'Anmeldeseite'**
  String get loginSettingsTitle;

  /// No description provided for @loginSettingsIntro.
  ///
  /// In de, this message translates to:
  /// **'Konten und Plakatwand erscheinen nur im Heimnetz oder per VPN. Von außen fragt der Server immer nach Benutzername und Passwort.'**
  String get loginSettingsIntro;

  /// No description provided for @loginShowAccounts.
  ///
  /// In de, this message translates to:
  /// **'Konten zeigen'**
  String get loginShowAccounts;

  /// No description provided for @loginShowAccountsHint.
  ///
  /// In de, this message translates to:
  /// **'Kacheln mit den Namen aller Konten statt Eingabe des Benutzernamens'**
  String get loginShowAccountsHint;

  /// No description provided for @loginShowWall.
  ///
  /// In de, this message translates to:
  /// **'Plakatwand zeigen'**
  String get loginShowWall;

  /// No description provided for @loginShowWallHint.
  ///
  /// In de, this message translates to:
  /// **'Plakate aus der Bibliothek als Hintergrund, ohne Titel'**
  String get loginShowWallHint;

  /// No description provided for @loginWallMaxAge.
  ///
  /// In de, this message translates to:
  /// **'Plakatwand: Titel bis'**
  String get loginWallMaxAge;

  /// No description provided for @loginWallMaxAgeHint.
  ///
  /// In de, this message translates to:
  /// **'Titel ohne bekannte Freigabe erscheinen nur ohne Grenze.'**
  String get loginWallMaxAgeHint;

  /// No description provided for @ageRating.
  ///
  /// In de, this message translates to:
  /// **'FSK {age}'**
  String ageRating(int age);

  /// No description provided for @ageNoLimit.
  ///
  /// In de, this message translates to:
  /// **'Keine Grenze'**
  String get ageNoLimit;

  /// No description provided for @loginWallMinTitles.
  ///
  /// In de, this message translates to:
  /// **'Plakatwand ab'**
  String get loginWallMinTitles;

  /// No description provided for @loginWallMinTitlesHint.
  ///
  /// In de, this message translates to:
  /// **'Mit weniger passenden Titeln bleibt der Hintergrund schlicht.'**
  String get loginWallMinTitlesHint;

  /// No description provided for @titlesCount.
  ///
  /// In de, this message translates to:
  /// **'{count} Titeln'**
  String titlesCount(int count);

  /// No description provided for @back.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get back;

  /// No description provided for @err_invalid_setting.
  ///
  /// In de, this message translates to:
  /// **'Dieser Wert ist nicht erlaubt.'**
  String get err_invalid_setting;

  /// No description provided for @menuLibraries.
  ///
  /// In de, this message translates to:
  /// **'Bibliotheken'**
  String get menuLibraries;

  /// No description provided for @menuAccount.
  ///
  /// In de, this message translates to:
  /// **'Konto und Einstellungen'**
  String get menuAccount;

  /// No description provided for @homeNoLibrariesAdmin.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Bibliothek. Lege eine an, damit der Server deine Filme und Serien einliest.'**
  String get homeNoLibrariesAdmin;

  /// No description provided for @homeNoLibrariesUser.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Bibliothek. Der Verwalter muss erst eine anlegen.'**
  String get homeNoLibrariesUser;

  /// No description provided for @homeLibraryEmpty.
  ///
  /// In de, this message translates to:
  /// **'Hier ist noch nichts eingelesen.'**
  String get homeLibraryEmpty;

  /// No description provided for @librariesIntro.
  ///
  /// In de, this message translates to:
  /// **'Die Ordner, die der Server einliest. Neu einlesen holt neue und geänderte Dateien.'**
  String get librariesIntro;

  /// No description provided for @removeFromContinue.
  ///
  /// In de, this message translates to:
  /// **'{title} aus Weiterschauen nehmen'**
  String removeFromContinue(String title);

  /// No description provided for @playerEndsAt.
  ///
  /// In de, this message translates to:
  /// **'Endet um {time}'**
  String playerEndsAt(String time);

  /// No description provided for @aspectAuto.
  ///
  /// In de, this message translates to:
  /// **'Automatisch'**
  String get aspectAuto;

  /// No description provided for @aspectFill.
  ///
  /// In de, this message translates to:
  /// **'Füllen'**
  String get aspectFill;

  /// No description provided for @aspectStretch.
  ///
  /// In de, this message translates to:
  /// **'Strecken'**
  String get aspectStretch;

  /// No description provided for @playerAspect.
  ///
  /// In de, this message translates to:
  /// **'Seitenverhältnis'**
  String get playerAspect;

  /// No description provided for @playerSpeed.
  ///
  /// In de, this message translates to:
  /// **'Geschwindigkeit'**
  String get playerSpeed;

  /// No description provided for @playerRepeat.
  ///
  /// In de, this message translates to:
  /// **'Wiederholen'**
  String get playerRepeat;

  /// No description provided for @repeatOff.
  ///
  /// In de, this message translates to:
  /// **'Aus'**
  String get repeatOff;

  /// No description provided for @repeatOn.
  ///
  /// In de, this message translates to:
  /// **'Titel wiederholen'**
  String get repeatOn;

  /// No description provided for @playerInfo.
  ///
  /// In de, this message translates to:
  /// **'Wiedergabeinformationen'**
  String get playerInfo;

  /// No description provided for @infoWay.
  ///
  /// In de, this message translates to:
  /// **'Weg'**
  String get infoWay;

  /// No description provided for @infoPicture.
  ///
  /// In de, this message translates to:
  /// **'Bild'**
  String get infoPicture;

  /// No description provided for @infoSound.
  ///
  /// In de, this message translates to:
  /// **'Ton'**
  String get infoSound;

  /// No description provided for @infoContainer.
  ///
  /// In de, this message translates to:
  /// **'Verpackung'**
  String get infoContainer;

  /// No description provided for @infoBuffered.
  ///
  /// In de, this message translates to:
  /// **'Geladen voraus'**
  String get infoBuffered;

  /// No description provided for @seconds.
  ///
  /// In de, this message translates to:
  /// **'{count} s'**
  String seconds(int count);

  /// No description provided for @chapterPrevious.
  ///
  /// In de, this message translates to:
  /// **'Kapitel zurück'**
  String get chapterPrevious;

  /// No description provided for @chapterNext.
  ///
  /// In de, this message translates to:
  /// **'Kapitel vor'**
  String get chapterNext;

  /// No description provided for @syncPlay.
  ///
  /// In de, this message translates to:
  /// **'SyncPlay'**
  String get syncPlay;

  /// No description provided for @favorite.
  ///
  /// In de, this message translates to:
  /// **'Favorit'**
  String get favorite;

  /// No description provided for @airPlay.
  ///
  /// In de, this message translates to:
  /// **'AirPlay'**
  String get airPlay;

  /// No description provided for @infoSpeed.
  ///
  /// In de, this message translates to:
  /// **'Lädt gerade mit'**
  String get infoSpeed;

  /// No description provided for @infoBitrate.
  ///
  /// In de, this message translates to:
  /// **'Film braucht im Schnitt'**
  String get infoBitrate;

  /// No description provided for @mbits.
  ///
  /// In de, this message translates to:
  /// **'{value} Mbit/s'**
  String mbits(double value);

  /// No description provided for @infoSpeedNote.
  ///
  /// In de, this message translates to:
  /// **'Ist der Puffer voll, lädt der Player nicht nach; dann steht hier wenig. Aussagekräftig ist der Wert kurz nach dem Start oder nach einem Sprung. Liegt er dauerhaft unter dem, was der Film braucht, reicht die Verbindung nicht.'**
  String get infoSpeedNote;

  /// No description provided for @personBorn.
  ///
  /// In de, this message translates to:
  /// **'* {date}'**
  String personBorn(String date);

  /// No description provided for @personAge.
  ///
  /// In de, this message translates to:
  /// **'{years} Jahre'**
  String personAge(int years);

  /// No description provided for @personDied.
  ///
  /// In de, this message translates to:
  /// **'† {date}'**
  String personDied(String date);

  /// No description provided for @personDiedAge.
  ///
  /// In de, this message translates to:
  /// **'mit {years} Jahren'**
  String personDiedAge(int years);

  /// No description provided for @personNoBio.
  ///
  /// In de, this message translates to:
  /// **'Keine Biografie vorhanden'**
  String get personNoBio;

  /// No description provided for @personMore.
  ///
  /// In de, this message translates to:
  /// **'Mehr lesen'**
  String get personMore;

  /// No description provided for @personLess.
  ///
  /// In de, this message translates to:
  /// **'Weniger'**
  String get personLess;

  /// No description provided for @personSource.
  ///
  /// In de, this message translates to:
  /// **'Quelle: TMDB'**
  String get personSource;

  /// No description provided for @unlockScreen.
  ///
  /// In de, this message translates to:
  /// **'Entsperren'**
  String get unlockScreen;

  /// No description provided for @infoDecoder.
  ///
  /// In de, this message translates to:
  /// **'Bild entpackt mit'**
  String get infoDecoder;

  /// No description provided for @decoderHardware.
  ///
  /// In de, this message translates to:
  /// **'Grafikchip ({name})'**
  String decoderHardware(String name);

  /// No description provided for @decoderSoftware.
  ///
  /// In de, this message translates to:
  /// **'Prozessor'**
  String get decoderSoftware;

  /// No description provided for @infoDropped.
  ///
  /// In de, this message translates to:
  /// **'Verworfene Bilder'**
  String get infoDropped;

  /// No description provided for @musicRepeatAll.
  ///
  /// In de, this message translates to:
  /// **'Alles wiederholen'**
  String get musicRepeatAll;

  /// No description provided for @musicRepeatOne.
  ///
  /// In de, this message translates to:
  /// **'Stück wiederholen'**
  String get musicRepeatOne;

  /// No description provided for @musicNoLyrics.
  ///
  /// In de, this message translates to:
  /// **'Kein Liedtext vorhanden'**
  String get musicNoLyrics;

  /// No description provided for @playlistNew.
  ///
  /// In de, this message translates to:
  /// **'Neue Playlist'**
  String get playlistNew;

  /// No description provided for @playlistRename.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen'**
  String get playlistRename;

  /// No description provided for @playlistDelete.
  ///
  /// In de, this message translates to:
  /// **'Playlist löschen'**
  String get playlistDelete;

  /// No description provided for @playlistName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get playlistName;

  /// No description provided for @playlistAdded.
  ///
  /// In de, this message translates to:
  /// **'Zur Playlist hinzugefügt'**
  String get playlistAdded;

  /// No description provided for @playlistAddTo.
  ///
  /// In de, this message translates to:
  /// **'Zur Playlist hinzufügen'**
  String get playlistAddTo;

  /// No description provided for @playlistEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Stücke. Füge sie über das Menü an einem Stück im Album hinzu.'**
  String get playlistEmpty;

  /// No description provided for @playlistDeleteConfirm.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ löschen? Die Stücke selbst bleiben.'**
  String playlistDeleteConfirm(String name);

  /// No description provided for @musicFavorites.
  ///
  /// In de, this message translates to:
  /// **'Lieblingslieder'**
  String get musicFavorites;

  /// No description provided for @musicFavoritesEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Lieblingslieder. Tippe beim Hören auf das Herz.'**
  String get musicFavoritesEmpty;

  /// No description provided for @musicFavoriteAdd.
  ///
  /// In de, this message translates to:
  /// **'Zu den Lieblingsliedern'**
  String get musicFavoriteAdd;

  /// No description provided for @musicFavoriteRemove.
  ///
  /// In de, this message translates to:
  /// **'Aus den Lieblingsliedern'**
  String get musicFavoriteRemove;

  /// No description provided for @favorites.
  ///
  /// In de, this message translates to:
  /// **'Favoriten'**
  String get favorites;

  /// No description provided for @backupRestore.
  ///
  /// In de, this message translates to:
  /// **'Zurückspielen'**
  String get backupRestore;

  /// No description provided for @backupRestoreConfirm.
  ///
  /// In de, this message translates to:
  /// **'Sicherung vom {date} zurückspielen?'**
  String backupRestoreConfirm(String date);

  /// No description provided for @backupRestoreText.
  ///
  /// In de, this message translates to:
  /// **'Alles seit dieser Sicherung geht verloren: Konten, Gesehen, Bearbeitungen. Der jetzige Stand wird vorher selbst gesichert. Danach startet der Server neu; wer sich seit der Sicherung angemeldet hat, meldet sich neu an.'**
  String get backupRestoreText;

  /// No description provided for @backupRestoring.
  ///
  /// In de, this message translates to:
  /// **'Der Server spielt die Sicherung zurück und startet neu. Das dauert einen Moment.'**
  String get backupRestoring;

  /// No description provided for @transcodeSoftwareHint.
  ///
  /// In de, this message translates to:
  /// **'Der Server wandelt ohne Grafikeinheit um. Bis 1080p klappt das meist flüssig, 4K kaum. Spielt eine Datei direkt, betrifft dich das nicht. Mit einer Grafikeinheit (Intel, AMD, NVIDIA) im Server geht es schneller.'**
  String get transcodeSoftwareHint;

  /// No description provided for @bufferOnDevice.
  ///
  /// In de, this message translates to:
  /// **'{gb} GB auf dem Gerät'**
  String bufferOnDevice(int gb);

  /// No description provided for @plotHeading.
  ///
  /// In de, this message translates to:
  /// **'Handlung'**
  String get plotHeading;

  /// No description provided for @castShowAll.
  ///
  /// In de, this message translates to:
  /// **'Alle {count} anzeigen'**
  String castShowAll(int count);

  /// No description provided for @aboutShow.
  ///
  /// In de, this message translates to:
  /// **'Über die Serie'**
  String get aboutShow;

  /// No description provided for @tabEpisodes.
  ///
  /// In de, this message translates to:
  /// **'Folgen'**
  String get tabEpisodes;

  /// No description provided for @episodeLong.
  ///
  /// In de, this message translates to:
  /// **'Staffel {season} · Folge {episode}'**
  String episodeLong(int season, int episode);

  /// No description provided for @episodeNoPlot.
  ///
  /// In de, this message translates to:
  /// **'Keine Beschreibung vorhanden'**
  String get episodeNoPlot;

  /// No description provided for @fromStart.
  ///
  /// In de, this message translates to:
  /// **'Von vorn'**
  String get fromStart;

  /// No description provided for @parentalHeading.
  ///
  /// In de, this message translates to:
  /// **'Jugendschutz'**
  String get parentalHeading;

  /// No description provided for @parentalMaxAge.
  ///
  /// In de, this message translates to:
  /// **'Höchste Altersfreigabe'**
  String get parentalMaxAge;

  /// No description provided for @parentalMaxAgeHint.
  ///
  /// In de, this message translates to:
  /// **'Titel darüber sieht das Konto nicht: in Listen, Suche und Startseite'**
  String get parentalMaxAgeHint;

  /// No description provided for @parentalUnrated.
  ///
  /// In de, this message translates to:
  /// **'Titel ohne Freigabe'**
  String get parentalUnrated;

  /// No description provided for @parentalUnratedHint.
  ///
  /// In de, this message translates to:
  /// **'Wenn keine FSK bekannt ist'**
  String get parentalUnratedHint;

  /// No description provided for @parentalUnratedShow.
  ///
  /// In de, this message translates to:
  /// **'Zeigen'**
  String get parentalUnratedShow;

  /// No description provided for @parentalUnratedHide.
  ///
  /// In de, this message translates to:
  /// **'Ausblenden'**
  String get parentalUnratedHide;

  /// No description provided for @skipIntro.
  ///
  /// In de, this message translates to:
  /// **'Intro überspringen'**
  String get skipIntro;

  /// No description provided for @skipCredits.
  ///
  /// In de, this message translates to:
  /// **'Abspann überspringen'**
  String get skipCredits;

  /// No description provided for @nextEpisodeIn.
  ///
  /// In de, this message translates to:
  /// **'Nächste Folge in {seconds} s'**
  String nextEpisodeIn(int seconds);

  /// No description provided for @playNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt abspielen'**
  String get playNow;

  /// No description provided for @skipHeading.
  ///
  /// In de, this message translates to:
  /// **'Intro und Abspann'**
  String get skipHeading;

  /// No description provided for @skipIntroHint.
  ///
  /// In de, this message translates to:
  /// **'Knopf zeigen, automatisch springen oder aus'**
  String get skipIntroHint;

  /// No description provided for @skipCreditsHint.
  ///
  /// In de, this message translates to:
  /// **'Bei Filmen und der letzten Folge'**
  String get skipCreditsHint;

  /// No description provided for @skipButton.
  ///
  /// In de, this message translates to:
  /// **'Knopf zeigen'**
  String get skipButton;

  /// No description provided for @skipAuto.
  ///
  /// In de, this message translates to:
  /// **'Automatisch springen'**
  String get skipAuto;

  /// No description provided for @skipOff.
  ///
  /// In de, this message translates to:
  /// **'Aus'**
  String get skipOff;

  /// No description provided for @nextHeading.
  ///
  /// In de, this message translates to:
  /// **'Nächste Folge'**
  String get nextHeading;

  /// No description provided for @nextCountdown.
  ///
  /// In de, this message translates to:
  /// **'Countdown'**
  String get nextCountdown;

  /// No description provided for @nextCountdownHint.
  ///
  /// In de, this message translates to:
  /// **'So lange wartet die Karte im Abspann'**
  String get nextCountdownHint;

  /// No description provided for @secondsShort.
  ///
  /// In de, this message translates to:
  /// **'{seconds} s'**
  String secondsShort(int seconds);

  /// No description provided for @segmentsHeading.
  ///
  /// In de, this message translates to:
  /// **'Intro-Erkennung'**
  String get segmentsHeading;

  /// No description provided for @segmentsSchedule.
  ///
  /// In de, this message translates to:
  /// **'Serien prüfen'**
  String get segmentsSchedule;

  /// No description provided for @segmentsScheduleHint.
  ///
  /// In de, this message translates to:
  /// **'Läuft nachts im Hintergrund; zuerst Kapitel, dann Vergleich der Titelmelodie'**
  String get segmentsScheduleHint;

  /// No description provided for @dailyAt.
  ///
  /// In de, this message translates to:
  /// **'Täglich {hour}:00'**
  String dailyAt(int hour);

  /// No description provided for @taskThumbs.
  ///
  /// In de, this message translates to:
  /// **'Plakate verkleinern'**
  String get taskThumbs;

  /// No description provided for @taskSegments.
  ///
  /// In de, this message translates to:
  /// **'Intro und Abspann suchen'**
  String get taskSegments;

  /// No description provided for @recBecause.
  ///
  /// In de, this message translates to:
  /// **'Weil du „{title}“ geschaut hast'**
  String recBecause(String title);

  /// No description provided for @recBecauseHint.
  ///
  /// In de, this message translates to:
  /// **'Genre, Besetzung und Regie ähnlich'**
  String get recBecauseHint;

  /// No description provided for @recWith.
  ///
  /// In de, this message translates to:
  /// **'Mehr mit {name}'**
  String recWith(String name);

  /// No description provided for @recWithHint.
  ///
  /// In de, this message translates to:
  /// **'aus deiner Sammlung'**
  String get recWithHint;

  /// No description provided for @recStale.
  ///
  /// In de, this message translates to:
  /// **'Lange nicht geschaut'**
  String get recStale;

  /// No description provided for @recStaleHint.
  ///
  /// In de, this message translates to:
  /// **'angefangen, seit Wochen liegen geblieben'**
  String get recStaleHint;

  /// No description provided for @navMore.
  ///
  /// In de, this message translates to:
  /// **'Weitere Einstellungen'**
  String get navMore;

  /// No description provided for @moreIntro.
  ///
  /// In de, this message translates to:
  /// **'Gesehen-Grenze, Downloads, App und Musik.'**
  String get moreIntro;

  /// No description provided for @seenAt.
  ///
  /// In de, this message translates to:
  /// **'Als gesehen markieren ab'**
  String get seenAt;

  /// No description provided for @seenAtHint.
  ///
  /// In de, this message translates to:
  /// **'Danach erscheint der Titel nicht mehr in „Weiterschauen“'**
  String get seenAtHint;

  /// No description provided for @downloadsAppOnly.
  ///
  /// In de, this message translates to:
  /// **'Downloads (nur App)'**
  String get downloadsAppOnly;

  /// No description provided for @downloadsWifiOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur im WLAN laden'**
  String get downloadsWifiOnly;

  /// No description provided for @downloadsWifiOnlyHint.
  ///
  /// In de, this message translates to:
  /// **'Im Mobilfunk werden Downloads angehalten'**
  String get downloadsWifiOnlyHint;

  /// No description provided for @downloadsLimit.
  ///
  /// In de, this message translates to:
  /// **'Höchstens belegen'**
  String get downloadsLimit;

  /// No description provided for @downloadsLimitHint.
  ///
  /// In de, this message translates to:
  /// **'Neue Downloads warten, wenn die Grenze erreicht ist'**
  String get downloadsLimitHint;

  /// No description provided for @appHeading.
  ///
  /// In de, this message translates to:
  /// **'App'**
  String get appHeading;

  /// No description provided for @language.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get language;

  /// No description provided for @textSize.
  ///
  /// In de, this message translates to:
  /// **'Textgröße'**
  String get textSize;

  /// No description provided for @reduceMotion.
  ///
  /// In de, this message translates to:
  /// **'Bewegungen reduzieren'**
  String get reduceMotion;

  /// No description provided for @reduceMotionHint.
  ///
  /// In de, this message translates to:
  /// **'Keine Übergänge und Einblendungen'**
  String get reduceMotionHint;

  /// No description provided for @normalize.
  ///
  /// In de, this message translates to:
  /// **'Lautstärke angleichen'**
  String get normalize;

  /// No description provided for @normalizeHint.
  ///
  /// In de, this message translates to:
  /// **'Nutzt ReplayGain aus den Picard-Tags'**
  String get normalizeHint;

  /// No description provided for @normalizeTrack.
  ///
  /// In de, this message translates to:
  /// **'Pro Lied'**
  String get normalizeTrack;

  /// No description provided for @normalizeAlbum.
  ///
  /// In de, this message translates to:
  /// **'Pro Album'**
  String get normalizeAlbum;

  /// No description provided for @navUserDefaults.
  ///
  /// In de, this message translates to:
  /// **'Vorgaben für neue Benutzer'**
  String get navUserDefaults;

  /// No description provided for @userDefaultsIntro.
  ///
  /// In de, this message translates to:
  /// **'Gilt beim Anlegen eines Kontos. Jedes Konto kann danach einzeln geändert werden.'**
  String get userDefaultsIntro;

  /// No description provided for @rightsHeading.
  ///
  /// In de, this message translates to:
  /// **'Rechte'**
  String get rightsHeading;

  /// No description provided for @userMayDownload.
  ///
  /// In de, this message translates to:
  /// **'Darf herunterladen'**
  String get userMayDownload;

  /// No description provided for @upNext.
  ///
  /// In de, this message translates to:
  /// **'Als Nächstes'**
  String get upNext;

  /// No description provided for @upNextHint.
  ///
  /// In de, this message translates to:
  /// **'nächste Folgen angefangener Serien'**
  String get upNextHint;

  /// No description provided for @recommendations.
  ///
  /// In de, this message translates to:
  /// **'Empfehlungen'**
  String get recommendations;

  /// No description provided for @recommendationsHint.
  ///
  /// In de, this message translates to:
  /// **'Weil du … geschaut hast'**
  String get recommendationsHint;

  /// No description provided for @newIn.
  ///
  /// In de, this message translates to:
  /// **'Neu in {kind}'**
  String newIn(String kind);

  /// No description provided for @homeBackground.
  ///
  /// In de, this message translates to:
  /// **'Hintergrund'**
  String get homeBackground;

  /// No description provided for @backgroundPlain.
  ///
  /// In de, this message translates to:
  /// **'Schlicht'**
  String get backgroundPlain;

  /// No description provided for @backgroundWall.
  ///
  /// In de, this message translates to:
  /// **'Plakatwand'**
  String get backgroundWall;

  /// No description provided for @backgroundTitle.
  ///
  /// In de, this message translates to:
  /// **'Aus dem Titel'**
  String get backgroundTitle;

  /// No description provided for @backgroundCustom.
  ///
  /// In de, this message translates to:
  /// **'Eigenes Bild'**
  String get backgroundCustom;

  /// No description provided for @backgroundCustomHint.
  ///
  /// In de, this message translates to:
  /// **'JPG, PNG oder WebP, wird auf 2560 px verkleinert'**
  String get backgroundCustomHint;

  /// No description provided for @chooseImage.
  ///
  /// In de, this message translates to:
  /// **'Bild wählen'**
  String get chooseImage;

  /// No description provided for @backgroundDim.
  ///
  /// In de, this message translates to:
  /// **'Abdunkeln'**
  String get backgroundDim;

  /// No description provided for @backgroundDimHint.
  ///
  /// In de, this message translates to:
  /// **'Damit Schrift und Kacheln lesbar bleiben'**
  String get backgroundDimHint;

  /// No description provided for @backgroundBlur.
  ///
  /// In de, this message translates to:
  /// **'Unschärfe'**
  String get backgroundBlur;

  /// No description provided for @backgroundTitleHint.
  ///
  /// In de, this message translates to:
  /// **'„Aus dem Titel“ nimmt das Hintergrundbild des Titels oben in „Weiterschauen“.'**
  String get backgroundTitleHint;

  /// No description provided for @homeRowsHeading.
  ///
  /// In de, this message translates to:
  /// **'Reihen · Ziehen zum Sortieren'**
  String get homeRowsHeading;

  /// No description provided for @serverHeading.
  ///
  /// In de, this message translates to:
  /// **'Server'**
  String get serverHeading;

  /// No description provided for @serverName.
  ///
  /// In de, this message translates to:
  /// **'Servername'**
  String get serverName;

  /// No description provided for @serverNameHint.
  ///
  /// In de, this message translates to:
  /// **'In der App, im Browser-Tab und auf der Anmeldeseite'**
  String get serverNameHint;

  /// No description provided for @loginBackgroundHint.
  ///
  /// In de, this message translates to:
  /// **'Plakatwand, eigenes Bild oder schlicht'**
  String get loginBackgroundHint;

  /// No description provided for @greetingHeading.
  ///
  /// In de, this message translates to:
  /// **'Begrüßung'**
  String get greetingHeading;

  /// No description provided for @greeting.
  ///
  /// In de, this message translates to:
  /// **'Text'**
  String get greeting;

  /// No description provided for @greetingHint.
  ///
  /// In de, this message translates to:
  /// **'Leer lassen für „Wer schaut heute?“'**
  String get greetingHint;

  /// No description provided for @asBefore.
  ///
  /// In de, this message translates to:
  /// **'Wie bisher'**
  String get asBefore;

  /// No description provided for @avatarHeading.
  ///
  /// In de, this message translates to:
  /// **'Kontobild'**
  String get avatarHeading;

  /// No description provided for @avatarHint.
  ///
  /// In de, this message translates to:
  /// **'Erscheint auf der Anmeldeseite und oben rechts.'**
  String get avatarHint;

  /// No description provided for @avatarPhoto.
  ///
  /// In de, this message translates to:
  /// **'Foto wählen'**
  String get avatarPhoto;

  /// No description provided for @avatarChoose.
  ///
  /// In de, this message translates to:
  /// **'Oder ein Bild aus der Auswahl'**
  String get avatarChoose;

  /// No description provided for @avatarInitials.
  ///
  /// In de, this message translates to:
  /// **'Initialen'**
  String get avatarInitials;

  /// No description provided for @avatarInitialsHint.
  ///
  /// In de, this message translates to:
  /// **'Das letzte Feld zeigt die Initialen.'**
  String get avatarInitialsHint;

  /// No description provided for @avatarCrop.
  ///
  /// In de, this message translates to:
  /// **'Bild zuschneiden'**
  String get avatarCrop;

  /// No description provided for @avatarCropHint.
  ///
  /// In de, this message translates to:
  /// **'Ziehen zum Verschieben, Spreizen oder Regler zum Zoomen'**
  String get avatarCropHint;

  /// No description provided for @avatarZoom.
  ///
  /// In de, this message translates to:
  /// **'Zoom'**
  String get avatarZoom;

  /// No description provided for @avatarApply.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get avatarApply;

  /// No description provided for @download.
  ///
  /// In de, this message translates to:
  /// **'Herunterladen'**
  String get download;

  /// No description provided for @downloaded.
  ///
  /// In de, this message translates to:
  /// **'Geladen'**
  String get downloaded;

  /// No description provided for @downloadFailed.
  ///
  /// In de, this message translates to:
  /// **'Fehler'**
  String get downloadFailed;

  /// No description provided for @downloadSeason.
  ///
  /// In de, this message translates to:
  /// **'Staffel {season} herunterladen · {size}'**
  String downloadSeason(int season, String size);

  /// No description provided for @downloadSeasonLoading.
  ///
  /// In de, this message translates to:
  /// **'Staffel {season} wird geladen · {done} von {total} Folgen · {percent} %'**
  String downloadSeasonLoading(int season, int done, int total, int percent);

  /// No description provided for @downloads.
  ///
  /// In de, this message translates to:
  /// **'Downloads'**
  String get downloads;

  /// No description provided for @downloadsUsed.
  ///
  /// In de, this message translates to:
  /// **'{size} belegt'**
  String downloadsUsed(String size);

  /// No description provided for @downloadsFree.
  ///
  /// In de, this message translates to:
  /// **'{size} frei auf dem Gerät'**
  String downloadsFree(String size);

  /// No description provided for @downloadsRemoveAll.
  ///
  /// In de, this message translates to:
  /// **'Alle löschen'**
  String get downloadsRemoveAll;

  /// No description provided for @downloadsRemoveAllText.
  ///
  /// In de, this message translates to:
  /// **'Alle Downloads werden vom Gerät gelöscht. Auf dem Server bleibt alles.'**
  String get downloadsRemoveAllText;

  /// No description provided for @downloadsOffline.
  ///
  /// In de, this message translates to:
  /// **'Kein Server erreichbar: Du siehst nur, was auf dem Gerät liegt. Gesehen-Stand wird nachgetragen, sobald der Server wieder da ist.'**
  String get downloadsOffline;

  /// No description provided for @downloadsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts heruntergeladen. Filme und Folgen lädst du auf ihrer Seite herunter.'**
  String get downloadsEmpty;

  /// No description provided for @downloadWaiting.
  ///
  /// In de, this message translates to:
  /// **'Wartet'**
  String get downloadWaiting;

  /// No description provided for @downloadPaused.
  ///
  /// In de, this message translates to:
  /// **'Angehalten'**
  String get downloadPaused;

  /// No description provided for @downloadOf.
  ///
  /// In de, this message translates to:
  /// **'{done} von {total}'**
  String downloadOf(String done, String total);

  /// No description provided for @segmentsRunNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt prüfen'**
  String get segmentsRunNow;

  /// No description provided for @segmentsRunNowHint.
  ///
  /// In de, this message translates to:
  /// **'Sucht sofort in neuen und geänderten Folgen; dauert auf der NAS eine Weile'**
  String get segmentsRunNowHint;

  /// No description provided for @castNone.
  ///
  /// In de, this message translates to:
  /// **'Keine Besetzung vorhanden'**
  String get castNone;

  /// No description provided for @musicEnd.
  ///
  /// In de, this message translates to:
  /// **'Musik beenden'**
  String get musicEnd;

  /// No description provided for @skippedTitle.
  ///
  /// In de, this message translates to:
  /// **'Nicht eingelesen: {name}'**
  String skippedTitle(String name);

  /// No description provided for @skipUnreadable.
  ///
  /// In de, this message translates to:
  /// **'Nicht lesbar – Leserechte des Benutzers prüfen'**
  String get skipUnreadable;

  /// No description provided for @skipBadName.
  ///
  /// In de, this message translates to:
  /// **'Name nicht lesbar (Zeichen nicht als UTF-8 gespeichert)'**
  String get skipBadName;

  /// No description provided for @skipNoVideo.
  ///
  /// In de, this message translates to:
  /// **'Kein Video gefunden'**
  String get skipNoVideo;

  /// No description provided for @skipDisc.
  ///
  /// In de, this message translates to:
  /// **'DVD- oder Blu-ray-Ordner, kann nicht abgespielt werden'**
  String get skipDisc;

  /// No description provided for @skipIso.
  ///
  /// In de, this message translates to:
  /// **'ISO-Abbild, wird nicht abgespielt (bitte in MKV umwandeln)'**
  String get skipIso;

  /// No description provided for @skipTooDeep.
  ///
  /// In de, this message translates to:
  /// **'Zu tief verschachtelt'**
  String get skipTooDeep;

  /// No description provided for @skipLooseFile.
  ///
  /// In de, this message translates to:
  /// **'Liegt nicht in einem Serienordner'**
  String get skipLooseFile;

  /// No description provided for @skipNoEpisode.
  ///
  /// In de, this message translates to:
  /// **'Staffel und Folge nicht erkannt'**
  String get skipNoEpisode;

  /// No description provided for @fieldLogo.
  ///
  /// In de, this message translates to:
  /// **'Logo'**
  String get fieldLogo;

  /// No description provided for @logoRemove.
  ///
  /// In de, this message translates to:
  /// **'Logo entfernen'**
  String get logoRemove;

  /// No description provided for @logoHint.
  ///
  /// In de, this message translates to:
  /// **'Kariert heißt durchsichtig. Ein „logo.png“ oder „clearlogo.png“ im Ordner des Titels (wie bei anderen Anbietern) wird beim Einlesen gelesen und gilt vor einem geladenen Logo. Ein hier gewähltes gilt vor beiden.'**
  String get logoHint;

  /// No description provided for @picturesApplyLogo.
  ///
  /// In de, this message translates to:
  /// **'Logo übernehmen'**
  String get picturesApplyLogo;

  /// No description provided for @libraryEdit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get libraryEdit;

  /// No description provided for @libraryEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek bearbeiten · {name}'**
  String libraryEditTitle(String name);

  /// No description provided for @libraryGeneral.
  ///
  /// In de, this message translates to:
  /// **'Allgemein'**
  String get libraryGeneral;

  /// No description provided for @autoMatchTab.
  ///
  /// In de, this message translates to:
  /// **'Automatischer Abgleich'**
  String get autoMatchTab;

  /// No description provided for @autoSectionAuto.
  ///
  /// In de, this message translates to:
  /// **'Automatisch'**
  String get autoSectionAuto;

  /// No description provided for @autoEnabled.
  ///
  /// In de, this message translates to:
  /// **'Nach jedem Einlesen abgleichen'**
  String get autoEnabled;

  /// No description provided for @autoEnabledHint.
  ///
  /// In de, this message translates to:
  /// **'Nur neue Titel und Titel, die noch nie abgeglichen wurden'**
  String get autoEnabledHint;

  /// No description provided for @autoById.
  ///
  /// In de, this message translates to:
  /// **'Titel mit Nummer aus der NFO'**
  String get autoById;

  /// No description provided for @autoByIdHint.
  ///
  /// In de, this message translates to:
  /// **'Ohne Suche, gilt immer als sicher'**
  String get autoByIdHint;

  /// No description provided for @autoSearch.
  ///
  /// In de, this message translates to:
  /// **'Titel ohne Nummer suchen'**
  String get autoSearch;

  /// No description provided for @autoSearchHint.
  ///
  /// In de, this message translates to:
  /// **'Über Name und Jahr aus dem Ordner, mit Punkten'**
  String get autoSearchHint;

  /// No description provided for @autoSectionSources.
  ///
  /// In de, this message translates to:
  /// **'Quellen'**
  String get autoSectionSources;

  /// No description provided for @autoTmdbHint.
  ///
  /// In de, this message translates to:
  /// **'Zuerst gefragt'**
  String get autoTmdbHint;

  /// No description provided for @autoTvdbHint.
  ///
  /// In de, this message translates to:
  /// **'Für Serien, wenn TMDB nichts Sicheres findet'**
  String get autoTvdbHint;

  /// No description provided for @autoSectionSafety.
  ///
  /// In de, this message translates to:
  /// **'Sicherheit'**
  String get autoSectionSafety;

  /// No description provided for @autoMin.
  ///
  /// In de, this message translates to:
  /// **'Mindestwert'**
  String get autoMin;

  /// No description provided for @autoMinHint.
  ///
  /// In de, this message translates to:
  /// **'Darunter wird nichts übernommen'**
  String get autoMinHint;

  /// No description provided for @autoLead.
  ///
  /// In de, this message translates to:
  /// **'Vorsprung vor dem zweiten Treffer'**
  String get autoLead;

  /// No description provided for @autoLeadHint.
  ///
  /// In de, this message translates to:
  /// **'Sonst entscheidest du in „Abgleich prüfen“'**
  String get autoLeadHint;

  /// No description provided for @autoLeadValue.
  ///
  /// In de, this message translates to:
  /// **'{count} Prozentpunkte'**
  String autoLeadValue(int count);

  /// No description provided for @autoInfoTitle.
  ///
  /// In de, this message translates to:
  /// **'So wird „passt zu“ gezählt'**
  String get autoInfoTitle;

  /// No description provided for @autoPointsIntro.
  ///
  /// In de, this message translates to:
  /// **'Jeder Treffer der Quelle bekommt Punkte, höchstens 100:'**
  String get autoPointsIntro;

  /// No description provided for @autoPointTitle.
  ///
  /// In de, this message translates to:
  /// **'Titel gleich (ohne Groß/Klein, Satzzeichen, „Der/Die/The“)'**
  String get autoPointTitle;

  /// No description provided for @autoPointSimilar.
  ///
  /// In de, this message translates to:
  /// **'Titel ähnlich (z. B. Untertitel fehlt)'**
  String get autoPointSimilar;

  /// No description provided for @autoPointYear.
  ///
  /// In de, this message translates to:
  /// **'Jahr gleich'**
  String get autoPointYear;

  /// No description provided for @autoPointYearNear.
  ///
  /// In de, this message translates to:
  /// **'Jahr ±1'**
  String get autoPointYearNear;

  /// No description provided for @autoPointOriginal.
  ///
  /// In de, this message translates to:
  /// **'Originaltitel gleich (oder hier unbekannt und Titel gleich)'**
  String get autoPointOriginal;

  /// No description provided for @autoPointLength.
  ///
  /// In de, this message translates to:
  /// **'Film: Laufzeit ±5 Min. · Serie: Zahl der Staffeln gleich'**
  String get autoPointLength;

  /// No description provided for @autoPointId.
  ///
  /// In de, this message translates to:
  /// **'Nummer aus der NFO (TMDB, IMDb, TVDB)'**
  String get autoPointId;

  /// No description provided for @autoPointIdValue.
  ///
  /// In de, this message translates to:
  /// **'sofort 100'**
  String get autoPointIdValue;

  /// No description provided for @autoExample.
  ///
  /// In de, this message translates to:
  /// **'Beispiel: Ordner „Akte X - Der Film (1998)“\n1. „Akte X – Der Film“, 1998: Titel 40 + Jahr 25 + Originaltitel 15 + Laufzeit 10 = 90\n2. „Akte X – Jenseits der Wahrheit“, 2008: Titel ähnlich 20 = 20\n90 liegt über dem Mindestwert 80 und 70 Prozentpunkte vor dem zweiten Treffer: wird übernommen.\n\nVorsprung: Liegen zwei Treffer dicht beieinander (z. B. Neuverfilmung mit gleichem Titel), entscheidet CouchOwl nicht selbst. Der Titel kommt in „Abgleich prüfen“.'**
  String get autoExample;

  /// No description provided for @autoSectionFields.
  ///
  /// In de, this message translates to:
  /// **'Was übernommen wird'**
  String get autoSectionFields;

  /// No description provided for @autoFieldCast.
  ///
  /// In de, this message translates to:
  /// **'Besetzung und Stab'**
  String get autoFieldCast;

  /// No description provided for @fieldGenres.
  ///
  /// In de, this message translates to:
  /// **'Genres'**
  String get fieldGenres;

  /// No description provided for @autoFieldSeasons.
  ///
  /// In de, this message translates to:
  /// **'Staffelbilder'**
  String get autoFieldSeasons;

  /// No description provided for @autoFieldEpisodeNames.
  ///
  /// In de, this message translates to:
  /// **'Folgennamen'**
  String get autoFieldEpisodeNames;

  /// No description provided for @autoFieldEpisodePlots.
  ///
  /// In de, this message translates to:
  /// **'Folgentexte'**
  String get autoFieldEpisodePlots;

  /// No description provided for @autoFieldEpisodeImages.
  ///
  /// In de, this message translates to:
  /// **'Folgenbilder'**
  String get autoFieldEpisodeImages;

  /// No description provided for @autoFieldMore.
  ///
  /// In de, this message translates to:
  /// **'Weitere Angaben'**
  String get autoFieldMore;

  /// No description provided for @autoMoreHint.
  ///
  /// In de, this message translates to:
  /// **'Originaltitel, Jahr, Laufzeit, Erstausstrahlung, Studios, Untertitel des Films'**
  String get autoMoreHint;

  /// No description provided for @autoTitleHint.
  ///
  /// In de, this message translates to:
  /// **'Titel aus dem Ordnernamen gilt als leer'**
  String get autoTitleHint;

  /// No description provided for @autoProtection.
  ///
  /// In de, this message translates to:
  /// **'Es werden nur leere Felder gefüllt. Was aus der NFO eines anderen Anbieters kommt, bleibt stehen. Von Hand geänderte oder gesperrte Felder fasst der Abgleich nie an. Ein Titel, der schon abgeglichen ist, wird nicht erneut abgeglichen.'**
  String get autoProtection;

  /// No description provided for @reviewTitle.
  ///
  /// In de, this message translates to:
  /// **'Abgleich prüfen'**
  String get reviewTitle;

  /// No description provided for @reviewIntro.
  ///
  /// In de, this message translates to:
  /// **'Alle Titel und Alben, die noch nicht sicher abgeglichen sind – aus dem automatischen Abgleich und ohne Angaben. Nichts davon wurde verändert.'**
  String get reviewIntro;

  /// No description provided for @reviewUnsure.
  ///
  /// In de, this message translates to:
  /// **'Unsicher'**
  String get reviewUnsure;

  /// No description provided for @reviewNone.
  ///
  /// In de, this message translates to:
  /// **'Kein Treffer'**
  String get reviewNone;

  /// No description provided for @reviewNever.
  ///
  /// In de, this message translates to:
  /// **'Nie abgleichen'**
  String get reviewNever;

  /// No description provided for @reviewAllLibraries.
  ///
  /// In de, this message translates to:
  /// **'Alle Bibliotheken'**
  String get reviewAllLibraries;

  /// No description provided for @reviewEmpty.
  ///
  /// In de, this message translates to:
  /// **'Nichts zu prüfen.'**
  String get reviewEmpty;

  /// No description provided for @reviewFoot.
  ///
  /// In de, this message translates to:
  /// **'„Anderen wählen“ öffnet die Trefferliste des Abgleichs, bei Alben die Albumsuche. „Nie abgleichen“ sperrt den Titel oder das Album für den automatischen Abgleich, von Hand geht es weiter. Tippen auf ein Bild (eigenes oder Vorschlag) zeigt es kurz groß.'**
  String get reviewFoot;

  /// No description provided for @reviewReasonClose.
  ///
  /// In de, this message translates to:
  /// **'Zwei Treffer dicht beieinander'**
  String get reviewReasonClose;

  /// No description provided for @reviewReasonNoYear.
  ///
  /// In de, this message translates to:
  /// **'Kein Jahr im Ordnernamen'**
  String get reviewReasonNoYear;

  /// No description provided for @reviewReasonBelowMin.
  ///
  /// In de, this message translates to:
  /// **'Unter dem Mindestwert'**
  String get reviewReasonBelowMin;

  /// No description provided for @reviewReasonPart.
  ///
  /// In de, this message translates to:
  /// **'Nur der Titel nach dem Strich passt'**
  String get reviewReasonPart;

  /// No description provided for @reviewReasonNone.
  ///
  /// In de, this message translates to:
  /// **'Kein Treffer bei TMDB und TVDB'**
  String get reviewReasonNone;

  /// No description provided for @reviewAllowAgain.
  ///
  /// In de, this message translates to:
  /// **'Wieder abgleichen'**
  String get reviewAllowAgain;

  /// No description provided for @reviewAccept.
  ///
  /// In de, this message translates to:
  /// **'Passt'**
  String get reviewAccept;

  /// No description provided for @reviewOther.
  ///
  /// In de, this message translates to:
  /// **'Anderen wählen'**
  String get reviewOther;

  /// No description provided for @reviewOtherShort.
  ///
  /// In de, this message translates to:
  /// **'Anderen'**
  String get reviewOtherShort;

  /// No description provided for @reviewSearch.
  ///
  /// In de, this message translates to:
  /// **'Selbst suchen'**
  String get reviewSearch;

  /// No description provided for @reviewNeverMatch.
  ///
  /// In de, this message translates to:
  /// **'Nie abgleichen'**
  String get reviewNeverMatch;

  /// No description provided for @reviewNoSuggestion.
  ///
  /// In de, this message translates to:
  /// **'Kein Vorschlag'**
  String get reviewNoSuggestion;

  /// No description provided for @reviewSeasons.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Staffel} other{{count} Staffeln}}'**
  String reviewSeasons(int count);

  /// No description provided for @taskAutoMatch.
  ///
  /// In de, this message translates to:
  /// **'Automatisch abgleichen'**
  String get taskAutoMatch;

  /// No description provided for @mixesDaily.
  ///
  /// In de, this message translates to:
  /// **'ändert sich jeden Tag'**
  String get mixesDaily;

  /// No description provided for @mixGenreKicker.
  ///
  /// In de, this message translates to:
  /// **'Mix'**
  String get mixGenreKicker;

  /// No description provided for @mixGenreTitle.
  ///
  /// In de, this message translates to:
  /// **'Mix: {genre}'**
  String mixGenreTitle(String genre);

  /// No description provided for @mixGenreSub.
  ///
  /// In de, this message translates to:
  /// **'{count} Stücke · dein Lieblingsgenre'**
  String mixGenreSub(int count);

  /// No description provided for @mixOftenKicker.
  ///
  /// In de, this message translates to:
  /// **'Oft gehört'**
  String get mixOftenKicker;

  /// No description provided for @mixOftenTitle.
  ///
  /// In de, this message translates to:
  /// **'Deine Dauerbrenner'**
  String get mixOftenTitle;

  /// No description provided for @mixOftenSub.
  ///
  /// In de, this message translates to:
  /// **'{count} Stücke · letzte 90 Tage'**
  String mixOftenSub(int count);

  /// No description provided for @mixOldKicker.
  ///
  /// In de, this message translates to:
  /// **'Lange nicht gehört'**
  String get mixOldKicker;

  /// No description provided for @mixOldTitle.
  ///
  /// In de, this message translates to:
  /// **'Wiederentdecken'**
  String get mixOldTitle;

  /// No description provided for @mixOldSub.
  ///
  /// In de, this message translates to:
  /// **'{count} Stücke · seit 2 Monaten nicht gehört'**
  String mixOldSub(int count);

  /// No description provided for @mixNewKicker.
  ///
  /// In de, this message translates to:
  /// **'Neu entdecken'**
  String get mixNewKicker;

  /// No description provided for @mixNewTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch nie gehört'**
  String get mixNewTitle;

  /// No description provided for @mixNewSub.
  ///
  /// In de, this message translates to:
  /// **'{count} Stücke aus Alben, die du noch nie gehört hast'**
  String mixNewSub(int count);

  /// No description provided for @imageCacheHeading.
  ///
  /// In de, this message translates to:
  /// **'Bilder'**
  String get imageCacheHeading;

  /// No description provided for @imageCache.
  ///
  /// In de, this message translates to:
  /// **'Bilder auf dem Gerät merken'**
  String get imageCache;

  /// No description provided for @imageCacheHint.
  ///
  /// In de, this message translates to:
  /// **'Plakate und Bilder erscheinen sofort, auch nach dem Neustart. Neue Bilder vom Server kommen trotzdem an.'**
  String get imageCacheHint;

  /// No description provided for @imageCacheOff.
  ///
  /// In de, this message translates to:
  /// **'Aus'**
  String get imageCacheOff;

  /// No description provided for @imageCacheUsed.
  ///
  /// In de, this message translates to:
  /// **'Belegt: {mb} MB'**
  String imageCacheUsed(int mb);

  /// No description provided for @imageCacheClearHint.
  ///
  /// In de, this message translates to:
  /// **'Löscht die gemerkten Bilder; sie laden beim nächsten Mal neu.'**
  String get imageCacheClearHint;

  /// No description provided for @imageCacheClear.
  ///
  /// In de, this message translates to:
  /// **'Leeren'**
  String get imageCacheClear;

  /// No description provided for @explanation.
  ///
  /// In de, this message translates to:
  /// **'Erklärung'**
  String get explanation;

  /// No description provided for @taskScanInfo.
  ///
  /// In de, this message translates to:
  /// **'Sucht in allen Bibliotheken neue, geänderte und verschwundene Dateien und liest die NFO-Dateien. Danach starten der automatische Abgleich und das Verkleinern der Plakate von selbst.'**
  String get taskScanInfo;

  /// No description provided for @taskAutoMatchInfo.
  ///
  /// In de, this message translates to:
  /// **'Holt für Titel, die noch nicht abgeglichen sind, Angaben von TMDB, TheTVDB und OMDb: über eine bekannte Nummer oder per Suche mit Punkten. Füllt nur leere Felder. Was nicht sicher genug ist, landet in „Abgleich prüfen“. Danach die Alben: mit der Nummer von Picard oder einem eindeutigen Treffer bei MusicBrainz; unsichere bleiben für den Abgleich von Hand. Läuft nach jedem Einlesen von selbst.'**
  String get taskAutoMatchInfo;

  /// No description provided for @taskFilesInfo.
  ///
  /// In de, this message translates to:
  /// **'Legt für jeden Titel eine couchowl.json neben die Medien, damit die Angaben eine neue Einrichtung überstehen. Braucht Schreibrecht auf den Medienordnern; bei Ordnern, die nur zum Lesen eingebunden sind (:ro), schlägt sie fehl.'**
  String get taskFilesInfo;

  /// No description provided for @taskSegmentsInfo.
  ///
  /// In de, this message translates to:
  /// **'Findet Intro und Abspann, damit die App sie überspringen kann: zuerst über Kapitelnamen, bei Serien sonst über den Ton benachbarter Folgen. Läuft jede Nacht zur eingestellten Stunde von selbst.'**
  String get taskSegmentsInfo;

  /// No description provided for @taskThumbsInfo.
  ///
  /// In de, this message translates to:
  /// **'Legt Plakate und Hintergründe in den Kachelgrößen im Datenordner ab, damit Bibliothek und Startseite schneller laden. Die Originale bleiben unberührt. Läuft nach jedem Einlesen von selbst.'**
  String get taskThumbsInfo;

  /// No description provided for @libraryShowPoster.
  ///
  /// In de, this message translates to:
  /// **'Cover auf der Titelseite'**
  String get libraryShowPoster;

  /// No description provided for @libraryShowPosterHint.
  ///
  /// In de, this message translates to:
  /// **'Zeigt das Cover neben dem Kasten mit Titel und Handlung.'**
  String get libraryShowPosterHint;

  /// No description provided for @userPasswordMissing.
  ///
  /// In de, this message translates to:
  /// **'Bitte ein Passwort setzen.'**
  String get userPasswordMissing;

  /// No description provided for @aboutCoffee.
  ///
  /// In de, this message translates to:
  /// **'Wenn du das Projekt unterstützen willst, freue ich mich über einen Kaffee. {name} bleibt kostenlos und freie Software.'**
  String aboutCoffee(String name);

  /// No description provided for @aboutLicence.
  ///
  /// In de, this message translates to:
  /// **'Freie Software unter der GNU Affero General Public License, Version 3.'**
  String get aboutLicence;

  /// No description provided for @aboutReport.
  ///
  /// In de, this message translates to:
  /// **'Problem melden'**
  String get aboutReport;

  /// No description provided for @aboutNotesTitle.
  ///
  /// In de, this message translates to:
  /// **'Zweckbestimmung und Hinweise'**
  String get aboutNotesTitle;

  /// No description provided for @aboutNote1Title.
  ///
  /// In de, this message translates to:
  /// **'1. Wofür CouchOwl gedacht ist.'**
  String get aboutNote1Title;

  /// No description provided for @aboutNote1Text.
  ///
  /// In de, this message translates to:
  /// **'Deine eigenen Filme, Serien und deine Musik auf deinem eigenen Server – zum Ansehen und Hören in der App und im Browser.'**
  String get aboutNote1Text;

  /// No description provided for @aboutNote2Title.
  ///
  /// In de, this message translates to:
  /// **'2. Inhalte.'**
  String get aboutNote2Title;

  /// No description provided for @aboutNote2Text.
  ///
  /// In de, this message translates to:
  /// **'Gedacht für eigene, rechtmäßig erworbene oder selbst erstellte Medien. Beschreibungen, Bilder und Songtexte von TMDB, TheTVDB, OMDb, fanart.tv, MusicBrainz, TheAudioDB und LRCLIB gehören ihren Rechteinhabern und dienen nur dem privaten Gebrauch.'**
  String get aboutNote2Text;

  /// No description provided for @aboutNote3Title.
  ///
  /// In de, this message translates to:
  /// **'3. Betrieb.'**
  String get aboutNote3Title;

  /// No description provided for @aboutNote3Text.
  ///
  /// In de, this message translates to:
  /// **'Gedacht für das Heimnetz oder den Zugriff per VPN. Wer den Server direkt aus dem Internet erreichbar macht, ist selbst für Absicherung und Updates verantwortlich.'**
  String get aboutNote3Text;

  /// No description provided for @aboutNote4Title.
  ///
  /// In de, this message translates to:
  /// **'4. Daten sichern.'**
  String get aboutNote4Title;

  /// No description provided for @aboutNote4Text.
  ///
  /// In de, this message translates to:
  /// **'Den Datenordner des Servers (Datenbank, Bilder, Sicherungen) regelmäßig zusätzlich auf einem anderen Datenträger sichern. Die Medienordner liest CouchOwl nur; Schreibrecht braucht es dort nur für die eigenen Metadaten-Dateien.'**
  String get aboutNote4Text;

  /// No description provided for @aboutNote5Title.
  ///
  /// In de, this message translates to:
  /// **'5. Open Source.'**
  String get aboutNote5Title;

  /// No description provided for @aboutNote5Text.
  ///
  /// In de, this message translates to:
  /// **'Kostenlos und außerhalb einer Geschäftstätigkeit bereitgestellt; der Quellcode ist öffentlich.'**
  String get aboutNote5Text;

  /// No description provided for @aboutNote6Title.
  ///
  /// In de, this message translates to:
  /// **'6. Kontakt.'**
  String get aboutNote6Title;

  /// No description provided for @aboutNote6Text.
  ///
  /// In de, this message translates to:
  /// **'Fehler und Sicherheitslücken bitte über „Problem melden“ auf GitHub melden.'**
  String get aboutNote6Text;

  /// No description provided for @privacyTitle.
  ///
  /// In de, this message translates to:
  /// **'Datenschutz'**
  String get privacyTitle;

  /// No description provided for @privacy1.
  ///
  /// In de, this message translates to:
  /// **'Die App spricht nur mit deinem Server, unverschlüsselt per http nur im lokalen Netz, sonst nur per https. Sie überträgt keine Daten an den Entwickler und enthält keine Werbung, keine Analyse und keine Absturzberichte.'**
  String get privacy1;

  /// No description provided for @privacy2.
  ///
  /// In de, this message translates to:
  /// **'Auf dem Gerät liegen die Anmeldung im geschützten Speicher des Systems, Einstellungen, zwischengespeicherte Bilder und heruntergeladene Filme, Folgen und Musik. Einstellungen, die auf allen Geräten gelten sollen, liegen bei deinem Konto auf dem Server.'**
  String get privacy2;

  /// No description provided for @privacyWeb.
  ///
  /// In de, this message translates to:
  /// **'Im Browser liegen Anmeldung, Einstellungen und zwischengespeicherte Bilder im lokalen Speicher deines Browsers. Alles andere kommt von deinem Server; der Browser lädt nichts von fremden Rechnern. Es gibt keine Cookies, keine Werbung und keine Analyse.'**
  String get privacyWeb;

  /// No description provided for @privacy3.
  ///
  /// In de, this message translates to:
  /// **'Für die Daten auf dem Server ist sein Betreiber verantwortlich, in der Regel du selbst. Nach außen sendet der Server nur Anfragen an die Metadaten-Quellen: TMDB, TheTVDB, OMDb und fanart.tv (Titel, Jahr oder Nummer eines Films und dein Schlüssel), bei Musik MusicBrainz, Cover Art Archive, TheAudioDB und LRCLIB (Album, Künstler und Name eines Stücks), und lädt von dort Bilder. Die Musik-Quellen lassen sich einzeln ausschalten.'**
  String get privacy3;

  /// No description provided for @privacy4.
  ///
  /// In de, this message translates to:
  /// **'Bei jeder Anmeldung und jedem Fehlversuch schreibt der Server Benutzername und IP-Adresse in sein Protokoll. Die Einträge bleiben so lange, wie Docker das Container-Protokoll aufbewahrt.'**
  String get privacy4;

  /// No description provided for @imprintTitle.
  ///
  /// In de, this message translates to:
  /// **'Impressum'**
  String get imprintTitle;

  /// No description provided for @imprintProvider.
  ///
  /// In de, this message translates to:
  /// **'Anbieter der Software und verantwortlich für den Inhalt'**
  String get imprintProvider;

  /// No description provided for @imprintCountry.
  ///
  /// In de, this message translates to:
  /// **'Deutschland'**
  String get imprintCountry;

  /// No description provided for @logoInsteadOfTitle.
  ///
  /// In de, this message translates to:
  /// **'Logo statt Titelschrift'**
  String get logoInsteadOfTitle;

  /// No description provided for @logoInsteadOfTitleHint.
  ///
  /// In de, this message translates to:
  /// **'Hat ein Film oder eine Serie ein Logo, steht es auf der Titelseite statt des Namens. Ohne Logo bleibt die Schrift.'**
  String get logoInsteadOfTitleHint;

  /// No description provided for @qualityBadge.
  ///
  /// In de, this message translates to:
  /// **'Auflösung auf den Covern'**
  String get qualityBadge;

  /// No description provided for @qualityBadgeHint.
  ///
  /// In de, this message translates to:
  /// **'Zeigt HD oder 4K oben links auf den Covern von Filmen und Serien.'**
  String get qualityBadgeHint;

  /// No description provided for @trailerViaYoutube.
  ///
  /// In de, this message translates to:
  /// **'Wiedergabe über YouTube (youtube-nocookie.com).'**
  String get trailerViaYoutube;

  /// No description provided for @trailerViaYoutubeLoad.
  ///
  /// In de, this message translates to:
  /// **'Wiedergabe über YouTube (youtube-nocookie.com). Erst beim Abspielen wird etwas geladen.'**
  String get trailerViaYoutubeLoad;

  /// No description provided for @trailerViaYoutubePhone.
  ///
  /// In de, this message translates to:
  /// **'Wiedergabe über YouTube. Quer drehen für Vollbild.'**
  String get trailerViaYoutubePhone;

  /// No description provided for @trailerOpenYoutube.
  ///
  /// In de, this message translates to:
  /// **'Auf YouTube öffnen'**
  String get trailerOpenYoutube;

  /// No description provided for @trailerPlay.
  ///
  /// In de, this message translates to:
  /// **'Trailer abspielen'**
  String get trailerPlay;

  /// No description provided for @trailerBlockedTitle.
  ///
  /// In de, this message translates to:
  /// **'Dieser Trailer darf nur auf YouTube laufen'**
  String get trailerBlockedTitle;

  /// No description provided for @trailerBlockedText.
  ///
  /// In de, this message translates to:
  /// **'Der Anbieter hat das Einbetten in andere Apps gesperrt.'**
  String get trailerBlockedText;

  /// No description provided for @trailerMissingTitle.
  ///
  /// In de, this message translates to:
  /// **'Dieser Trailer lässt sich hier nicht abspielen'**
  String get trailerMissingTitle;

  /// No description provided for @trailerMissingText.
  ///
  /// In de, this message translates to:
  /// **'YouTube meldet, dass das Video nicht verfügbar ist.'**
  String get trailerMissingText;

  /// No description provided for @trailersTitle.
  ///
  /// In de, this message translates to:
  /// **'Trailer'**
  String get trailersTitle;

  /// No description provided for @trailersIntro.
  ///
  /// In de, this message translates to:
  /// **'Was der Knopf „Trailer“ auf der Titelseite abspielt. Gilt für alle Benutzer. Ist für einen Titel nichts davon da, verschwindet der Knopf.'**
  String get trailersIntro;

  /// No description provided for @trailersLocal.
  ///
  /// In de, this message translates to:
  /// **'Lokale Trailer'**
  String get trailersLocal;

  /// No description provided for @trailersLocalHint.
  ///
  /// In de, this message translates to:
  /// **'Videos im Ordner „Trailer“ oder „Trailers“ neben dem Film oder Dateien, deren Name auf „-trailer“ endet (z. B. „Alien (1979)-trailer.mkv“). Ein lokaler Trailer hat Vorrang vor YouTube.'**
  String get trailersLocalHint;

  /// No description provided for @trailersYoutube.
  ///
  /// In de, this message translates to:
  /// **'YouTube-Trailer'**
  String get trailersYoutube;

  /// No description provided for @trailersYoutubeHint.
  ///
  /// In de, this message translates to:
  /// **'Der Trailer aus den Metadaten läuft im eingebetteten Player von YouTube (youtube-nocookie.com). Geladen wird erst beim Abspielen.'**
  String get trailersYoutubeHint;

  /// No description provided for @subtitleAppOnly.
  ///
  /// In de, this message translates to:
  /// **'Bild-Untertitel als Datei: nur in der App'**
  String get subtitleAppOnly;

  /// No description provided for @multiFileLink.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Titel mit mehreren Dateien} other{{count} Titel mit mehreren Dateien}}'**
  String multiFileLink(int count);

  /// No description provided for @multiFileTitle.
  ///
  /// In de, this message translates to:
  /// **'Mehrere Dateien in „{name}“'**
  String multiFileTitle(String name);

  /// No description provided for @libraryCreateHint.
  ///
  /// In de, this message translates to:
  /// **'Alles hier lässt sich später unter „Bibliothek bearbeiten“ ändern.'**
  String get libraryCreateHint;

  /// No description provided for @libraryCreateHintShort.
  ///
  /// In de, this message translates to:
  /// **'Später unter „Bibliothek bearbeiten“ änderbar.'**
  String get libraryCreateHintShort;

  /// No description provided for @libraryCreateAndScan.
  ///
  /// In de, this message translates to:
  /// **'Anlegen und einlesen'**
  String get libraryCreateAndScan;

  /// No description provided for @libraryDisplay.
  ///
  /// In de, this message translates to:
  /// **'Anzeige'**
  String get libraryDisplay;

  /// No description provided for @reviewReasonUntried.
  ///
  /// In de, this message translates to:
  /// **'Noch nie abgeglichen, ohne Angaben'**
  String get reviewReasonUntried;

  /// No description provided for @reviewOpenTitles.
  ///
  /// In de, this message translates to:
  /// **'{count} offen'**
  String reviewOpenTitles(int count);

  /// No description provided for @reviewOneByOne.
  ///
  /// In de, this message translates to:
  /// **'Der Reihe nach abgleichen'**
  String get reviewOneByOne;

  /// No description provided for @reviewReasonNoneAlbum.
  ///
  /// In de, this message translates to:
  /// **'Kein Treffer bei MusicBrainz und TheAudioDB'**
  String get reviewReasonNoneAlbum;

  /// No description provided for @reviewKindMovie.
  ///
  /// In de, this message translates to:
  /// **'FILM'**
  String get reviewKindMovie;

  /// No description provided for @reviewKindShow.
  ///
  /// In de, this message translates to:
  /// **'SERIE'**
  String get reviewKindShow;

  /// No description provided for @reviewKindAlbum.
  ///
  /// In de, this message translates to:
  /// **'ALBUM'**
  String get reviewKindAlbum;

  /// No description provided for @kindMusic.
  ///
  /// In de, this message translates to:
  /// **'Musik'**
  String get kindMusic;

  /// No description provided for @autoEnabledHintMusic.
  ///
  /// In de, this message translates to:
  /// **'Nur neue Alben und Alben, die noch nie abgeglichen wurden'**
  String get autoEnabledHintMusic;

  /// No description provided for @autoByIdMusic.
  ///
  /// In de, this message translates to:
  /// **'Alben mit MusicBrainz-Nummer aus den Tags'**
  String get autoByIdMusic;

  /// No description provided for @autoSearchMusic.
  ///
  /// In de, this message translates to:
  /// **'Alben ohne Nummer suchen'**
  String get autoSearchMusic;

  /// No description provided for @autoSearchHintMusic.
  ///
  /// In de, this message translates to:
  /// **'Über Album, Künstler, Jahr und Zahl der Stücke, mit Punkten'**
  String get autoSearchHintMusic;

  /// No description provided for @autoMusicbrainzHint.
  ///
  /// In de, this message translates to:
  /// **'Alben: zuerst gefragt'**
  String get autoMusicbrainzHint;

  /// No description provided for @autoAudiodbHint.
  ///
  /// In de, this message translates to:
  /// **'Alben, wenn MusicBrainz nichts Sicheres findet; Texte und Fotos der Künstler'**
  String get autoAudiodbHint;

  /// No description provided for @autoFanartHint.
  ///
  /// In de, this message translates to:
  /// **'Hintergründe und Logos der Künstler'**
  String get autoFanartHint;

  /// No description provided for @autoFieldArtistInfo.
  ///
  /// In de, this message translates to:
  /// **'Künstler-Angaben'**
  String get autoFieldArtistInfo;

  /// No description provided for @autoFieldArtistInfoHint.
  ///
  /// In de, this message translates to:
  /// **'Foto, Text, Hintergrund, Logo'**
  String get autoFieldArtistInfoHint;

  /// No description provided for @autoProtectionMusic.
  ///
  /// In de, this message translates to:
  /// **'Es werden nur leere Felder gefüllt. Albumname, Künstler und Namen der Stücke übernimmt nur der Abgleich von Hand. Von Hand geänderte Angaben fasst der Abgleich nie an. Ein Album, das schon abgeglichen ist, wird nicht erneut abgeglichen.'**
  String get autoProtectionMusic;

  /// No description provided for @autoPointAlbum.
  ///
  /// In de, this message translates to:
  /// **'Album gleich (ohne Groß/Klein, Satzzeichen, „Der/Die/The“)'**
  String get autoPointAlbum;

  /// No description provided for @autoPointAlbumSimilar.
  ///
  /// In de, this message translates to:
  /// **'Album ähnlich (z. B. Zusatz fehlt)'**
  String get autoPointAlbumSimilar;

  /// No description provided for @autoPointArtist.
  ///
  /// In de, this message translates to:
  /// **'Künstler gleich'**
  String get autoPointArtist;

  /// No description provided for @autoPointArtistStart.
  ///
  /// In de, this message translates to:
  /// **'Künstler: Anfang gleich'**
  String get autoPointArtistStart;

  /// No description provided for @autoPointTracks.
  ///
  /// In de, this message translates to:
  /// **'Zahl der Stücke gleich'**
  String get autoPointTracks;

  /// No description provided for @autoPointTracksNear.
  ///
  /// In de, this message translates to:
  /// **'Zahl der Stücke bis 2 daneben'**
  String get autoPointTracksNear;

  /// No description provided for @autoPointMbid.
  ///
  /// In de, this message translates to:
  /// **'MusicBrainz-Nummer aus den Tags gleich'**
  String get autoPointMbid;

  /// No description provided for @scanWaiting.
  ///
  /// In de, this message translates to:
  /// **'Wartet, bis eine andere Bibliothek fertig eingelesen ist …'**
  String get scanWaiting;

  /// No description provided for @scanWaitingFor.
  ///
  /// In de, this message translates to:
  /// **'Wartet, bis „{name}“ fertig eingelesen ist …'**
  String scanWaitingFor(String name);

  /// No description provided for @sourcesMovies.
  ///
  /// In de, this message translates to:
  /// **'Filme und Serien'**
  String get sourcesMovies;

  /// No description provided for @sourcesMusic.
  ///
  /// In de, this message translates to:
  /// **'Musik'**
  String get sourcesMusic;

  /// No description provided for @sourceFanartHint.
  ///
  /// In de, this message translates to:
  /// **'Logos, Hintergründe und Plakate in hoher Qualität, auch für ältere und deutsche Titel. Bei Musik: Hintergründe und Logos der Künstler. Kostenloser Schlüssel unter fanart.tv.'**
  String get sourceFanartHint;

  /// No description provided for @sourceMusicbrainzHint.
  ///
  /// In de, this message translates to:
  /// **'Album, Künstler, Jahr, Titelliste und Cover in hoher Auflösung (Cover Art Archive). Ohne Schlüssel; höchstens eine Anfrage pro Sekunde, das erste Abgleichen großer Sammlungen dauert daher. Nummern von Picard in den Tags nutzt der Server direkt.'**
  String get sourceMusicbrainzHint;

  /// No description provided for @sourceAudiodbHint.
  ///
  /// In de, this message translates to:
  /// **'Künstlerfotos, Biografien und Künstler-Logos. Ohne eigenen Schlüssel gilt der freie Testschlüssel mit weniger Treffern; voller Zugang gegen kleinen Beitrag bei TheAudioDB.'**
  String get sourceAudiodbHint;

  /// No description provided for @sourceLrclibHint.
  ///
  /// In de, this message translates to:
  /// **'Songtexte, wo vorhanden zeitgenau zum Mitlesen. Ohne Schlüssel. Der Server fragt erst, wenn du im Player auf „Songtext“ tippst und kein Text neben der Datei oder in den Tags steht.'**
  String get sourceLrclibHint;

  /// No description provided for @sourceKeyOptional.
  ///
  /// In de, this message translates to:
  /// **'Eigener Schlüssel (freiwillig)'**
  String get sourceKeyOptional;

  /// No description provided for @sourceUse.
  ///
  /// In de, this message translates to:
  /// **'Verwenden'**
  String get sourceUse;

  /// No description provided for @sourceNoKeyNeeded.
  ///
  /// In de, this message translates to:
  /// **'Eingeschaltet, ohne Schlüssel'**
  String get sourceNoKeyNeeded;

  /// No description provided for @sourceOff.
  ///
  /// In de, this message translates to:
  /// **'Ausgeschaltet'**
  String get sourceOff;

  /// No description provided for @albumMatch.
  ///
  /// In de, this message translates to:
  /// **'Album abgleichen'**
  String get albumMatch;

  /// No description provided for @albumMatchPoints.
  ///
  /// In de, this message translates to:
  /// **'Punkte wie beim Film: Album, Künstler, Jahr und Zahl der Stücke. Steht eine MusicBrainz-Nummer von Picard in den Tags, ist der Treffer sicher (100).'**
  String get albumMatchPoints;

  /// No description provided for @albumMatchNote.
  ///
  /// In de, this message translates to:
  /// **'Ausgegraut: stimmt schon. Der automatische Abgleich ändert ein abgeglichenes Album nicht mehr. In die Musikdateien wird nichts geschrieben.'**
  String get albumMatchNote;

  /// No description provided for @albumMatchNoSources.
  ///
  /// In de, this message translates to:
  /// **'MusicBrainz und TheAudioDB sind ausgeschaltet. Das geht unter Einstellungen › Metadaten-Quellen.'**
  String get albumMatchNoSources;

  /// No description provided for @albumFieldCover.
  ///
  /// In de, this message translates to:
  /// **'Cover'**
  String get albumFieldCover;

  /// No description provided for @albumFieldName.
  ///
  /// In de, this message translates to:
  /// **'Album'**
  String get albumFieldName;

  /// No description provided for @albumFieldArtist.
  ///
  /// In de, this message translates to:
  /// **'Albumkünstler'**
  String get albumFieldArtist;

  /// No description provided for @albumFieldYear.
  ///
  /// In de, this message translates to:
  /// **'Jahr'**
  String get albumFieldYear;

  /// No description provided for @albumFieldGenre.
  ///
  /// In de, this message translates to:
  /// **'Genre'**
  String get albumFieldGenre;

  /// No description provided for @albumFieldLabel.
  ///
  /// In de, this message translates to:
  /// **'Label'**
  String get albumFieldLabel;

  /// No description provided for @albumFieldTracks.
  ///
  /// In de, this message translates to:
  /// **'Titelliste'**
  String get albumFieldTracks;

  /// No description provided for @albumFieldArtistInfo.
  ///
  /// In de, this message translates to:
  /// **'Künstlerbild'**
  String get albumFieldArtistInfo;

  /// No description provided for @albumTracksNamed.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Stück mit Namen} other{{count} Stücke mit Namen und Reihenfolge}}'**
  String albumTracksNamed(int count);

  /// No description provided for @albumArtistInfoNext.
  ///
  /// In de, this message translates to:
  /// **'Foto und Biografie von TheAudioDB und fanart.tv'**
  String get albumArtistInfoNext;

  /// No description provided for @artistLabel.
  ///
  /// In de, this message translates to:
  /// **'Künstler'**
  String get artistLabel;

  /// No description provided for @artistAbout.
  ///
  /// In de, this message translates to:
  /// **'Über {name}'**
  String artistAbout(String name);

  /// No description provided for @artistAlbums.
  ///
  /// In de, this message translates to:
  /// **'Alben bei dir'**
  String get artistAlbums;

  /// No description provided for @artistPlayAll.
  ///
  /// In de, this message translates to:
  /// **'Alle abspielen'**
  String get artistPlayAll;

  /// No description provided for @artistShuffle.
  ///
  /// In de, this message translates to:
  /// **'Zufällig'**
  String get artistShuffle;

  /// No description provided for @artistSince.
  ///
  /// In de, this message translates to:
  /// **'seit {year}'**
  String artistSince(int year);

  /// No description provided for @artistSource.
  ///
  /// In de, this message translates to:
  /// **'Foto und Biografie: {source}'**
  String artistSource(String source);

  /// No description provided for @artistBackdropSource.
  ///
  /// In de, this message translates to:
  /// **'Hintergrund: fanart.tv'**
  String get artistBackdropSource;

  /// No description provided for @lyricsSynced.
  ///
  /// In de, this message translates to:
  /// **'zeitgenau'**
  String get lyricsSynced;

  /// No description provided for @lyricsFromFile.
  ///
  /// In de, this message translates to:
  /// **'aus der .lrc-Datei'**
  String get lyricsFromFile;

  /// No description provided for @lyricsFromTags.
  ///
  /// In de, this message translates to:
  /// **'aus den Tags'**
  String get lyricsFromTags;

  /// No description provided for @lyricsHint.
  ///
  /// In de, this message translates to:
  /// **'Tippen auf eine Zeile springt an die Stelle.'**
  String get lyricsHint;

  /// No description provided for @mediaImagesTitle.
  ///
  /// In de, this message translates to:
  /// **'Bilder in den Medienordnern speichern'**
  String get mediaImagesTitle;

  /// No description provided for @mediaImagesHint.
  ///
  /// In de, this message translates to:
  /// **'Geladene und gewählte Bilder liegen neben den Dateien statt nur im Datenordner des Servers. So bleiben sie bei einem Umzug erhalten und gehören zu deinen Medien.'**
  String get mediaImagesHint;

  /// No description provided for @mediaImagesWarning.
  ///
  /// In de, this message translates to:
  /// **'Bereits vorhandene Bilder werden überschrieben oder gelöscht.'**
  String get mediaImagesWarning;

  /// No description provided for @mediaImagesFilms.
  ///
  /// In de, this message translates to:
  /// **'Filme und Serien'**
  String get mediaImagesFilms;

  /// No description provided for @mediaImagesMusic.
  ///
  /// In de, this message translates to:
  /// **'Musik'**
  String get mediaImagesMusic;

  /// No description provided for @mediaImagesRemoved.
  ///
  /// In de, this message translates to:
  /// **'Gelöscht werden andere Namen für dieselbe Art Bild'**
  String get mediaImagesRemoved;

  /// No description provided for @mediaImagesArtistFolder.
  ///
  /// In de, this message translates to:
  /// **'folder.jpg · fanart.jpg · logo.png (Künstlerordner)'**
  String get mediaImagesArtistFolder;

  /// No description provided for @mediaImagesAlbumFolder.
  ///
  /// In de, this message translates to:
  /// **'cover.jpg (Albumordner)'**
  String get mediaImagesAlbumFolder;

  /// No description provided for @mediaImagesSeasonFolder.
  ///
  /// In de, this message translates to:
  /// **'poster.jpg im Staffelordner'**
  String get mediaImagesSeasonFolder;

  /// No description provided for @mediaImagesConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'Bilder in die Medienordner schreiben?'**
  String get mediaImagesConfirmTitle;

  /// No description provided for @mediaImagesConfirmText.
  ///
  /// In de, this message translates to:
  /// **'Eine Aufgabe schreibt jetzt alle geladenen und gewählten Bilder neben die Dateien und löscht fremde Bilder derselben Art. Danach kommt jedes neue Bild gleich dorthin.'**
  String get mediaImagesConfirmText;

  /// No description provided for @mediaImagesWrite.
  ///
  /// In de, this message translates to:
  /// **'Bilder schreiben'**
  String get mediaImagesWrite;

  /// No description provided for @mediaImagesOverwrite.
  ///
  /// In de, this message translates to:
  /// **'Vorhandene überschreiben'**
  String get mediaImagesOverwrite;

  /// No description provided for @mediaImagesDelete.
  ///
  /// In de, this message translates to:
  /// **'Fremde Bilder löschen'**
  String get mediaImagesDelete;

  /// No description provided for @mediaImagesIrreversible.
  ///
  /// In de, this message translates to:
  /// **'Das lässt sich nicht rückgängig machen. Ohne Schreibrecht auf einem Ordner bleibt er, wie er ist.'**
  String get mediaImagesIrreversible;

  /// No description provided for @mediaImagesOn.
  ///
  /// In de, this message translates to:
  /// **'Einschalten und schreiben'**
  String get mediaImagesOn;

  /// No description provided for @settingsImages.
  ///
  /// In de, this message translates to:
  /// **'Bilder'**
  String get settingsImages;

  /// No description provided for @settingsFiles.
  ///
  /// In de, this message translates to:
  /// **'Dateien'**
  String get settingsFiles;

  /// No description provided for @taskMediaImages.
  ///
  /// In de, this message translates to:
  /// **'Bilder in die Medienordner schreiben'**
  String get taskMediaImages;

  /// No description provided for @taskMediaImagesInfo.
  ///
  /// In de, this message translates to:
  /// **'Schreibt die Bilder, die die App zeigt, unter festen Namen neben die Dateien und löscht fremde Bilder derselben Art. Startet beim Einschalten unter Metadaten-Dateien.'**
  String get taskMediaImagesInfo;

  /// No description provided for @cleanupTitle.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek aufräumen'**
  String get cleanupTitle;

  /// No description provided for @cleanupIntro.
  ///
  /// In de, this message translates to:
  /// **'Dateien in deinen Bibliotheken, die CouchOwl nie liest. Nichts ist vorab angehakt.'**
  String get cleanupIntro;

  /// No description provided for @cleanupSearch.
  ///
  /// In de, this message translates to:
  /// **'Neu suchen'**
  String get cleanupSearch;

  /// No description provided for @cleanupKindText.
  ///
  /// In de, this message translates to:
  /// **'Textdateien (.txt)'**
  String get cleanupKindText;

  /// No description provided for @cleanupKindWeb.
  ///
  /// In de, this message translates to:
  /// **'Webseiten und Links (.html, .htm, .url)'**
  String get cleanupKindWeb;

  /// No description provided for @cleanupKindChecksums.
  ///
  /// In de, this message translates to:
  /// **'Prüfsummen (.sfv, .md5)'**
  String get cleanupKindChecksums;

  /// No description provided for @cleanupKindPrograms.
  ///
  /// In de, this message translates to:
  /// **'Programme (.exe)'**
  String get cleanupKindPrograms;

  /// No description provided for @cleanupKindSystem.
  ///
  /// In de, this message translates to:
  /// **'Reste von Windows und macOS (Thumbs.db, desktop.ini, .DS_Store)'**
  String get cleanupKindSystem;

  /// No description provided for @cleanupKindSamples.
  ///
  /// In de, this message translates to:
  /// **'Beispiel-Videos (-sample)'**
  String get cleanupKindSamples;

  /// No description provided for @cleanupKindImages.
  ///
  /// In de, this message translates to:
  /// **'Bilder, die CouchOwl nicht nutzt (thumb.jpg, banner.jpg, landscape.jpg …)'**
  String get cleanupKindImages;

  /// No description provided for @cleanupFiles.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Datei} other{{count} Dateien}}'**
  String cleanupFiles(int count);

  /// No description provided for @cleanupMore.
  ///
  /// In de, this message translates to:
  /// **'… {count} weitere'**
  String cleanupMore(int count);

  /// No description provided for @cleanupNotListed.
  ///
  /// In de, this message translates to:
  /// **'Nicht in der Liste: NFO-Dateien (eigener Knopf unter Metadaten-Dateien), @eaDir und #recycle der Synology, Untertitel, Trailer und Extras.'**
  String get cleanupNotListed;

  /// No description provided for @cleanupDelete.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Datei löschen ({size})} other{{count} Dateien löschen ({size})}}'**
  String cleanupDelete(int count, String size);

  /// No description provided for @cleanupChecked.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{Nichts angehakt} =1{1 Art angehakt} other{{count} Arten angehakt}}'**
  String cleanupChecked(int count);

  /// No description provided for @cleanupStep.
  ///
  /// In de, this message translates to:
  /// **'Schritt {step} von 2'**
  String cleanupStep(int step);

  /// No description provided for @cleanupConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Datei ({size}) löschen?} other{{count} Dateien ({size}) löschen?}}'**
  String cleanupConfirmTitle(int count, String size);

  /// No description provided for @cleanupConfirmFinal.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Datei endgültig löschen?} other{{count} Dateien endgültig löschen?}}'**
  String cleanupConfirmFinal(int count);

  /// No description provided for @cleanupConfirmType.
  ///
  /// In de, this message translates to:
  /// **'Die Dateien gehen nicht in den Papierkorb der Synology. Zum Bestätigen tippe {word} ein.'**
  String cleanupConfirmType(String word);

  /// No description provided for @cleanupWord.
  ///
  /// In de, this message translates to:
  /// **'LÖSCHEN'**
  String get cleanupWord;

  /// No description provided for @cleanupFinal.
  ///
  /// In de, this message translates to:
  /// **'Endgültig löschen'**
  String get cleanupFinal;

  /// No description provided for @cleanupResult.
  ///
  /// In de, this message translates to:
  /// **'{deleted, plural, =1{1 Datei gelöscht} other{{deleted} Dateien gelöscht}} ({size}).'**
  String cleanupResult(int deleted, String size);

  /// No description provided for @cleanupFailed.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Datei ließ sich nicht löschen:} other{{count} Dateien ließen sich nicht löschen:}}'**
  String cleanupFailed(int count);

  /// No description provided for @cleanupRunning.
  ///
  /// In de, this message translates to:
  /// **'Lösche … {done} von {total} Dateien'**
  String cleanupRunning(int done, int total);

  /// No description provided for @cleanupReasonPermission.
  ///
  /// In de, this message translates to:
  /// **'keine Berechtigung'**
  String get cleanupReasonPermission;

  /// No description provided for @cleanupReasonReadOnly.
  ///
  /// In de, this message translates to:
  /// **'Ordner nur lesbar eingehängt'**
  String get cleanupReasonReadOnly;

  /// No description provided for @cleanupReasonGone.
  ///
  /// In de, this message translates to:
  /// **'schon nicht mehr da'**
  String get cleanupReasonGone;

  /// No description provided for @cleanupReasonOther.
  ///
  /// In de, this message translates to:
  /// **'anderer Fehler'**
  String get cleanupReasonOther;

  /// No description provided for @cleanupNothing.
  ///
  /// In de, this message translates to:
  /// **'Nichts gefunden, die Bibliothek ist aufgeräumt.'**
  String get cleanupNothing;

  /// No description provided for @libraryAdd.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek anlegen'**
  String get libraryAdd;

  /// No description provided for @libraryName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get libraryName;

  /// No description provided for @libraryKind.
  ///
  /// In de, this message translates to:
  /// **'Art'**
  String get libraryKind;

  /// No description provided for @kindMovies.
  ///
  /// In de, this message translates to:
  /// **'Filme'**
  String get kindMovies;

  /// No description provided for @kindShows.
  ///
  /// In de, this message translates to:
  /// **'Serien'**
  String get kindShows;

  /// No description provided for @libraryFolder.
  ///
  /// In de, this message translates to:
  /// **'Ordner'**
  String get libraryFolder;

  /// No description provided for @libraryNoFolders.
  ///
  /// In de, this message translates to:
  /// **'Im Medienordner des Servers liegt kein Ordner. Prüfe die Volumes in der docker-compose.yml.'**
  String get libraryNoFolders;

  /// No description provided for @create.
  ///
  /// In de, this message translates to:
  /// **'Anlegen'**
  String get create;

  /// No description provided for @cancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get cancel;

  /// No description provided for @remove.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get remove;

  /// No description provided for @libraryScan.
  ///
  /// In de, this message translates to:
  /// **'Neu einlesen'**
  String get libraryScan;

  /// No description provided for @libraryDeleteConfirm.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ aus dem Server entfernen? Die Dateien auf der Platte bleiben.'**
  String libraryDeleteConfirm(String name);

  /// No description provided for @scanRunning.
  ///
  /// In de, this message translates to:
  /// **'Wird eingelesen …'**
  String get scanRunning;

  /// No description provided for @scanNever.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht eingelesen'**
  String get scanNever;

  /// No description provided for @scanSummary.
  ///
  /// In de, this message translates to:
  /// **'{titles} Titel, {files} Dateien'**
  String scanSummary(int titles, int files);

  /// No description provided for @scanUnrecognized.
  ///
  /// In de, this message translates to:
  /// **'{count} nicht eingelesen'**
  String scanUnrecognized(int count);

  /// No description provided for @scanNoFfprobe.
  ///
  /// In de, this message translates to:
  /// **'ffprobe fehlt: Laufzeit, Auflösung und Tonspuren sind unbekannt.'**
  String get scanNoFfprobe;

  /// No description provided for @scanErrorNotFound.
  ///
  /// In de, this message translates to:
  /// **'Ordner nicht gefunden oder nicht lesbar. Es wurde nichts geändert.'**
  String get scanErrorNotFound;

  /// No description provided for @scanErrorEmpty.
  ///
  /// In de, this message translates to:
  /// **'Der Ordner ist leer. Ist das Laufwerk eingehängt? Es wurde nichts geändert.'**
  String get scanErrorEmpty;

  /// No description provided for @scanErrorOther.
  ///
  /// In de, this message translates to:
  /// **'Das Einlesen ist fehlgeschlagen.'**
  String get scanErrorOther;

  /// No description provided for @minutes.
  ///
  /// In de, this message translates to:
  /// **'{count} min'**
  String minutes(int count);

  /// No description provided for @seasonNumber.
  ///
  /// In de, this message translates to:
  /// **'Staffel {number}'**
  String seasonNumber(int number);

  /// No description provided for @specials.
  ///
  /// In de, this message translates to:
  /// **'Specials'**
  String get specials;

  /// No description provided for @episodeNumber.
  ///
  /// In de, this message translates to:
  /// **'Folge {number}'**
  String episodeNumber(int number);

  /// No description provided for @mediaAudio.
  ///
  /// In de, this message translates to:
  /// **'Ton'**
  String get mediaAudio;

  /// No description provided for @mediaSubtitles.
  ///
  /// In de, this message translates to:
  /// **'Untertitel'**
  String get mediaSubtitles;

  /// No description provided for @err_invalid_path.
  ///
  /// In de, this message translates to:
  /// **'Diesen Ordner gibt es im Medienordner nicht.'**
  String get err_invalid_path;

  /// No description provided for @err_invalid_name.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Namen eingeben (höchstens 100 Zeichen).'**
  String get err_invalid_name;

  /// No description provided for @err_scan_running.
  ///
  /// In de, this message translates to:
  /// **'Diese Bibliothek wird gerade eingelesen.'**
  String get err_scan_running;

  /// No description provided for @err_not_found.
  ///
  /// In de, this message translates to:
  /// **'Das gibt es nicht mehr.'**
  String get err_not_found;

  /// No description provided for @navForYou.
  ///
  /// In de, this message translates to:
  /// **'Für dich'**
  String get navForYou;

  /// No description provided for @navMusic.
  ///
  /// In de, this message translates to:
  /// **'Musik'**
  String get navMusic;

  /// No description provided for @navWatchlist.
  ///
  /// In de, this message translates to:
  /// **'Merkliste'**
  String get navWatchlist;

  /// No description provided for @searchHint.
  ///
  /// In de, this message translates to:
  /// **'Titel, Personen, Songs …'**
  String get searchHint;

  /// No description provided for @todayForYou.
  ///
  /// In de, this message translates to:
  /// **'Heute für dich'**
  String get todayForYou;

  /// No description provided for @todaySub.
  ///
  /// In de, this message translates to:
  /// **'aus deinen Filmen und Serien'**
  String get todaySub;

  /// No description provided for @play.
  ///
  /// In de, this message translates to:
  /// **'Abspielen'**
  String get play;

  /// No description provided for @continueWatching.
  ///
  /// In de, this message translates to:
  /// **'Weiterschauen'**
  String get continueWatching;

  /// No description provided for @edit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get edit;

  /// No description provided for @tagNew.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get tagNew;

  /// No description provided for @trailer.
  ///
  /// In de, this message translates to:
  /// **'Trailer'**
  String get trailer;

  /// No description provided for @tabOverview.
  ///
  /// In de, this message translates to:
  /// **'Übersicht'**
  String get tabOverview;

  /// No description provided for @tabCast.
  ///
  /// In de, this message translates to:
  /// **'Besetzung'**
  String get tabCast;

  /// No description provided for @tabChapters.
  ///
  /// In de, this message translates to:
  /// **'Kapitel'**
  String get tabChapters;

  /// No description provided for @tabExtras.
  ///
  /// In de, this message translates to:
  /// **'Extras'**
  String get tabExtras;

  /// No description provided for @similarTo.
  ///
  /// In de, this message translates to:
  /// **'Ähnlich wie {title}'**
  String similarTo(String title);

  /// No description provided for @playback.
  ///
  /// In de, this message translates to:
  /// **'Wiedergabe'**
  String get playback;

  /// No description provided for @playbackVersion.
  ///
  /// In de, this message translates to:
  /// **'Fassung'**
  String get playbackVersion;

  /// No description provided for @subtitlesOff.
  ///
  /// In de, this message translates to:
  /// **'Aus'**
  String get subtitlesOff;

  /// No description provided for @details.
  ///
  /// In de, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @director.
  ///
  /// In de, this message translates to:
  /// **'Regie'**
  String get director;

  /// No description provided for @studio.
  ///
  /// In de, this message translates to:
  /// **'Studio'**
  String get studio;

  /// No description provided for @detailFolder.
  ///
  /// In de, this message translates to:
  /// **'Ordner'**
  String get detailFolder;

  /// No description provided for @detailFile.
  ///
  /// In de, this message translates to:
  /// **'Datei'**
  String get detailFile;

  /// No description provided for @sources.
  ///
  /// In de, this message translates to:
  /// **'Quellen'**
  String get sources;

  /// No description provided for @comingLater.
  ///
  /// In de, this message translates to:
  /// **'Kommt mit einer späteren Stufe'**
  String get comingLater;

  /// No description provided for @hoursMinutes.
  ///
  /// In de, this message translates to:
  /// **'{hours} Std. {minutes} Min.'**
  String hoursMinutes(int hours, int minutes);

  /// No description provided for @watchlistAdd.
  ///
  /// In de, this message translates to:
  /// **'Zur Merkliste'**
  String get watchlistAdd;

  /// No description provided for @markSeen.
  ///
  /// In de, this message translates to:
  /// **'Als gesehen markieren'**
  String get markSeen;

  /// No description provided for @editMetadata.
  ///
  /// In de, this message translates to:
  /// **'Metadaten bearbeiten'**
  String get editMetadata;

  /// No description provided for @moreInfo.
  ///
  /// In de, this message translates to:
  /// **'Mehr Infos'**
  String get moreInfo;

  /// No description provided for @moreActions.
  ///
  /// In de, this message translates to:
  /// **'Mehr Aktionen'**
  String get moreActions;

  /// No description provided for @ratingFromNfo.
  ///
  /// In de, this message translates to:
  /// **'NFO'**
  String get ratingFromNfo;

  /// No description provided for @unknownValue.
  ///
  /// In de, this message translates to:
  /// **'–'**
  String get unknownValue;

  /// No description provided for @settings.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get settings;

  /// No description provided for @sectionPersonal.
  ///
  /// In de, this message translates to:
  /// **'Persönlich'**
  String get sectionPersonal;

  /// No description provided for @navAccount.
  ///
  /// In de, this message translates to:
  /// **'Konto'**
  String get navAccount;

  /// No description provided for @navCustomizeHome.
  ///
  /// In de, this message translates to:
  /// **'Startseite anpassen'**
  String get navCustomizeHome;

  /// No description provided for @sectionLibrary.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek'**
  String get sectionLibrary;

  /// No description provided for @navMetadataSources.
  ///
  /// In de, this message translates to:
  /// **'Metadaten-Quellen'**
  String get navMetadataSources;

  /// No description provided for @navMatching.
  ///
  /// In de, this message translates to:
  /// **'Metadaten-Dateien'**
  String get navMatching;

  /// No description provided for @sectionServer.
  ///
  /// In de, this message translates to:
  /// **'Server'**
  String get sectionServer;

  /// No description provided for @navUsers.
  ///
  /// In de, this message translates to:
  /// **'Benutzer'**
  String get navUsers;

  /// No description provided for @navTasks.
  ///
  /// In de, this message translates to:
  /// **'Laufende Aufgaben'**
  String get navTasks;

  /// No description provided for @navBackup.
  ///
  /// In de, this message translates to:
  /// **'Sicherung'**
  String get navBackup;

  /// No description provided for @navAbout.
  ///
  /// In de, this message translates to:
  /// **'Über'**
  String get navAbout;

  /// No description provided for @appearanceIntro.
  ///
  /// In de, this message translates to:
  /// **'Gilt auf diesem Gerät. Auf allen Geräten gleich: unten einschalten.'**
  String get appearanceIntro;

  /// No description provided for @colorScheme.
  ///
  /// In de, this message translates to:
  /// **'Farbschema'**
  String get colorScheme;

  /// No description provided for @schemeSystem.
  ///
  /// In de, this message translates to:
  /// **'Wie das System'**
  String get schemeSystem;

  /// No description provided for @schemeOled.
  ///
  /// In de, this message translates to:
  /// **'OLED (echtes Schwarz)'**
  String get schemeOled;

  /// No description provided for @colorFromTitle.
  ///
  /// In de, this message translates to:
  /// **'Farbe aus dem Titel'**
  String get colorFromTitle;

  /// No description provided for @colorFromTitleHint.
  ///
  /// In de, this message translates to:
  /// **'Seiten färben sich nach Cover und Hintergrundbild des gewählten Titels'**
  String get colorFromTitleHint;

  /// No description provided for @glowStrength.
  ///
  /// In de, this message translates to:
  /// **'Stärke des Farbscheins'**
  String get glowStrength;

  /// No description provided for @glowStrengthHint.
  ///
  /// In de, this message translates to:
  /// **'OLED hat einen eigenen Wert, von Haus aus aus'**
  String get glowStrengthHint;

  /// No description provided for @fixedAccent.
  ///
  /// In de, this message translates to:
  /// **'Feste Akzentfarbe'**
  String get fixedAccent;

  /// No description provided for @fixedAccentHint.
  ///
  /// In de, this message translates to:
  /// **'Wird benutzt, wenn „Farbe aus dem Titel“ aus ist'**
  String get fixedAccentHint;

  /// No description provided for @sameOnAllDevices.
  ///
  /// In de, this message translates to:
  /// **'Darstellung auf allen Geräten gleich'**
  String get sameOnAllDevices;

  /// No description provided for @sameOnAllDevicesHint.
  ///
  /// In de, this message translates to:
  /// **'Wird über den Server abgeglichen'**
  String get sameOnAllDevicesHint;

  /// No description provided for @accentName.
  ///
  /// In de, this message translates to:
  /// **'Akzentfarbe {number}'**
  String accentName(int number);

  /// No description provided for @showSeasons.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Serie · 1 Staffel} other{Serie · {count} Staffeln}}'**
  String showSeasons(int count);

  /// No description provided for @randomEpisode.
  ///
  /// In de, this message translates to:
  /// **'Zufällige Folge'**
  String get randomEpisode;

  /// No description provided for @episodesSeen.
  ///
  /// In de, this message translates to:
  /// **'{seen} von {total} Folgen gesehen'**
  String episodesSeen(int seen, int total);

  /// No description provided for @markSeasonSeen.
  ///
  /// In de, this message translates to:
  /// **'Staffel als gesehen markieren'**
  String get markSeasonSeen;

  /// No description provided for @episodeShort.
  ///
  /// In de, this message translates to:
  /// **'Folge {number}'**
  String episodeShort(int number);

  /// No description provided for @filterAll.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get filterAll;

  /// No description provided for @filterUnseen.
  ///
  /// In de, this message translates to:
  /// **'Ungesehen'**
  String get filterUnseen;

  /// No description provided for @filterGenre.
  ///
  /// In de, this message translates to:
  /// **'Genre'**
  String get filterGenre;

  /// No description provided for @filterDecade.
  ///
  /// In de, this message translates to:
  /// **'Jahrzehnt'**
  String get filterDecade;

  /// No description provided for @decadeName.
  ///
  /// In de, this message translates to:
  /// **'{decade}er'**
  String decadeName(String decade);

  /// No description provided for @filterNoMetadata.
  ///
  /// In de, this message translates to:
  /// **'Ohne Metadaten'**
  String get filterNoMetadata;

  /// No description provided for @sortBy.
  ///
  /// In de, this message translates to:
  /// **'Sortieren: {order}'**
  String sortBy(String order);

  /// No description provided for @sortAdded.
  ///
  /// In de, this message translates to:
  /// **'zuletzt hinzugefügt'**
  String get sortAdded;

  /// No description provided for @sortTitle.
  ///
  /// In de, this message translates to:
  /// **'Titel A–Z'**
  String get sortTitle;

  /// No description provided for @sortYear.
  ///
  /// In de, this message translates to:
  /// **'Jahr, neueste zuerst'**
  String get sortYear;

  /// No description provided for @libraryNoMatch.
  ///
  /// In de, this message translates to:
  /// **'Kein Titel passt zu dieser Auswahl.'**
  String get libraryNoMatch;

  /// No description provided for @jumpToLetter.
  ///
  /// In de, this message translates to:
  /// **'Springe zu {letter}'**
  String jumpToLetter(String letter);

  /// No description provided for @navSearch.
  ///
  /// In de, this message translates to:
  /// **'Suche'**
  String get navSearch;

  /// No description provided for @countMovies.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Film} other{{count} Filme}}'**
  String countMovies(int count);

  /// No description provided for @countShows.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Serie} other{{count} Serien}}'**
  String countShows(int count);

  /// No description provided for @sortAndView.
  ///
  /// In de, this message translates to:
  /// **'Sortieren und Ansicht'**
  String get sortAndView;

  /// No description provided for @castToTv.
  ///
  /// In de, this message translates to:
  /// **'Auf Fernseher abspielen'**
  String get castToTv;

  /// No description provided for @watchlistShort.
  ///
  /// In de, this message translates to:
  /// **'Merken'**
  String get watchlistShort;

  /// No description provided for @seenShort.
  ///
  /// In de, this message translates to:
  /// **'Gesehen'**
  String get seenShort;

  /// No description provided for @allSeen.
  ///
  /// In de, this message translates to:
  /// **'Alle gesehen'**
  String get allSeen;

  /// No description provided for @subtitlesShort.
  ///
  /// In de, this message translates to:
  /// **'UT aus'**
  String get subtitlesShort;

  /// No description provided for @playerPaused.
  ///
  /// In de, this message translates to:
  /// **'Angehalten'**
  String get playerPaused;

  /// No description provided for @playerDirect.
  ///
  /// In de, this message translates to:
  /// **'Direkt'**
  String get playerDirect;

  /// No description provided for @back10.
  ///
  /// In de, this message translates to:
  /// **'10 Sekunden zurück'**
  String get back10;

  /// No description provided for @forward10.
  ///
  /// In de, this message translates to:
  /// **'10 Sekunden vor'**
  String get forward10;

  /// No description provided for @pause.
  ///
  /// In de, this message translates to:
  /// **'Anhalten'**
  String get pause;

  /// No description provided for @lockScreen.
  ///
  /// In de, this message translates to:
  /// **'Bildschirm sperren'**
  String get lockScreen;

  /// No description provided for @playerError.
  ///
  /// In de, this message translates to:
  /// **'Diese Datei lässt sich hier nicht abspielen.'**
  String get playerError;

  /// No description provided for @playerErrorWeb.
  ///
  /// In de, this message translates to:
  /// **'Im Browser laufen nur Formate, die der Browser kennt. In der App für Handy und Tablet spielt die Datei.'**
  String get playerErrorWeb;

  /// No description provided for @resume.
  ///
  /// In de, this message translates to:
  /// **'Fortsetzen'**
  String get resume;

  /// No description provided for @continueEpisode.
  ///
  /// In de, this message translates to:
  /// **'Staffel {season} · Folge {episode} weiterschauen'**
  String continueEpisode(int season, int episode);

  /// No description provided for @episodeLabel.
  ///
  /// In de, this message translates to:
  /// **'S{season} · F{episode}'**
  String episodeLabel(int season, int episode);

  /// No description provided for @episodeQuoted.
  ///
  /// In de, this message translates to:
  /// **'F{number} „{name}“'**
  String episodeQuoted(int number, String name);

  /// No description provided for @trackNumber.
  ///
  /// In de, this message translates to:
  /// **'Spur {number}'**
  String trackNumber(int number);

  /// No description provided for @trackAuto.
  ///
  /// In de, this message translates to:
  /// **'Automatisch'**
  String get trackAuto;

  /// No description provided for @statusSeen.
  ///
  /// In de, this message translates to:
  /// **'Gesehen'**
  String get statusSeen;

  /// No description provided for @statusNext.
  ///
  /// In de, this message translates to:
  /// **'Als Nächstes'**
  String get statusNext;

  /// No description provided for @timeLeft.
  ///
  /// In de, this message translates to:
  /// **'noch {time}'**
  String timeLeft(String time);

  /// No description provided for @watchlistRemove.
  ///
  /// In de, this message translates to:
  /// **'Von der Merkliste nehmen'**
  String get watchlistRemove;

  /// No description provided for @markUnseen.
  ///
  /// In de, this message translates to:
  /// **'Als ungesehen markieren'**
  String get markUnseen;

  /// No description provided for @countTitles.
  ///
  /// In de, this message translates to:
  /// **'{count} Titel'**
  String countTitles(int count);

  /// No description provided for @watchlistEmpty.
  ///
  /// In de, this message translates to:
  /// **'Deine Merkliste ist leer. Auf der Seite eines Titels setzt du ihn mit dem Plus darauf.'**
  String get watchlistEmpty;

  /// No description provided for @markSeasonUnseen.
  ///
  /// In de, this message translates to:
  /// **'Staffel als ungesehen markieren'**
  String get markSeasonUnseen;

  /// No description provided for @allUnseen.
  ///
  /// In de, this message translates to:
  /// **'Alle ungesehen'**
  String get allUnseen;

  /// No description provided for @err_invalid_position.
  ///
  /// In de, this message translates to:
  /// **'Der Stand ließ sich nicht speichern.'**
  String get err_invalid_position;

  /// No description provided for @close.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get close;

  /// No description provided for @save.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert.'**
  String get saved;

  /// No description provided for @kindMovie.
  ///
  /// In de, this message translates to:
  /// **'Film'**
  String get kindMovie;

  /// No description provided for @kindShow.
  ///
  /// In de, this message translates to:
  /// **'Serie'**
  String get kindShow;

  /// No description provided for @creator.
  ///
  /// In de, this message translates to:
  /// **'Idee'**
  String get creator;

  /// No description provided for @writer.
  ///
  /// In de, this message translates to:
  /// **'Buch'**
  String get writer;

  /// No description provided for @chapterNumber.
  ///
  /// In de, this message translates to:
  /// **'Kapitel {number}'**
  String chapterNumber(int number);

  /// No description provided for @chapterNamed.
  ///
  /// In de, this message translates to:
  /// **'Kapitel {number} „{name}“'**
  String chapterNamed(int number, String name);

  /// No description provided for @fileNotWritable.
  ///
  /// In de, this message translates to:
  /// **'Übernommen. Die Metadaten-Datei ließ sich nicht schreiben: Der Medienordner ist nur lesbar.'**
  String get fileNotWritable;

  /// No description provided for @matchOnline.
  ///
  /// In de, this message translates to:
  /// **'Online abgleichen'**
  String get matchOnline;

  /// No description provided for @matchProgress.
  ///
  /// In de, this message translates to:
  /// **'Abgleich prüfen · {current} von {total}'**
  String matchProgress(int current, int total);

  /// No description provided for @matchTvdbShows.
  ///
  /// In de, this message translates to:
  /// **'TheTVDB (nur Serien)'**
  String get matchTvdbShows;

  /// No description provided for @matchLocalNfo.
  ///
  /// In de, this message translates to:
  /// **'NFO lokal'**
  String get matchLocalNfo;

  /// No description provided for @matchSearchHint.
  ///
  /// In de, this message translates to:
  /// **'Suche nach Titel oder ID'**
  String get matchSearchHint;

  /// No description provided for @matchSearchIds.
  ///
  /// In de, this message translates to:
  /// **'Auch möglich: tmdb:12345, tvdb:12345 oder tt1234567'**
  String get matchSearchIds;

  /// No description provided for @matchNoKeys.
  ///
  /// In de, this message translates to:
  /// **'Noch ist kein Schlüssel für eine Quelle eingetragen. Das geht unter Einstellungen › Metadaten-Quellen.'**
  String get matchNoKeys;

  /// No description provided for @matchNoHits.
  ///
  /// In de, this message translates to:
  /// **'Keine Treffer. Versuche es mit dem Originaltitel oder einer Nummer.'**
  String get matchNoHits;

  /// No description provided for @matchExact.
  ///
  /// In de, this message translates to:
  /// **'Titel + Jahr passen'**
  String get matchExact;

  /// No description provided for @matchTitleOnly.
  ///
  /// In de, this message translates to:
  /// **'nur Titel ähnlich'**
  String get matchTitleOnly;

  /// No description provided for @matchCompare.
  ///
  /// In de, this message translates to:
  /// **'Vergleich'**
  String get matchCompare;

  /// No description provided for @matchSameHidden.
  ///
  /// In de, this message translates to:
  /// **'gleiche Werte ausgeblendet'**
  String get matchSameHidden;

  /// No description provided for @matchShowAll.
  ///
  /// In de, this message translates to:
  /// **'Alle Felder zeigen'**
  String get matchShowAll;

  /// No description provided for @matchPickHit.
  ///
  /// In de, this message translates to:
  /// **'Links einen Treffer wählen.'**
  String get matchPickHit;

  /// No description provided for @matchNothingNew.
  ///
  /// In de, this message translates to:
  /// **'Die Quelle weiß nichts, was hier nicht schon steht.'**
  String get matchNothingNew;

  /// No description provided for @matchNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt'**
  String get matchNow;

  /// No description provided for @matchNewFrom.
  ///
  /// In de, this message translates to:
  /// **'Neu von {source}'**
  String matchNewFrom(String source);

  /// No description provided for @matchLocked.
  ///
  /// In de, this message translates to:
  /// **'gesperrt, wird nicht geändert'**
  String get matchLocked;

  /// No description provided for @matchTake.
  ///
  /// In de, this message translates to:
  /// **'{field} übernehmen'**
  String matchTake(String field);

  /// No description provided for @matchHasCover.
  ///
  /// In de, this message translates to:
  /// **'vorhanden'**
  String get matchHasCover;

  /// No description provided for @matchNewCover.
  ///
  /// In de, this message translates to:
  /// **'neues Bild'**
  String get matchNewCover;

  /// No description provided for @matchCastMore.
  ///
  /// In de, this message translates to:
  /// **'{names} und {count} weitere'**
  String matchCastMore(String names, int count);

  /// No description provided for @matchEpisodes.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Name und Beschreibung für 1 Folge} other{Namen und Beschreibungen für {count} Folgen}}'**
  String matchEpisodes(int count);

  /// No description provided for @matchWriteFile.
  ///
  /// In de, this message translates to:
  /// **'Metadaten-Datei neben die Datei schreiben'**
  String get matchWriteFile;

  /// No description provided for @matchSkip.
  ///
  /// In de, this message translates to:
  /// **'Überspringen'**
  String get matchSkip;

  /// No description provided for @matchApply.
  ///
  /// In de, this message translates to:
  /// **'{count} übernehmen & weiter'**
  String matchApply(int count);

  /// No description provided for @fieldCover.
  ///
  /// In de, this message translates to:
  /// **'Cover'**
  String get fieldCover;

  /// No description provided for @fieldBackdrop.
  ///
  /// In de, this message translates to:
  /// **'Hintergrundbild'**
  String get fieldBackdrop;

  /// No description provided for @fieldTitle.
  ///
  /// In de, this message translates to:
  /// **'Titel'**
  String get fieldTitle;

  /// No description provided for @fieldSortTitle.
  ///
  /// In de, this message translates to:
  /// **'Sortiertitel'**
  String get fieldSortTitle;

  /// No description provided for @fieldSortTitleHint.
  ///
  /// In de, this message translates to:
  /// **'Danach sortiert die Bibliothek, z. B. „American Pie 1“. Leer: nach dem Titel.'**
  String get fieldSortTitleHint;

  /// No description provided for @fieldOriginalTitle.
  ///
  /// In de, this message translates to:
  /// **'Originaltitel'**
  String get fieldOriginalTitle;

  /// No description provided for @fieldYear.
  ///
  /// In de, this message translates to:
  /// **'Jahr'**
  String get fieldYear;

  /// No description provided for @fieldPlot.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung'**
  String get fieldPlot;

  /// No description provided for @fieldTagline.
  ///
  /// In de, this message translates to:
  /// **'Untertitel des Films'**
  String get fieldTagline;

  /// No description provided for @fieldRatings.
  ///
  /// In de, this message translates to:
  /// **'Bewertungen'**
  String get fieldRatings;

  /// No description provided for @fieldAge.
  ///
  /// In de, this message translates to:
  /// **'Altersfreigabe'**
  String get fieldAge;

  /// No description provided for @fieldRuntime.
  ///
  /// In de, this message translates to:
  /// **'Laufzeit'**
  String get fieldRuntime;

  /// No description provided for @fieldRuntimeMinutes.
  ///
  /// In de, this message translates to:
  /// **'Laufzeit in Minuten'**
  String get fieldRuntimeMinutes;

  /// No description provided for @fieldPremiered.
  ///
  /// In de, this message translates to:
  /// **'Erstveröffentlichung'**
  String get fieldPremiered;

  /// No description provided for @fieldEpisodes.
  ///
  /// In de, this message translates to:
  /// **'Folgen'**
  String get fieldEpisodes;

  /// No description provided for @editLockHint.
  ///
  /// In de, this message translates to:
  /// **'Ein geschlossenes Schloss schützt das Feld: Ein Abgleich ändert es dann nicht mehr. Was du hier änderst, schließt sein Schloss von selbst.'**
  String get editLockHint;

  /// No description provided for @editFromMatch.
  ///
  /// In de, this message translates to:
  /// **'AUS DEM ABGLEICH · NUR SPERREN'**
  String get editFromMatch;

  /// No description provided for @editFromMatchHint.
  ///
  /// In de, this message translates to:
  /// **'Diese Angaben kommen von der Quelle. Hier siehst du, was gerade da ist; ein geschlossenes Schloss verhindert, dass ein neuer Abgleich sie ersetzt.'**
  String get editFromMatchHint;

  /// No description provided for @editImageFile.
  ///
  /// In de, this message translates to:
  /// **'Datei im Ordner: {name}'**
  String editImageFile(String name);

  /// No description provided for @editImageNet.
  ///
  /// In de, this message translates to:
  /// **'aus dem Netz'**
  String get editImageNet;

  /// No description provided for @editNoImage.
  ///
  /// In de, this message translates to:
  /// **'noch keins'**
  String get editNoImage;

  /// No description provided for @editNothing.
  ///
  /// In de, this message translates to:
  /// **'keine'**
  String get editNothing;

  /// No description provided for @editPeople.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Person} other{{count} Personen}}'**
  String editPeople(int count);

  /// No description provided for @editCommaHint.
  ///
  /// In de, this message translates to:
  /// **'Mehrere mit Komma trennen'**
  String get editCommaHint;

  /// No description provided for @editDateHint.
  ///
  /// In de, this message translates to:
  /// **'TT.MM.JJJJ'**
  String get editDateHint;

  /// No description provided for @editTrailerHint.
  ///
  /// In de, this message translates to:
  /// **'Adresse mit https://'**
  String get editTrailerHint;

  /// No description provided for @lockOpen.
  ///
  /// In de, this message translates to:
  /// **'Sperre aufheben'**
  String get lockOpen;

  /// No description provided for @lockClose.
  ///
  /// In de, this message translates to:
  /// **'Feld sperren'**
  String get lockClose;

  /// No description provided for @searchAll.
  ///
  /// In de, this message translates to:
  /// **'Alles'**
  String get searchAll;

  /// No description provided for @searchTitles.
  ///
  /// In de, this message translates to:
  /// **'Filme & Serien'**
  String get searchTitles;

  /// No description provided for @searchPeople.
  ///
  /// In de, this message translates to:
  /// **'Personen'**
  String get searchPeople;

  /// No description provided for @searchEpisodes.
  ///
  /// In de, this message translates to:
  /// **'Folgen'**
  String get searchEpisodes;

  /// No description provided for @searchNothing.
  ///
  /// In de, this message translates to:
  /// **'Nichts gefunden.'**
  String get searchNothing;

  /// No description provided for @searchBest.
  ///
  /// In de, this message translates to:
  /// **'Bester Treffer · {kind}'**
  String searchBest(String kind);

  /// No description provided for @searchPersonTitles.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Titel in deiner Bibliothek} other{{count} Titel in deiner Bibliothek}}'**
  String searchPersonTitles(int count);

  /// No description provided for @musicDiscover.
  ///
  /// In de, this message translates to:
  /// **'Entdecken'**
  String get musicDiscover;

  /// No description provided for @musicAlbums.
  ///
  /// In de, this message translates to:
  /// **'Alben'**
  String get musicAlbums;

  /// No description provided for @musicArtists.
  ///
  /// In de, this message translates to:
  /// **'Künstler'**
  String get musicArtists;

  /// No description provided for @musicPlaylists.
  ///
  /// In de, this message translates to:
  /// **'Playlists'**
  String get musicPlaylists;

  /// No description provided for @musicMixes.
  ///
  /// In de, this message translates to:
  /// **'Für dich gemischt'**
  String get musicMixes;

  /// No description provided for @musicNew.
  ///
  /// In de, this message translates to:
  /// **'Neu in der Sammlung'**
  String get musicNew;

  /// No description provided for @musicAllAlbums.
  ///
  /// In de, this message translates to:
  /// **'Alle Alben'**
  String get musicAllAlbums;

  /// No description provided for @musicEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Musik. Der Verwalter legt unter Einstellungen › Bibliotheken eine Bibliothek der Art „Musik“ an.'**
  String get musicEmpty;

  /// No description provided for @musicAlbumCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Album} other{{count} Alben}}'**
  String musicAlbumCount(int count);

  /// No description provided for @musicTrackCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Stück} other{{count} Stücke}}'**
  String musicTrackCount(int count);

  /// No description provided for @musicNowPlaying.
  ///
  /// In de, this message translates to:
  /// **'Jetzt läuft'**
  String get musicNowPlaying;

  /// No description provided for @musicNothing.
  ///
  /// In de, this message translates to:
  /// **'Nichts läuft'**
  String get musicNothing;

  /// No description provided for @musicPickAlbum.
  ///
  /// In de, this message translates to:
  /// **'Wähle ein Album'**
  String get musicPickAlbum;

  /// No description provided for @musicFavorite.
  ///
  /// In de, this message translates to:
  /// **'Favorit'**
  String get musicFavorite;

  /// No description provided for @musicLyrics.
  ///
  /// In de, this message translates to:
  /// **'Songtext'**
  String get musicLyrics;

  /// No description provided for @musicShuffle.
  ///
  /// In de, this message translates to:
  /// **'Zufällige Reihenfolge'**
  String get musicShuffle;

  /// No description provided for @musicPrevious.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get musicPrevious;

  /// No description provided for @musicNext.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get musicNext;

  /// No description provided for @musicAlbum.
  ///
  /// In de, this message translates to:
  /// **'Album'**
  String get musicAlbum;

  /// No description provided for @musicSong.
  ///
  /// In de, this message translates to:
  /// **'Song'**
  String get musicSong;

  /// No description provided for @accountIntro.
  ///
  /// In de, this message translates to:
  /// **'Angemeldet als {username}.'**
  String accountIntro(String username);

  /// No description provided for @changePassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort ändern'**
  String get changePassword;

  /// No description provided for @currentPassword.
  ///
  /// In de, this message translates to:
  /// **'Aktuelles Passwort'**
  String get currentPassword;

  /// No description provided for @newPassword.
  ///
  /// In de, this message translates to:
  /// **'Neues Passwort'**
  String get newPassword;

  /// No description provided for @passwordChanged.
  ///
  /// In de, this message translates to:
  /// **'Passwort geändert. Auf anderen Geräten ist dieses Konto jetzt abgemeldet.'**
  String get passwordChanged;

  /// No description provided for @passwordChangeDisabled.
  ///
  /// In de, this message translates to:
  /// **'Für dieses Konto hat der Verwalter das Ändern des Passworts abgeschaltet.'**
  String get passwordChangeDisabled;

  /// No description provided for @playbackIntro.
  ///
  /// In de, this message translates to:
  /// **'Gilt für den Player auf diesem Gerät.'**
  String get playbackIntro;

  /// No description provided for @autoplayNext.
  ///
  /// In de, this message translates to:
  /// **'Nächste Folge von selbst'**
  String get autoplayNext;

  /// No description provided for @autoplayNextHint.
  ///
  /// In de, this message translates to:
  /// **'Nach dem Ende einer Folge läuft die nächste weiter.'**
  String get autoplayNextHint;

  /// No description provided for @preferredAudio.
  ///
  /// In de, this message translates to:
  /// **'Tonspur'**
  String get preferredAudio;

  /// No description provided for @preferredAudioHint.
  ///
  /// In de, this message translates to:
  /// **'Diese Sprache wählt der Player, wenn die Datei sie hat.'**
  String get preferredAudioHint;

  /// No description provided for @preferredSubtitles.
  ///
  /// In de, this message translates to:
  /// **'Untertitel'**
  String get preferredSubtitles;

  /// No description provided for @preferredSubtitlesHint.
  ///
  /// In de, this message translates to:
  /// **'In dieser Sprache einschalten, wenn die Datei sie hat.'**
  String get preferredSubtitlesHint;

  /// No description provided for @serverWait.
  ///
  /// In de, this message translates to:
  /// **'Warten auf den Server'**
  String get serverWait;

  /// No description provided for @serverWaitHint.
  ///
  /// In de, this message translates to:
  /// **'So lange wartet der Player, bis der Server mit einer Umwandlung beginnt. Ohne Grafikeinheit braucht 4K länger. Gilt ab dem nächsten Film.'**
  String get serverWaitHint;

  /// No description provided for @playerPreparing.
  ///
  /// In de, this message translates to:
  /// **'Der Server bereitet den Film vor …'**
  String get playerPreparing;

  /// No description provided for @playbackBuffer.
  ///
  /// In de, this message translates to:
  /// **'Puffer'**
  String get playbackBuffer;

  /// No description provided for @playbackBufferHint.
  ///
  /// In de, this message translates to:
  /// **'So viel lädt der Player auf diesem Gerät voraus. Mehr hilft bei kurzen Aussetzern im Netz und belegt mehr Arbeitsspeicher. „Auf dem Gerät“ legt den Puffer in den Gerätespeicher: Dann lädt der Player weiter voraus, so schnell das WLAN es schafft. Ist das WLAN langsamer als der Film, hilft es, ihn nach dem Start eine Weile pausiert laden zu lassen. Mindestens 2 GB bleiben frei; nach dem Film wird der Platz wieder frei. Gilt ab dem nächsten Film.'**
  String get playbackBufferHint;

  /// No description provided for @languageOfFile.
  ///
  /// In de, this message translates to:
  /// **'Wie die Datei'**
  String get languageOfFile;

  /// No description provided for @homeIntro.
  ///
  /// In de, this message translates to:
  /// **'Welche Reihen „Für dich“ zeigt.'**
  String get homeIntro;

  /// No description provided for @homeMusicHint.
  ///
  /// In de, this message translates to:
  /// **'Die neuesten Alben, sobald es Musik gibt.'**
  String get homeMusicHint;

  /// No description provided for @aboutSource.
  ///
  /// In de, this message translates to:
  /// **'Quelltext'**
  String get aboutSource;

  /// No description provided for @aboutAttribution.
  ///
  /// In de, this message translates to:
  /// **'Dieses Produkt nutzt die Schnittstelle von TMDB, ist aber weder von TMDB unterstützt noch zertifiziert. Metadaten stammen außerdem von TheTVDB, OMDb und fanart.tv, für Musik von MusicBrainz, dem Cover Art Archive, TheAudioDB und LRCLIB; bitte erwäge, dort fehlende Angaben zu ergänzen oder die Dienste zu unterstützen.'**
  String get aboutAttribution;

  /// No description provided for @aboutLicenses.
  ///
  /// In de, this message translates to:
  /// **'Lizenzen der verwendeten Bausteine'**
  String get aboutLicenses;

  /// No description provided for @sourcesIntro.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel für die Dienste, von denen Beschreibungen, Besetzung, Bewertungen und Bilder kommen. Der Server zeigt einen Schlüssel nie wieder an.'**
  String get sourcesIntro;

  /// No description provided for @sourceKey.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel (API-Key)'**
  String get sourceKey;

  /// No description provided for @sourceKeyOwn.
  ///
  /// In de, this message translates to:
  /// **'Eigener Schlüssel (API-Key)'**
  String get sourceKeyOwn;

  /// No description provided for @sourceTvdbPin.
  ///
  /// In de, this message translates to:
  /// **'PIN deines TheTVDB-Abos'**
  String get sourceTvdbPin;

  /// No description provided for @sourceKeySet.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel eingetragen'**
  String get sourceKeySet;

  /// No description provided for @sourceKeyMissing.
  ///
  /// In de, this message translates to:
  /// **'Kein Schlüssel'**
  String get sourceKeyMissing;

  /// No description provided for @sourceOk.
  ///
  /// In de, this message translates to:
  /// **'Verbindung in Ordnung'**
  String get sourceOk;

  /// No description provided for @sourceTmdbHint.
  ///
  /// In de, this message translates to:
  /// **'Kostenlos unter themoviedb.org › Einstellungen › API. Beide Arten von Schlüssel gehen. Liefert deutsche Texte, Besetzung, Bilder und Trailer.'**
  String get sourceTmdbHint;

  /// No description provided for @sourceTvdbHint.
  ///
  /// In de, this message translates to:
  /// **'Für Serien. Ein Schlüssel gehört zu einem Projekt bei thetvdb.com. Verlangt er ein Abo, kommt die PIN aus deinem TheTVDB-Konto dazu.'**
  String get sourceTvdbHint;

  /// No description provided for @sourceTvdbBuiltin.
  ///
  /// In de, this message translates to:
  /// **'Für Serien. Dieser Server bringt einen Schlüssel mit; ein eigener hat Vorrang. Verlangt der Schlüssel ein Abo, kommt die PIN aus deinem TheTVDB-Konto dazu.'**
  String get sourceTvdbBuiltin;

  /// No description provided for @sourceOmdbHint.
  ///
  /// In de, this message translates to:
  /// **'Kostenlos unter omdbapi.com. Liefert die Bewertungen von IMDb, Rotten Tomatoes und Metacritic.'**
  String get sourceOmdbHint;

  /// No description provided for @sourceLanguage.
  ///
  /// In de, this message translates to:
  /// **'Sprache der Texte'**
  String get sourceLanguage;

  /// No description provided for @sourceLanguageHint.
  ///
  /// In de, this message translates to:
  /// **'In dieser Sprache holt der Server Titel und Beschreibungen.'**
  String get sourceLanguageHint;

  /// No description provided for @sourcesTest.
  ///
  /// In de, this message translates to:
  /// **'Verbindung prüfen'**
  String get sourcesTest;

  /// No description provided for @matchingIntro.
  ///
  /// In de, this message translates to:
  /// **'Die eigene Metadaten-Datei neben den Medien pflegen. Gesperrte Felder (Schloss unter „Metadaten bearbeiten“) ändert kein Abgleich.'**
  String get matchingIntro;

  /// No description provided for @matchOpenHint.
  ///
  /// In de, this message translates to:
  /// **'Der Reihe nach prüfen: Treffer wählen, Felder anhaken, übernehmen.'**
  String get matchOpenHint;

  /// No description provided for @taskScan.
  ///
  /// In de, this message translates to:
  /// **'Alle Bibliotheken einlesen'**
  String get taskScan;

  /// No description provided for @taskFiles.
  ///
  /// In de, this message translates to:
  /// **'Metadaten-Dateien schreiben'**
  String get taskFiles;

  /// No description provided for @taskFilesHint.
  ///
  /// In de, this message translates to:
  /// **'Legt für jeden Titel couchowl.json neben die Medien. Braucht Schreibrecht auf den Medienordnern.'**
  String get taskFilesHint;

  /// No description provided for @taskRun.
  ///
  /// In de, this message translates to:
  /// **'Starten'**
  String get taskRun;

  /// No description provided for @taskStarted.
  ///
  /// In de, this message translates to:
  /// **'Gestartet. Den Stand zeigt „Laufende Aufgaben“.'**
  String get taskStarted;

  /// No description provided for @nfoClean.
  ///
  /// In de, this message translates to:
  /// **'Alte NFO-Dateien aufräumen'**
  String get nfoClean;

  /// No description provided for @nfoCleanHint.
  ///
  /// In de, this message translates to:
  /// **'Entfernt die NFO anderer Anbieter bei Titeln, die schon eine eigene Metadaten-Datei haben. Vorher siehst du die Liste.'**
  String get nfoCleanHint;

  /// No description provided for @nfoPreview.
  ///
  /// In de, this message translates to:
  /// **'Vorschau'**
  String get nfoPreview;

  /// No description provided for @nfoNothing.
  ///
  /// In de, this message translates to:
  /// **'Es gibt keine NFO, die eine eigene Metadaten-Datei abgelöst hat.'**
  String get nfoNothing;

  /// No description provided for @nfoConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 NFO-Datei entfernen?} other{{count} NFO-Dateien entfernen?}}'**
  String nfoConfirmTitle(int count);

  /// No description provided for @nfoConfirmText.
  ///
  /// In de, this message translates to:
  /// **'Die Dateien werden von der Platte gelöscht. Die Angaben stehen in den Metadaten-Dateien daneben.'**
  String get nfoConfirmText;

  /// No description provided for @nfoDeleted.
  ///
  /// In de, this message translates to:
  /// **'{deleted} entfernt, {failed} nicht löschbar.'**
  String nfoDeleted(int deleted, int failed);

  /// No description provided for @usersIntro.
  ///
  /// In de, this message translates to:
  /// **'Jedes Konto hat seinen eigenen Stand, seine Merkliste und seine Einstellungen.'**
  String get usersIntro;

  /// No description provided for @userAdd.
  ///
  /// In de, this message translates to:
  /// **'Konto anlegen'**
  String get userAdd;

  /// No description provided for @userEdit.
  ///
  /// In de, this message translates to:
  /// **'Konto ändern'**
  String get userEdit;

  /// No description provided for @userPasswordHint.
  ///
  /// In de, this message translates to:
  /// **'Leer lassen, um es nicht zu ändern'**
  String get userPasswordHint;

  /// No description provided for @userMayChangePassword.
  ///
  /// In de, this message translates to:
  /// **'Darf das eigene Passwort ändern'**
  String get userMayChangePassword;

  /// No description provided for @userDeleteConfirm.
  ///
  /// In de, this message translates to:
  /// **'Konto „{name}“ entfernen?'**
  String userDeleteConfirm(String name);

  /// No description provided for @userDeleteHint.
  ///
  /// In de, this message translates to:
  /// **'Stand, Merkliste und Einstellungen dieses Kontos gehen verloren.'**
  String get userDeleteHint;

  /// No description provided for @tasksIntro.
  ///
  /// In de, this message translates to:
  /// **'Arbeiten, die der Server im Hintergrund erledigt.'**
  String get tasksIntro;

  /// No description provided for @taskNever.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht gelaufen'**
  String get taskNever;

  /// No description provided for @taskCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get taskCancel;

  /// No description provided for @taskStopping.
  ///
  /// In de, this message translates to:
  /// **'Wird abgebrochen …'**
  String get taskStopping;

  /// No description provided for @logTaskCancelled.
  ///
  /// In de, this message translates to:
  /// **'„{task}“ von Hand abgebrochen'**
  String logTaskCancelled(String task);

  /// No description provided for @taskRunning.
  ///
  /// In de, this message translates to:
  /// **'Läuft: {done} von {total}'**
  String taskRunning(int done, int total);

  /// No description provided for @taskCurrent.
  ///
  /// In de, this message translates to:
  /// **'gerade: {current}'**
  String taskCurrent(String current);

  /// No description provided for @taskSkipped.
  ///
  /// In de, this message translates to:
  /// **'{count} ausgelassen'**
  String taskSkipped(int count);

  /// No description provided for @taskWaiting.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf {source}, geht um {time} weiter'**
  String taskWaiting(String source, String time);

  /// No description provided for @taskRunningBadge.
  ///
  /// In de, this message translates to:
  /// **'Läuft'**
  String get taskRunningBadge;

  /// No description provided for @taskPausedBadge.
  ///
  /// In de, this message translates to:
  /// **'Pausiert'**
  String get taskPausedBadge;

  /// No description provided for @taskRunAgain.
  ///
  /// In de, this message translates to:
  /// **'Erneut starten'**
  String get taskRunAgain;

  /// No description provided for @tasksRunningCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 läuft} other{{count} laufen}}'**
  String tasksRunningCount(int count);

  /// No description provided for @tasksPausedCount.
  ///
  /// In de, this message translates to:
  /// **'{count} pausiert'**
  String tasksPausedCount(int count);

  /// No description provided for @tasksFailedCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Fehler} other{{count} Fehler}}'**
  String tasksFailedCount(int count);

  /// No description provided for @logTaskPaused.
  ///
  /// In de, this message translates to:
  /// **'„{task}“ pausiert: Tageslimit von OMDb erreicht, geht in der nächsten Nacht weiter'**
  String logTaskPaused(String task);

  /// No description provided for @logFileTooSlow.
  ///
  /// In de, this message translates to:
  /// **'Übersprungen, ffmpeg brauchte zu lange: {path}'**
  String logFileTooSlow(String path);

  /// No description provided for @taskProgress.
  ///
  /// In de, this message translates to:
  /// **'{done} von {total}'**
  String taskProgress(int done, int total);

  /// No description provided for @taskDone.
  ///
  /// In de, this message translates to:
  /// **'{skipped, plural, =0{Fertig: {done} erledigt} other{Fertig: {done} erledigt, {skipped} übersprungen}}'**
  String taskDone(int done, int skipped);

  /// No description provided for @taskRatings.
  ///
  /// In de, this message translates to:
  /// **'Bewertungen aktualisieren'**
  String get taskRatings;

  /// No description provided for @taskRatingsInfo.
  ///
  /// In de, this message translates to:
  /// **'Holt für alle Titel mit Nummer die Bewertungen neu: TMDB, dazu über OMDb die von IMDb, Rotten Tomatoes und Metacritic. Titel ohne diese Werte kommen zuerst. Der kostenlose Schlüssel von OMDb reicht für 1.000 Anfragen am Tag. Am Limit hält die Aufgabe an und macht jede Nacht von selbst weiter, bis alle Titel durch sind.'**
  String get taskRatingsInfo;

  /// No description provided for @taskRatingsPaused.
  ///
  /// In de, this message translates to:
  /// **'Tageslimit von OMDb erreicht: {done} von {total}. Weiter in der nächsten Nacht.'**
  String taskRatingsPaused(int done, int total);

  /// No description provided for @taskYears.
  ///
  /// In de, this message translates to:
  /// **'Jahre abgleichen'**
  String get taskYears;

  /// No description provided for @taskYearsInfo.
  ///
  /// In de, this message translates to:
  /// **'Holt für alle abgeglichenen Titel das Jahr bei der Quelle. Das Jahr aus dem Ordnernamen stimmt oft nicht; der Abgleich übernimmt es seitdem immer. Läuft nach dem Update einmal von selbst; von Hand gestartet sieht sie alle Titel neu nach. Ein gesperrtes Jahr bleibt.'**
  String get taskYearsInfo;

  /// No description provided for @tasksHelpers.
  ///
  /// In de, this message translates to:
  /// **'Helfer'**
  String get tasksHelpers;

  /// No description provided for @tasksHelpersIntro.
  ///
  /// In de, this message translates to:
  /// **'Einmalige Korrekturen; sie verschwinden in einer späteren Version wieder.'**
  String get tasksHelpersIntro;

  /// No description provided for @logTitle.
  ///
  /// In de, this message translates to:
  /// **'Protokoll'**
  String get logTitle;

  /// No description provided for @logEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Einträge.'**
  String get logEmpty;

  /// No description provided for @logMore.
  ///
  /// In de, this message translates to:
  /// **'Ältere laden'**
  String get logMore;

  /// No description provided for @logTaskStarted.
  ///
  /// In de, this message translates to:
  /// **'„{task}“ gestartet'**
  String logTaskStarted(String task);

  /// No description provided for @logTaskFailed.
  ///
  /// In de, this message translates to:
  /// **'„{task}“ abgebrochen: {reason}'**
  String logTaskFailed(String task, String reason);

  /// No description provided for @logFileNotDeleted.
  ///
  /// In de, this message translates to:
  /// **'Nicht gelöscht: {path} · {reason}'**
  String logFileNotDeleted(String path, String reason);

  /// No description provided for @taskRefresh.
  ///
  /// In de, this message translates to:
  /// **'Alles neu laden'**
  String get taskRefresh;

  /// No description provided for @taskRefreshInfo.
  ///
  /// In de, this message translates to:
  /// **'Gleicht alle abgeglichenen Titel einmal voll neu ab: Titel, Jahr, Texte, Bilder, Besetzung, Bewertungen und Folgen kommen frisch von der Quelle. Überschreibt auch gesperrte Felder; die Schlösser bleiben danach bestehen.'**
  String get taskRefreshInfo;

  /// No description provided for @taskRefreshConfirm.
  ///
  /// In de, this message translates to:
  /// **'Alles neu laden?'**
  String get taskRefreshConfirm;

  /// No description provided for @taskRefreshConfirmText.
  ///
  /// In de, this message translates to:
  /// **'Alle abgeglichenen Titel bekommen Titel, Texte und Bilder neu von der Quelle, auch gesperrte Felder. Eigene Änderungen gehen dabei verloren. Die Aufgabe dauert bei großen Sammlungen eine Weile.'**
  String get taskRefreshConfirmText;

  /// No description provided for @taskRefreshStart.
  ///
  /// In de, this message translates to:
  /// **'Neu laden'**
  String get taskRefreshStart;

  /// No description provided for @backupIntro.
  ///
  /// In de, this message translates to:
  /// **'Kopien der Datenbank im Ordner „backups“ neben der Datenbank. Jeden Tag entsteht eine von selbst, die letzten zehn bleiben.'**
  String get backupIntro;

  /// No description provided for @backupNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt sichern'**
  String get backupNow;

  /// No description provided for @backupNone.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Sicherung.'**
  String get backupNone;

  /// No description provided for @backupRestoreHint.
  ///
  /// In de, this message translates to:
  /// **'Zurückspielen startet den Server neu; Docker muss ihn wieder starten (restart: unless-stopped in der Compose-Datei). Die Sicherung enthält auch die Schlüssel der Metadaten-Quellen.'**
  String get backupRestoreHint;

  /// No description provided for @err_no_key.
  ///
  /// In de, this message translates to:
  /// **'Für diese Quelle ist kein Schlüssel eingetragen.'**
  String get err_no_key;

  /// No description provided for @err_invalid_key.
  ///
  /// In de, this message translates to:
  /// **'Die Quelle lehnt den Schlüssel ab.'**
  String get err_invalid_key;

  /// No description provided for @err_rate_limited.
  ///
  /// In de, this message translates to:
  /// **'Die Quelle nimmt gerade keine Anfragen mehr an: Limit erreicht. Später noch einmal.'**
  String get err_rate_limited;

  /// No description provided for @err_rate_limited_at.
  ///
  /// In de, this message translates to:
  /// **'{source} nimmt gerade keine Anfragen mehr an: Limit erreicht. Später noch einmal.'**
  String err_rate_limited_at(String source);

  /// No description provided for @err_source_unreachable.
  ///
  /// In de, this message translates to:
  /// **'Die Quelle antwortet nicht.'**
  String get err_source_unreachable;

  /// No description provided for @err_invalid_value.
  ///
  /// In de, this message translates to:
  /// **'Ein Wert passt nicht.'**
  String get err_invalid_value;

  /// No description provided for @err_invalid_field.
  ///
  /// In de, this message translates to:
  /// **'Dieses Feld gibt es nicht.'**
  String get err_invalid_field;

  /// No description provided for @err_invalid_query.
  ///
  /// In de, this message translates to:
  /// **'Der Suchtext ist zu lang.'**
  String get err_invalid_query;

  /// No description provided for @err_task_running.
  ///
  /// In de, this message translates to:
  /// **'Diese Aufgabe läuft schon.'**
  String get err_task_running;

  /// No description provided for @err_cancelled.
  ///
  /// In de, this message translates to:
  /// **'Von Hand abgebrochen.'**
  String get err_cancelled;

  /// No description provided for @err_not_running.
  ///
  /// In de, this message translates to:
  /// **'Diese Aufgabe läuft gerade nicht.'**
  String get err_not_running;

  /// No description provided for @err_not_cancellable.
  ///
  /// In de, this message translates to:
  /// **'Diese Aufgabe lässt sich nicht abbrechen, sie ändert Dateien und Datenbank in einem Zug.'**
  String get err_not_cancellable;

  /// No description provided for @err_wrong_password.
  ///
  /// In de, this message translates to:
  /// **'Das aktuelle Passwort stimmt nicht.'**
  String get err_wrong_password;

  /// No description provided for @err_password_change_disabled.
  ///
  /// In de, this message translates to:
  /// **'Für dieses Konto ist das Ändern des Passworts abgeschaltet.'**
  String get err_password_change_disabled;

  /// No description provided for @err_cannot_demote_self.
  ///
  /// In de, this message translates to:
  /// **'Du kannst dir die Verwalter-Rolle nicht selbst nehmen.'**
  String get err_cannot_demote_self;

  /// No description provided for @err_cannot_delete_self.
  ///
  /// In de, this message translates to:
  /// **'Das eigene Konto lässt sich nicht entfernen.'**
  String get err_cannot_delete_self;

  /// No description provided for @err_user_not_found.
  ///
  /// In de, this message translates to:
  /// **'Dieses Konto gibt es nicht mehr.'**
  String get err_user_not_found;

  /// No description provided for @playerConverted.
  ///
  /// In de, this message translates to:
  /// **'Umgewandelt'**
  String get playerConverted;

  /// No description provided for @playerRepacked.
  ///
  /// In de, this message translates to:
  /// **'Umgepackt'**
  String get playerRepacked;

  /// No description provided for @playerAudioConverted.
  ///
  /// In de, this message translates to:
  /// **'Ton umgewandelt'**
  String get playerAudioConverted;

  /// No description provided for @playerQuality.
  ///
  /// In de, this message translates to:
  /// **'Qualität'**
  String get playerQuality;

  /// No description provided for @playerQualityOriginal.
  ///
  /// In de, this message translates to:
  /// **'Original'**
  String get playerQualityOriginal;

  /// No description provided for @playerNoAudio.
  ///
  /// In de, this message translates to:
  /// **'Diese Tonspur kann der Browser nicht abspielen, und der Server kann sie nicht umwandeln.'**
  String get playerNoAudio;

  /// No description provided for @fullscreen.
  ///
  /// In de, this message translates to:
  /// **'Vollbild'**
  String get fullscreen;

  /// No description provided for @personPlaysHere.
  ///
  /// In de, this message translates to:
  /// **'spielt hier {role}'**
  String personPlaysHere(String role);

  /// No description provided for @personAs.
  ///
  /// In de, this message translates to:
  /// **'als {role}'**
  String personAs(String role);

  /// No description provided for @personNothingElse.
  ///
  /// In de, this message translates to:
  /// **'Kommt in deiner Bibliothek sonst nicht vor.'**
  String get personNothingElse;

  /// No description provided for @languageGerman.
  ///
  /// In de, this message translates to:
  /// **'Deutsch'**
  String get languageGerman;

  /// No description provided for @languageEnglish.
  ///
  /// In de, this message translates to:
  /// **'Englisch'**
  String get languageEnglish;

  /// No description provided for @picturesTitle.
  ///
  /// In de, this message translates to:
  /// **'Bilder auswählen'**
  String get picturesTitle;

  /// No description provided for @picturesAll.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get picturesAll;

  /// No description provided for @picturesTextless.
  ///
  /// In de, this message translates to:
  /// **'Ohne Schrift'**
  String get picturesTextless;

  /// No description provided for @picturesOwn.
  ///
  /// In de, this message translates to:
  /// **'Eigenes Bild hochladen'**
  String get picturesOwn;

  /// No description provided for @picturesOwnFormats.
  ///
  /// In de, this message translates to:
  /// **'JPG, PNG oder WebP'**
  String get picturesOwnFormats;

  /// No description provided for @picturesCurrent.
  ///
  /// In de, this message translates to:
  /// **'Aktuell'**
  String get picturesCurrent;

  /// No description provided for @picturesYourChoice.
  ///
  /// In de, this message translates to:
  /// **'Deine Auswahl'**
  String get picturesYourChoice;

  /// No description provided for @picturesPickOne.
  ///
  /// In de, this message translates to:
  /// **'Wähle links ein Bild.'**
  String get picturesPickOne;

  /// No description provided for @picturesLockNote.
  ///
  /// In de, this message translates to:
  /// **'Das Bild wird gesperrt. Der nächste Abgleich lässt es stehen.'**
  String get picturesLockNote;

  /// No description provided for @picturesApply.
  ///
  /// In de, this message translates to:
  /// **'Cover übernehmen'**
  String get picturesApply;

  /// No description provided for @picturesApplyBackdrop.
  ///
  /// In de, this message translates to:
  /// **'Hintergrundbild übernehmen'**
  String get picturesApplyBackdrop;

  /// No description provided for @picturesNone.
  ///
  /// In de, this message translates to:
  /// **'Die Quellen haben dazu keine Bilder. Ein Abgleich mit TMDB oder TheTVDB trägt die Nummer des Titels ein.'**
  String get picturesNone;

  /// No description provided for @err_image_not_loaded.
  ///
  /// In de, this message translates to:
  /// **'Das Bild ließ sich nicht laden.'**
  String get err_image_not_loaded;

  /// No description provided for @err_not_an_image.
  ///
  /// In de, this message translates to:
  /// **'Das ist kein Bild in JPG, PNG oder WebP.'**
  String get err_not_an_image;

  /// No description provided for @picturesSources.
  ///
  /// In de, this message translates to:
  /// **'Quellen: TMDB, TheTVDB, fanart.tv'**
  String get picturesSources;

  /// No description provided for @picturesSize.
  ///
  /// In de, this message translates to:
  /// **'Größe'**
  String get picturesSize;

  /// No description provided for @picturesSource.
  ///
  /// In de, this message translates to:
  /// **'Quelle'**
  String get picturesSource;

  /// No description provided for @picturesLanguage.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get picturesLanguage;

  /// No description provided for @personMovies.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Film} other{{n} Filmen}}'**
  String personMovies(int n);

  /// No description provided for @personShows.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Serie} other{{n} Serien}}'**
  String personShows(int n);

  /// No description provided for @personAlbums.
  ///
  /// In de, this message translates to:
  /// **'{n, plural, =1{1 Album} other{{n} Alben}}'**
  String personAlbums(int n);

  /// No description provided for @personWithYou.
  ///
  /// In de, this message translates to:
  /// **'bei dir in {text}'**
  String personWithYou(String text);

  /// No description provided for @listAnd.
  ///
  /// In de, this message translates to:
  /// **'und'**
  String get listAnd;

  /// No description provided for @seasonsHeading.
  ///
  /// In de, this message translates to:
  /// **'Staffeln'**
  String get seasonsHeading;

  /// No description provided for @seasonEpisodes.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Folge} other{{count} Folgen}}'**
  String seasonEpisodes(int count);

  /// No description provided for @seasonAllSeen.
  ///
  /// In de, this message translates to:
  /// **'gesehen'**
  String get seasonAllSeen;

  /// No description provided for @seasonSomeSeen.
  ///
  /// In de, this message translates to:
  /// **'{seen} gesehen'**
  String seasonSomeSeen(int seen);

  /// No description provided for @extrasVideos.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Video} other{{count} Videos}}'**
  String extrasVideos(int count);

  /// No description provided for @picturesFor.
  ///
  /// In de, this message translates to:
  /// **'Für'**
  String get picturesFor;

  /// No description provided for @picturesBeside.
  ///
  /// In de, this message translates to:
  /// **'neben der Datei · {file}'**
  String picturesBeside(String file);

  /// No description provided for @musicRepeat.
  ///
  /// In de, this message translates to:
  /// **'Wiederholen'**
  String get musicRepeat;

  /// No description provided for @musicCast.
  ///
  /// In de, this message translates to:
  /// **'Übertragen'**
  String get musicCast;

  /// No description provided for @picturesDone.
  ///
  /// In de, this message translates to:
  /// **'Fertig'**
  String get picturesDone;

  /// No description provided for @playerConvertStopped.
  ///
  /// In de, this message translates to:
  /// **'Der Server hat die Umwandlung abgebrochen. Wähle bei Qualität „Original“ oder versuche es noch einmal.'**
  String get playerConvertStopped;

  /// No description provided for @playerQualityDirect.
  ///
  /// In de, this message translates to:
  /// **'direkt abgespielt'**
  String get playerQualityDirect;

  /// No description provided for @playerQualityConverted.
  ///
  /// In de, this message translates to:
  /// **'wird vom Server umgewandelt'**
  String get playerQualityConverted;

  /// No description provided for @playerQualityNote.
  ///
  /// In de, this message translates to:
  /// **'Umwandeln braucht Rechenleistung auf dem Server. Die Wahl gilt auf diesem Gerät für alle Titel.'**
  String get playerQualityNote;

  /// No description provided for @playbackQualityHint.
  ///
  /// In de, this message translates to:
  /// **'Wird beim Abspielen vom Server umgewandelt. „Original“ spielt die Datei direkt.'**
  String get playbackQualityHint;

  /// No description provided for @renameMenu.
  ///
  /// In de, this message translates to:
  /// **'Ordner umbenennen'**
  String get renameMenu;

  /// No description provided for @renameTitle.
  ///
  /// In de, this message translates to:
  /// **'Ordner und Dateien umbenennen'**
  String get renameTitle;

  /// No description provided for @renameIntro.
  ///
  /// In de, this message translates to:
  /// **'Nur abgeglichene Titel. Gesehen-Stand, Fortsetzen und Downloads bleiben erhalten.'**
  String get renameIntro;

  /// No description provided for @renamePatternMovies.
  ///
  /// In de, this message translates to:
  /// **'Titel (Jahr)/Titel (Jahr).mkv'**
  String get renamePatternMovies;

  /// No description provided for @renamePatternShows.
  ///
  /// In de, this message translates to:
  /// **'Serie (2005 - 2019)/Staffel 01/S01E02 - Folgentitel.mkv'**
  String get renamePatternShows;

  /// No description provided for @renameRules.
  ///
  /// In de, this message translates to:
  /// **'Im Namen steht nur das Werk und was die Datei von anderen unterscheidet: Fassung (Extended, Director\'s Cut …), Teil einer Folge (a, b), CD oder Disc. Weg fallen Auflösung wie [480p], Nummern wie „(1)“, doppelte Folgennummern und Punkte am Anfang. Mit um ziehen alle Dateien, die CouchOwl nutzt (Video, Untertitel, NFO, Trailer); feste Namen wie poster.jpg und couchowl.json bleiben. „?“ fällt weg, „:“ wird zu „ - “, dazu weg: < > \" / \\ | * und Punkte am Ende. Läuft eine Serie noch: (2005 - ). Was sich nicht eindeutig benennen lässt, bleibt und steht in der Liste.'**
  String get renameRules;

  /// No description provided for @renamePatternVersions.
  ///
  /// In de, this message translates to:
  /// **'Titel (Jahr)/Titel (Jahr) - Extended.mkv'**
  String get renamePatternVersions;

  /// No description provided for @renamePatternParts.
  ///
  /// In de, this message translates to:
  /// **'Staffel 01/S01E01a - Titel des Teils.mkv'**
  String get renamePatternParts;

  /// No description provided for @renameFlat.
  ///
  /// In de, this message translates to:
  /// **'Sammelordner auflösen'**
  String get renameFlat;

  /// No description provided for @renameFlatOn.
  ///
  /// In de, this message translates to:
  /// **'Filme aus Ordnern wie „Der Herr der Ringe Sammlung“ kommen direkt in die Bibliothek. Ein Sammelordner wird nur gelöscht, wenn danach nichts mehr darin liegt.'**
  String get renameFlatOn;

  /// No description provided for @renameFlatOff.
  ///
  /// In de, this message translates to:
  /// **'Aus: Sammelordner bleiben, nur die Titel darin werden umbenannt. Lose Filme in einem Sammelordner bekommen darin einen eigenen Ordner.'**
  String get renameFlatOff;

  /// No description provided for @renameCollectionsCount.
  ///
  /// In de, this message translates to:
  /// **'{count} Sammelordner'**
  String renameCollectionsCount(int count);

  /// No description provided for @renameEmptied.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Sammelordner wird leer} other{{count} Sammelordner werden leer}}'**
  String renameEmptied(int count);

  /// No description provided for @renameFilterCollections.
  ///
  /// In de, this message translates to:
  /// **'Sammelordner'**
  String get renameFilterCollections;

  /// No description provided for @renameMerged.
  ///
  /// In de, this message translates to:
  /// **'aus {count} Titeln wird einer mit {count} Fassungen'**
  String renameMerged(int count);

  /// No description provided for @renameLeaves.
  ///
  /// In de, this message translates to:
  /// **'verlässt „{parent}“'**
  String renameLeaves(String parent);

  /// No description provided for @renameLoose.
  ///
  /// In de, this message translates to:
  /// **'bekommt einen eigenen Ordner'**
  String get renameLoose;

  /// No description provided for @renameInto.
  ///
  /// In de, this message translates to:
  /// **'kommt als Fassung zu „{folder}“'**
  String renameInto(String folder);

  /// No description provided for @renameCollectionsTitle.
  ///
  /// In de, this message translates to:
  /// **'SAMMELORDNER ({count})'**
  String renameCollectionsTitle(int count);

  /// No description provided for @renameCollectionGone.
  ///
  /// In de, this message translates to:
  /// **'Wird gelöscht'**
  String get renameCollectionGone;

  /// No description provided for @renameCollectionGoneText.
  ///
  /// In de, this message translates to:
  /// **'{path}: danach leer'**
  String renameCollectionGoneText(String path);

  /// No description provided for @renameCollectionKept.
  ///
  /// In de, this message translates to:
  /// **'Bleibt'**
  String get renameCollectionKept;

  /// No description provided for @renameCollectionLeft.
  ///
  /// In de, this message translates to:
  /// **'{path}: darin bleibt {names}'**
  String renameCollectionLeft(String path, String names);

  /// No description provided for @renameAndMore.
  ///
  /// In de, this message translates to:
  /// **'und {count} weitere'**
  String renameAndMore(int count);

  /// No description provided for @renameCollectionHeld.
  ///
  /// In de, this message translates to:
  /// **'{path}: bleibt, weil „{name}“ sonst allein darin läge. Das Einlesen hielte den Ordner dann für den Ordner dieses Films.'**
  String renameCollectionHeld(String path, String name);

  /// No description provided for @renameReasonDuplicate.
  ///
  /// In de, this message translates to:
  /// **'Doppelt abgeglichen'**
  String get renameReasonDuplicate;

  /// No description provided for @renameDuplicate.
  ///
  /// In de, this message translates to:
  /// **'„{path}“ und „{other}“ sind beide auf „{title}“ abgeglichen'**
  String renameDuplicate(String title, String path, String other);

  /// No description provided for @renameReasonEpisodeKept.
  ///
  /// In de, this message translates to:
  /// **'Folge bleibt'**
  String get renameReasonEpisodeKept;

  /// No description provided for @renameEpisodeKept.
  ///
  /// In de, this message translates to:
  /// **'{title}: {file} behält seinen Namen, der neue wäre schon belegt. Der Rest der Serie wird umbenannt.'**
  String renameEpisodeKept(String title, String file);

  /// No description provided for @renameConfirmCollections.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Sammelordner wird aufgelöst} other{{count} Sammelordner werden aufgelöst}}, {gone} davon danach gelöscht, weil leer'**
  String renameConfirmCollections(int count, int gone);

  /// No description provided for @renameConfirmMerged.
  ///
  /// In de, this message translates to:
  /// **'{works, plural, =1{1 Film mit mehreren Fassungen wird} other{{works} Filme mit mehreren Fassungen werden}} zusammengelegt (aus {titles} Titeln werden {works})'**
  String renameConfirmMerged(int works, int titles);

  /// No description provided for @renameConfirmFolders.
  ///
  /// In de, this message translates to:
  /// **'Beim Zurücknehmen entstehen gelöschte leere Ordner wieder, und zusammengelegte Fassungen werden wieder eigene Titel.'**
  String get renameConfirmFolders;

  /// No description provided for @renameSummary.
  ///
  /// In de, this message translates to:
  /// **'{titles} Titel zu ändern · {files, plural, =1{1 Datei} other{{files} Dateien}}'**
  String renameSummary(int titles, int files);

  /// No description provided for @renameSkippedCount.
  ///
  /// In de, this message translates to:
  /// **'{count} übersprungen'**
  String renameSkippedCount(int count);

  /// No description provided for @renameFilterChanges.
  ///
  /// In de, this message translates to:
  /// **'Nur Änderungen'**
  String get renameFilterChanges;

  /// No description provided for @renameFilterMovies.
  ///
  /// In de, this message translates to:
  /// **'Filme'**
  String get renameFilterMovies;

  /// No description provided for @renameFilterShows.
  ///
  /// In de, this message translates to:
  /// **'Serien'**
  String get renameFilterShows;

  /// No description provided for @renameFilterSkipped.
  ///
  /// In de, this message translates to:
  /// **'Übersprungen'**
  String get renameFilterSkipped;

  /// No description provided for @renameSearch.
  ///
  /// In de, this message translates to:
  /// **'Neu suchen'**
  String get renameSearch;

  /// No description provided for @renameLog.
  ///
  /// In de, this message translates to:
  /// **'Protokoll'**
  String get renameLog;

  /// No description provided for @renameSearching.
  ///
  /// In de, this message translates to:
  /// **'Sieht die Ordner an …'**
  String get renameSearching;

  /// No description provided for @renameSearchingState.
  ///
  /// In de, this message translates to:
  /// **'Sieht die Ordner an: {done} von {total}'**
  String renameSearchingState(int done, int total);

  /// No description provided for @renameNothing.
  ///
  /// In de, this message translates to:
  /// **'Alle abgeglichenen Titel heißen schon richtig.'**
  String get renameNothing;

  /// No description provided for @renameNoPlan.
  ///
  /// In de, this message translates to:
  /// **'Nach einem Lauf braucht es eine neue Vorschau.'**
  String get renameNoPlan;

  /// No description provided for @renameFormerly.
  ///
  /// In de, this message translates to:
  /// **'bisher: {old}'**
  String renameFormerly(String old);

  /// No description provided for @renameCollectionStays.
  ///
  /// In de, this message translates to:
  /// **'Sammelordner bleibt'**
  String get renameCollectionStays;

  /// No description provided for @renameIn.
  ///
  /// In de, this message translates to:
  /// **'in {parent}'**
  String renameIn(String parent);

  /// No description provided for @renameTagMovie.
  ///
  /// In de, this message translates to:
  /// **'Film · {count, plural, =1{1 Datei} other{{count} Dateien}}'**
  String renameTagMovie(int count);

  /// No description provided for @renameTagShow.
  ///
  /// In de, this message translates to:
  /// **'Serie · {count, plural, =1{1 Datei} other{{count} Dateien}}'**
  String renameTagShow(int count);

  /// No description provided for @renameExpand.
  ///
  /// In de, this message translates to:
  /// **'Aufklappen'**
  String get renameExpand;

  /// No description provided for @renameCollapse.
  ///
  /// In de, this message translates to:
  /// **'Zuklappen'**
  String get renameCollapse;

  /// No description provided for @renameCheck.
  ///
  /// In de, this message translates to:
  /// **'{title} umbenennen'**
  String renameCheck(String title);

  /// No description provided for @renameStay.
  ///
  /// In de, this message translates to:
  /// **'Bleiben: {names}'**
  String renameStay(String names);

  /// No description provided for @renameMore.
  ///
  /// In de, this message translates to:
  /// **'Weitere {count} anzeigen'**
  String renameMore(int count);

  /// No description provided for @renameSkippedTitle.
  ///
  /// In de, this message translates to:
  /// **'ÜBERSPRUNGEN ({count})'**
  String renameSkippedTitle(int count);

  /// No description provided for @renameReasonSameName.
  ///
  /// In de, this message translates to:
  /// **'Gleicher Name'**
  String get renameReasonSameName;

  /// No description provided for @renameSameName.
  ///
  /// In de, this message translates to:
  /// **'{title}: {path} gibt es schon, oder zwei Titel würden so heißen'**
  String renameSameName(String title, String path);

  /// No description provided for @renameReasonPlaying.
  ///
  /// In de, this message translates to:
  /// **'Läuft gerade'**
  String get renameReasonPlaying;

  /// No description provided for @renamePlaying.
  ///
  /// In de, this message translates to:
  /// **'{title} wird abgespielt'**
  String renamePlaying(String title);

  /// No description provided for @renameReasonNoYear.
  ///
  /// In de, this message translates to:
  /// **'Jahr fehlt'**
  String get renameReasonNoYear;

  /// No description provided for @renameNoYear.
  ///
  /// In de, this message translates to:
  /// **'{title} hat kein Jahr'**
  String renameNoYear(String title);

  /// No description provided for @renameReasonNoEnd.
  ///
  /// In de, this message translates to:
  /// **'Ende unbekannt'**
  String get renameReasonNoEnd;

  /// No description provided for @renameNoEnd.
  ///
  /// In de, this message translates to:
  /// **'{title}: Die Quelle nennt nicht, ob die Serie noch läuft'**
  String renameNoEnd(String title);

  /// No description provided for @renameReasonStale.
  ///
  /// In de, this message translates to:
  /// **'Erst neu einlesen'**
  String get renameReasonStale;

  /// No description provided for @renameStale.
  ///
  /// In de, this message translates to:
  /// **'{path}: Die Dateien haben sich seit dem Einlesen geändert'**
  String renameStale(String path);

  /// No description provided for @renameReasonBadName.
  ///
  /// In de, this message translates to:
  /// **'Name nicht möglich'**
  String get renameReasonBadName;

  /// No description provided for @renameBadName.
  ///
  /// In de, this message translates to:
  /// **'{title}: Das Einlesen übergeht Namen, die mit . @ oder # beginnen'**
  String renameBadName(String title);

  /// No description provided for @renameReasonUnmatched.
  ///
  /// In de, this message translates to:
  /// **'Nicht abgeglichen'**
  String get renameReasonUnmatched;

  /// No description provided for @renameUnmatched.
  ///
  /// In de, this message translates to:
  /// **'{count} Titel, siehe'**
  String renameUnmatched(int count);

  /// No description provided for @renameChecked.
  ///
  /// In de, this message translates to:
  /// **'{checked} von {total} angehakt'**
  String renameChecked(int checked, int total);

  /// No description provided for @renameStart.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen …'**
  String get renameStart;

  /// No description provided for @renameStep2.
  ///
  /// In de, this message translates to:
  /// **'SCHRITT 2 VON 2'**
  String get renameStep2;

  /// No description provided for @renameConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'{count} Titel wirklich umbenennen?'**
  String renameConfirmTitle(int count);

  /// No description provided for @renameConfirmCounts.
  ///
  /// In de, this message translates to:
  /// **'{files, plural, =1{1 Datei} other{{files} Dateien}} und {folders, plural, =1{1 Ordner} other{{folders} Ordner}} in {libraries}'**
  String renameConfirmCounts(int files, int folders, String libraries);

  /// No description provided for @renameConfirmSkipped.
  ///
  /// In de, this message translates to:
  /// **'{count} Titel werden übersprungen'**
  String renameConfirmSkipped(int count);

  /// No description provided for @renameConfirmLog.
  ///
  /// In de, this message translates to:
  /// **'Das Protokoll hält fest, was umbenannt wurde. Unter „Protokoll“ lässt sich der ganze Lauf zurücknehmen.'**
  String get renameConfirmLog;

  /// No description provided for @renameConfirmOthers.
  ///
  /// In de, this message translates to:
  /// **'Andere Programme, die auf dieselben Ordner zeigen, finden die Dateien danach unter neuem Namen.'**
  String get renameConfirmOthers;

  /// No description provided for @renameConfirmGo.
  ///
  /// In de, this message translates to:
  /// **'{count} Titel umbenennen'**
  String renameConfirmGo(int count);

  /// No description provided for @renameLogIntro.
  ///
  /// In de, this message translates to:
  /// **'Die letzten 10 Läufe. „Zurücknehmen“ gibt allen Ordnern und Dateien eines Laufs ihre alten Namen zurück.'**
  String get renameLogIntro;

  /// No description provided for @renameBack.
  ///
  /// In de, this message translates to:
  /// **'Zur Vorschau'**
  String get renameBack;

  /// No description provided for @renameRunning.
  ///
  /// In de, this message translates to:
  /// **'Läuft gerade'**
  String get renameRunning;

  /// No description provided for @renameRunningState.
  ///
  /// In de, this message translates to:
  /// **'{done} von {total} Titeln'**
  String renameRunningState(int done, int total);

  /// No description provided for @renameRunningHint.
  ///
  /// In de, this message translates to:
  /// **'Steht auch unter „Laufende Aufgaben“. Bricht der Lauf ab, bleibt das Protokoll bis dorthin und lässt sich zurücknehmen.'**
  String get renameRunningHint;

  /// No description provided for @renameRunLine.
  ///
  /// In de, this message translates to:
  /// **'{user} · {titles} Titel, {files, plural, =1{1 Datei} other{{files} Dateien}}'**
  String renameRunLine(int titles, int files, String user);

  /// No description provided for @renameUndo.
  ///
  /// In de, this message translates to:
  /// **'Zurücknehmen …'**
  String get renameUndo;

  /// No description provided for @renameUndone.
  ///
  /// In de, this message translates to:
  /// **'Zurückgenommen'**
  String get renameUndone;

  /// No description provided for @renameAborted.
  ///
  /// In de, this message translates to:
  /// **'Abgebrochen'**
  String get renameAborted;

  /// No description provided for @renameMoreEntries.
  ///
  /// In de, this message translates to:
  /// **'… {count, plural, =1{1 weiterer Eintrag} other{{count} weitere Einträge}}'**
  String renameMoreEntries(int count);

  /// No description provided for @renameDownload.
  ///
  /// In de, this message translates to:
  /// **'Als Textdatei laden'**
  String get renameDownload;

  /// No description provided for @renameSaved.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert: {path}'**
  String renameSaved(String path);

  /// No description provided for @renameLogNote.
  ///
  /// In de, this message translates to:
  /// **'Zurücknehmen prüft vorher jeden Eintrag: Wurde ein Ordner seitdem verschoben, umbenannt oder gelöscht, oder ist der alte Name wieder belegt, wird er übersprungen und gemeldet. Ältere Läufe als die letzten 10 fallen weg.'**
  String get renameLogNote;

  /// No description provided for @renameNoRuns.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Lauf.'**
  String get renameNoRuns;

  /// No description provided for @renameUndoConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'{count} Titel zurücknehmen?'**
  String renameUndoConfirmTitle(int count);

  /// No description provided for @renameUndoConfirmText.
  ///
  /// In de, this message translates to:
  /// **'Alle Ordner und Dateien dieses Laufs bekommen ihre alten Namen zurück. Was sich seitdem geändert hat, bleibt und wird gemeldet.'**
  String get renameUndoConfirmText;

  /// No description provided for @renameUndoGo.
  ///
  /// In de, this message translates to:
  /// **'Zurücknehmen'**
  String get renameUndoGo;

  /// No description provided for @renameUndoReport.
  ///
  /// In de, this message translates to:
  /// **'{count} Titel zurückgenommen.'**
  String renameUndoReport(int count);

  /// No description provided for @renameUndoSkipped.
  ///
  /// In de, this message translates to:
  /// **'{count} Titel ließen sich nicht zurücknehmen (verschoben, gelöscht, oder der alte Name ist belegt):'**
  String renameUndoSkipped(int count);

  /// No description provided for @taskRename.
  ///
  /// In de, this message translates to:
  /// **'Ordner und Dateien umbenennen'**
  String get taskRename;

  /// No description provided for @taskRenameInfo.
  ///
  /// In de, this message translates to:
  /// **'Läuft, wenn du unter „Ordner umbenennen“ einen Lauf startest oder zurücknimmst. Starten lässt sie sich nur dort, nach Vorschau und Bestätigung.'**
  String get taskRenameInfo;

  /// No description provided for @taskCleanup.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek aufräumen'**
  String get taskCleanup;

  /// No description provided for @taskCleanupInfo.
  ///
  /// In de, this message translates to:
  /// **'Löscht die Dateien, die du auf der Seite „Bibliothek aufräumen“ angehakt hast. Startet nur dort.'**
  String get taskCleanupInfo;

  /// No description provided for @taskRenameState.
  ///
  /// In de, this message translates to:
  /// **'{done} von {total} · {current}'**
  String taskRenameState(int done, int total, String current);

  /// No description provided for @err_plan_outdated.
  ///
  /// In de, this message translates to:
  /// **'Die Vorschau ist veraltet. Bitte neu suchen.'**
  String get err_plan_outdated;
}

class _LDelegate extends LocalizationsDelegate<L> {
  const _LDelegate();

  @override
  Future<L> load(Locale locale) {
    return SynchronousFuture<L>(lookupL(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_LDelegate old) => false;
}

L lookupL(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return LDe();
    case 'en':
      return LEn();
  }

  throw FlutterError(
    'L.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
