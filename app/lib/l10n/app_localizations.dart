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

  /// No description provided for @homeGreeting.
  ///
  /// In de, this message translates to:
  /// **'Hallo {name}'**
  String homeGreeting(String name);

  /// No description provided for @homeEmpty.
  ///
  /// In de, this message translates to:
  /// **'Die Verbindung steht. Filme, Serien und Musik folgen mit den nächsten Stufen.'**
  String get homeEmpty;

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
  /// **'{count} Dateien nicht erkannt'**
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
  /// **'{count} Min.'**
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

  /// No description provided for @titleFiles.
  ///
  /// In de, this message translates to:
  /// **'Dateien'**
  String get titleFiles;

  /// No description provided for @mediaUnknown.
  ///
  /// In de, this message translates to:
  /// **'Technische Daten noch nicht gelesen'**
  String get mediaUnknown;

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

  /// No description provided for @mediaNone.
  ///
  /// In de, this message translates to:
  /// **'keine'**
  String get mediaNone;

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

  /// No description provided for @musicMatching.
  ///
  /// In de, this message translates to:
  /// **'Passend dazu: Musik'**
  String get musicMatching;

  /// No description provided for @musicMatchingSub.
  ///
  /// In de, this message translates to:
  /// **'aus deiner Sammlung'**
  String get musicMatchingSub;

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
  /// **'Abgleich & Schlösser'**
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
  /// **'Bei OLED automatisch schwach'**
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

  /// No description provided for @languageHint.
  ///
  /// In de, this message translates to:
  /// **'Sprache der App auf diesem Gerät'**
  String get languageHint;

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
  /// **'F{number}'**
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

  /// No description provided for @newIn.
  ///
  /// In de, this message translates to:
  /// **'Neu in {kind}'**
  String newIn(String kind);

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

  /// No description provided for @audioAndSubs.
  ///
  /// In de, this message translates to:
  /// **'Ton und Untertitel'**
  String get audioAndSubs;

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
  /// **'S{season} F{episode} weiterschauen'**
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
