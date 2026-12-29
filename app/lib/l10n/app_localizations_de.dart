// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class LDe extends L {
  LDe([String locale = 'de']) : super(locale);

  @override
  String get appearance => 'Darstellung';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get themeOled => 'OLED';

  @override
  String get languageSetting => 'Sprache';

  @override
  String get serverAddress => 'Server-Adresse';

  @override
  String get serverAddressHint =>
      'z. B. 192.168.178.30:7070 oder https://medien.example.org';

  @override
  String get connect => 'Verbinden';

  @override
  String get username => 'Benutzername';

  @override
  String get password => 'Passwort';

  @override
  String get passwordRepeat => 'Passwort wiederholen';

  @override
  String get displayName => 'Anzeigename';

  @override
  String get login => 'Anmelden';

  @override
  String get logout => 'Abmelden';

  @override
  String get loginWelcome => 'Willkommen zurück';

  @override
  String get setupTitle => 'Server einrichten';

  @override
  String get setupIntro =>
      'Lege das erste Konto an. Es wird der Verwalter des Servers.';

  @override
  String get setupCreate => 'Konto anlegen';

  @override
  String get passwordsDiffer => 'Die Passwörter stimmen nicht überein.';

  @override
  String get fieldRequired => 'Bitte ausfüllen';

  @override
  String get changeServer => 'Server wechseln';

  @override
  String appVersion(String version) {
    return 'App $version';
  }

  @override
  String serverVersion(String version) {
    return 'Server $version';
  }

  @override
  String homeGreeting(String name) {
    return 'Hallo $name';
  }

  @override
  String get homeEmpty =>
      'Die Verbindung steht. Filme, Serien und Musik folgen mit den nächsten Stufen.';

  @override
  String get roleAdmin => 'Verwalter';

  @override
  String get roleUser => 'Benutzer';

  @override
  String get errorNetwork =>
      'Server nicht erreichbar. Prüfe die Adresse und deine Verbindung.';

  @override
  String get errorApp =>
      'In der App ist ein unerwarteter Fehler aufgetreten. Bitte versuche es noch einmal.';

  @override
  String get errorAppWeb =>
      'In der App ist ein unerwarteter Fehler aufgetreten. Einzelheiten stehen in der Konsole des Browsers (F12).';

  @override
  String errorGeneric(String code) {
    return 'Etwas ist schiefgelaufen ($code).';
  }

  @override
  String err_wrong_server(String name) {
    return 'Dies ist kein $name.';
  }

  @override
  String get err_invalid_credentials =>
      'Benutzername oder Passwort ist falsch.';

  @override
  String get err_too_many_attempts =>
      'Zu viele Fehlversuche. Bitte warte 15 Minuten.';

  @override
  String get err_unauthorized => 'Bitte melde dich erneut an.';

  @override
  String get err_forbidden => 'Dafür fehlen dir die Rechte.';

  @override
  String get err_already_exists => 'Das gibt es schon.';

  @override
  String get err_already_set_up => 'Der Server ist schon eingerichtet.';

  @override
  String get err_password_too_short =>
      'Das Passwort ist zu kurz (mindestens 8 Zeichen).';

  @override
  String get err_password_too_long => 'Das Passwort ist zu lang.';

  @override
  String get err_invalid_username => 'Ungültiger Benutzername.';

  @override
  String get err_network_not_allowed =>
      'Der Server nimmt nur Anmeldungen aus dem Heimnetz oder per VPN an.';

  @override
  String get err_http_not_local =>
      'Unverschlüsselt (http) verbindet die App nur ins eigene Netz. Für diese Adresse bitte https verwenden.';

  @override
  String get err_invalid_server_url => 'Das ist keine gültige Server-Adresse.';

  @override
  String get err_certificate =>
      'Das Zertifikat des Servers ist ungültig. Die App verbindet deshalb nicht.';

  @override
  String get loginWho => 'Wer schaut heute?';

  @override
  String get loginGo => 'Los';

  @override
  String get loginOtherAccount => 'Anderes Konto';

  @override
  String get loginBackToAccounts => 'Zurück zu den Konten';

  @override
  String loginPasswordFor(String name) {
    return 'Passwort für $name';
  }

  @override
  String get loginSettingsTitle => 'Anmeldeseite';

  @override
  String get loginSettingsIntro =>
      'Konten und Plakatwand erscheinen nur im Heimnetz oder per VPN. Von außen fragt der Server immer nach Benutzername und Passwort.';

  @override
  String get loginShowAccounts => 'Konten zeigen';

  @override
  String get loginShowAccountsHint =>
      'Kacheln mit den Namen aller Konten statt Eingabe des Benutzernamens';

  @override
  String get loginShowWall => 'Plakatwand zeigen';

  @override
  String get loginShowWallHint =>
      'Plakate aus der Bibliothek als Hintergrund, ohne Titel';

  @override
  String get loginWallMaxAge => 'Plakatwand: Titel bis';

  @override
  String get loginWallMaxAgeHint =>
      'Titel ohne bekannte Freigabe erscheinen nur ohne Grenze.';

  @override
  String ageRating(int age) {
    return 'FSK $age';
  }

  @override
  String get ageNoLimit => 'Keine Grenze';

  @override
  String get loginWallMinTitles => 'Plakatwand ab';

  @override
  String get loginWallMinTitlesHint =>
      'Mit weniger passenden Titeln bleibt der Hintergrund schlicht.';

  @override
  String titlesCount(int count) {
    return '$count Titeln';
  }

  @override
  String get back => 'Zurück';

  @override
  String get err_invalid_setting => 'Dieser Wert ist nicht erlaubt.';

  @override
  String get menuLibraries => 'Bibliotheken';

  @override
  String get menuAccount => 'Konto und Einstellungen';

  @override
  String get homeNoLibrariesAdmin =>
      'Noch keine Bibliothek. Lege eine an, damit der Server deine Filme und Serien einliest.';

  @override
  String get homeNoLibrariesUser =>
      'Noch keine Bibliothek. Der Verwalter muss erst eine anlegen.';

  @override
  String get homeLibraryEmpty => 'Hier ist noch nichts eingelesen.';

  @override
  String get libraryAdd => 'Bibliothek anlegen';

  @override
  String get libraryName => 'Name';

  @override
  String get libraryKind => 'Art';

  @override
  String get kindMovies => 'Filme';

  @override
  String get kindShows => 'Serien';

  @override
  String get libraryFolder => 'Ordner';

  @override
  String get libraryNoFolders =>
      'Im Medienordner des Servers liegt kein Ordner. Prüfe die Volumes in der docker-compose.yml.';

  @override
  String get create => 'Anlegen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get remove => 'Entfernen';

  @override
  String get libraryScan => 'Neu einlesen';

  @override
  String libraryDeleteConfirm(String name) {
    return '„$name“ aus dem Server entfernen? Die Dateien auf der Platte bleiben.';
  }

  @override
  String get scanRunning => 'Wird eingelesen …';

  @override
  String get scanNever => 'Noch nicht eingelesen';

  @override
  String scanSummary(int titles, int files) {
    return '$titles Titel, $files Dateien';
  }

  @override
  String scanUnrecognized(int count) {
    return '$count Dateien nicht erkannt';
  }

  @override
  String get scanNoFfprobe =>
      'ffprobe fehlt: Laufzeit, Auflösung und Tonspuren sind unbekannt.';

  @override
  String get scanErrorNotFound =>
      'Ordner nicht gefunden oder nicht lesbar. Es wurde nichts geändert.';

  @override
  String get scanErrorEmpty =>
      'Der Ordner ist leer. Ist das Laufwerk eingehängt? Es wurde nichts geändert.';

  @override
  String get scanErrorOther => 'Das Einlesen ist fehlgeschlagen.';

  @override
  String minutes(int count) {
    return '$count Min.';
  }

  @override
  String seasonNumber(int number) {
    return 'Staffel $number';
  }

  @override
  String get specials => 'Specials';

  @override
  String episodeNumber(int number) {
    return 'Folge $number';
  }

  @override
  String get titleFiles => 'Dateien';

  @override
  String get mediaUnknown => 'Technische Daten noch nicht gelesen';

  @override
  String get mediaAudio => 'Ton';

  @override
  String get mediaSubtitles => 'Untertitel';

  @override
  String get mediaNone => 'keine';

  @override
  String get err_invalid_path => 'Diesen Ordner gibt es im Medienordner nicht.';

  @override
  String get err_invalid_name =>
      'Bitte einen Namen eingeben (höchstens 100 Zeichen).';

  @override
  String get err_scan_running => 'Diese Bibliothek wird gerade eingelesen.';

  @override
  String get err_not_found => 'Das gibt es nicht mehr.';

  @override
  String get navForYou => 'Für dich';

  @override
  String get navMusic => 'Musik';

  @override
  String get navWatchlist => 'Merkliste';

  @override
  String get searchHint => 'Titel, Personen, Songs …';

  @override
  String get todayForYou => 'Heute für dich';

  @override
  String get todaySub => 'aus deinen Filmen und Serien';

  @override
  String get play => 'Abspielen';

  @override
  String get continueWatching => 'Weiterschauen';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get musicMatching => 'Passend dazu: Musik';

  @override
  String get musicMatchingSub => 'aus deiner Sammlung';

  @override
  String get tagNew => 'Neu';

  @override
  String get trailer => 'Trailer';

  @override
  String get tabOverview => 'Übersicht';

  @override
  String get tabCast => 'Besetzung';

  @override
  String get tabChapters => 'Kapitel';

  @override
  String get tabExtras => 'Extras';

  @override
  String similarTo(String title) {
    return 'Ähnlich wie $title';
  }

  @override
  String get playback => 'Wiedergabe';

  @override
  String get playbackVersion => 'Fassung';

  @override
  String get subtitlesOff => 'Aus';

  @override
  String get details => 'Details';

  @override
  String get director => 'Regie';

  @override
  String get studio => 'Studio';

  @override
  String get detailFile => 'Datei';

  @override
  String get sources => 'Quellen';

  @override
  String get comingLater => 'Kommt mit einer späteren Stufe';

  @override
  String hoursMinutes(int hours, int minutes) {
    return '$hours Std. $minutes Min.';
  }

  @override
  String get watchlistAdd => 'Zur Merkliste';

  @override
  String get markSeen => 'Als gesehen markieren';

  @override
  String get editMetadata => 'Metadaten bearbeiten';

  @override
  String get moreInfo => 'Mehr Infos';

  @override
  String get moreActions => 'Mehr Aktionen';

  @override
  String get ratingFromNfo => 'NFO';

  @override
  String get unknownValue => '–';

  @override
  String get settings => 'Einstellungen';

  @override
  String get sectionPersonal => 'Persönlich';

  @override
  String get navAccount => 'Konto';

  @override
  String get navCustomizeHome => 'Startseite anpassen';

  @override
  String get sectionLibrary => 'Bibliothek';

  @override
  String get navMetadataSources => 'Metadaten-Quellen';

  @override
  String get navMatching => 'Abgleich & Schlösser';

  @override
  String get sectionServer => 'Server';

  @override
  String get navUsers => 'Benutzer';

  @override
  String get navTasks => 'Laufende Aufgaben';

  @override
  String get navBackup => 'Sicherung';

  @override
  String get navAbout => 'Über';

  @override
  String get appearanceIntro =>
      'Gilt auf diesem Gerät. Auf allen Geräten gleich: unten einschalten.';

  @override
  String get colorScheme => 'Farbschema';

  @override
  String get schemeSystem => 'Wie das System';

  @override
  String get schemeOled => 'OLED (echtes Schwarz)';

  @override
  String get colorFromTitle => 'Farbe aus dem Titel';

  @override
  String get colorFromTitleHint =>
      'Seiten färben sich nach Cover und Hintergrundbild des gewählten Titels';

  @override
  String get glowStrength => 'Stärke des Farbscheins';

  @override
  String get glowStrengthHint => 'Bei OLED automatisch schwach';

  @override
  String get fixedAccent => 'Feste Akzentfarbe';

  @override
  String get fixedAccentHint =>
      'Wird benutzt, wenn „Farbe aus dem Titel“ aus ist';

  @override
  String get sameOnAllDevices => 'Darstellung auf allen Geräten gleich';

  @override
  String get sameOnAllDevicesHint => 'Wird über den Server abgeglichen';

  @override
  String get languageHint => 'Sprache der App auf diesem Gerät';

  @override
  String accentName(int number) {
    return 'Akzentfarbe $number';
  }

  @override
  String showSeasons(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Serie · $count Staffeln',
      one: 'Serie · 1 Staffel',
    );
    return '$_temp0';
  }

  @override
  String get randomEpisode => 'Zufällige Folge';

  @override
  String episodesSeen(int seen, int total) {
    return '$seen von $total Folgen gesehen';
  }

  @override
  String get markSeasonSeen => 'Staffel als gesehen markieren';

  @override
  String episodeShort(int number) {
    return 'F$number';
  }

  @override
  String get filterAll => 'Alle';

  @override
  String get filterUnseen => 'Ungesehen';

  @override
  String get filterGenre => 'Genre';

  @override
  String get filterDecade => 'Jahrzehnt';

  @override
  String decadeName(String decade) {
    return '${decade}er';
  }

  @override
  String get filterNoMetadata => 'Ohne Metadaten';

  @override
  String sortBy(String order) {
    return 'Sortieren: $order';
  }

  @override
  String get sortAdded => 'zuletzt hinzugefügt';

  @override
  String get sortTitle => 'Titel A–Z';

  @override
  String get sortYear => 'Jahr, neueste zuerst';

  @override
  String get libraryNoMatch => 'Kein Titel passt zu dieser Auswahl.';

  @override
  String jumpToLetter(String letter) {
    return 'Springe zu $letter';
  }

  @override
  String get navSearch => 'Suche';

  @override
  String newIn(String kind) {
    return 'Neu in $kind';
  }

  @override
  String countMovies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Filme',
      one: '1 Film',
    );
    return '$_temp0';
  }

  @override
  String countShows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Serien',
      one: '1 Serie',
    );
    return '$_temp0';
  }

  @override
  String get sortAndView => 'Sortieren und Ansicht';

  @override
  String get castToTv => 'Auf Fernseher abspielen';

  @override
  String get watchlistShort => 'Merken';

  @override
  String get seenShort => 'Gesehen';

  @override
  String get allSeen => 'Alle gesehen';

  @override
  String get subtitlesShort => 'UT aus';

  @override
  String get playerPaused => 'Angehalten';

  @override
  String get playerDirect => 'Direkt';

  @override
  String get back10 => '10 Sekunden zurück';

  @override
  String get forward10 => '10 Sekunden vor';

  @override
  String get pause => 'Anhalten';

  @override
  String get audioAndSubs => 'Ton und Untertitel';

  @override
  String get lockScreen => 'Bildschirm sperren';

  @override
  String get playerError => 'Diese Datei lässt sich hier nicht abspielen.';

  @override
  String get playerErrorWeb =>
      'Im Browser laufen nur Formate, die der Browser kennt. In der App für Handy und Tablet spielt die Datei.';

  @override
  String get resume => 'Fortsetzen';

  @override
  String continueEpisode(int season, int episode) {
    return 'S$season F$episode weiterschauen';
  }

  @override
  String episodeLabel(int season, int episode) {
    return 'S$season · F$episode';
  }

  @override
  String episodeQuoted(int number, String name) {
    return 'F$number „$name“';
  }

  @override
  String trackNumber(int number) {
    return 'Spur $number';
  }

  @override
  String get trackAuto => 'Automatisch';

  @override
  String get statusSeen => 'Gesehen';

  @override
  String get statusNext => 'Als Nächstes';

  @override
  String timeLeft(String time) {
    return 'noch $time';
  }

  @override
  String get watchlistRemove => 'Von der Merkliste nehmen';

  @override
  String get markUnseen => 'Als ungesehen markieren';

  @override
  String countTitles(int count) {
    return '$count Titel';
  }

  @override
  String get watchlistEmpty =>
      'Deine Merkliste ist leer. Auf der Seite eines Titels setzt du ihn mit dem Plus darauf.';

  @override
  String get markSeasonUnseen => 'Staffel als ungesehen markieren';

  @override
  String get allUnseen => 'Alle ungesehen';

  @override
  String get err_invalid_position => 'Der Stand ließ sich nicht speichern.';
}
