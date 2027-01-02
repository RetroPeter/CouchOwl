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
  String get librariesIntro =>
      'Die Ordner, die der Server einliest. Neu einlesen holt neue und geänderte Dateien.';

  @override
  String removeFromContinue(String title) {
    return '$title aus Weiterschauen nehmen';
  }

  @override
  String playerEndsAt(String time) {
    return 'Endet um $time';
  }

  @override
  String get aspectAuto => 'Automatisch';

  @override
  String get aspectFill => 'Füllen';

  @override
  String get aspectStretch => 'Strecken';

  @override
  String get playerAspect => 'Seitenverhältnis';

  @override
  String get playerSpeed => 'Geschwindigkeit';

  @override
  String get playerRepeat => 'Wiederholen';

  @override
  String get repeatOff => 'Aus';

  @override
  String get repeatOn => 'Titel wiederholen';

  @override
  String get playerInfo => 'Wiedergabeinformationen';

  @override
  String get infoWay => 'Weg';

  @override
  String get infoPicture => 'Bild';

  @override
  String get infoSound => 'Ton';

  @override
  String get infoContainer => 'Verpackung';

  @override
  String get infoBuffered => 'Geladen voraus';

  @override
  String seconds(int count) {
    return '$count s';
  }

  @override
  String get chapterPrevious => 'Kapitel zurück';

  @override
  String get chapterNext => 'Kapitel vor';

  @override
  String get syncPlay => 'SyncPlay';

  @override
  String get favorite => 'Favorit';

  @override
  String get airPlay => 'AirPlay';

  @override
  String get infoSpeed => 'Lädt gerade mit';

  @override
  String get infoBitrate => 'Film braucht im Schnitt';

  @override
  String mbits(double value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 0,
        );
    final String valueString = valueNumberFormat.format(value);

    return '$valueString Mbit/s';
  }

  @override
  String get infoSpeedNote =>
      'Ist der Puffer voll, lädt der Player nicht nach; dann steht hier wenig. Aussagekräftig ist der Wert kurz nach dem Start oder nach einem Sprung. Liegt er dauerhaft unter dem, was der Film braucht, reicht die Verbindung nicht.';

  @override
  String personBorn(String date) {
    return '* $date';
  }

  @override
  String personAge(int years) {
    return '$years Jahre';
  }

  @override
  String personDied(String date) {
    return '† $date';
  }

  @override
  String personDiedAge(int years) {
    return 'mit $years Jahren';
  }

  @override
  String get personNoBio => 'Keine Biografie vorhanden';

  @override
  String get personMore => 'Mehr lesen';

  @override
  String get personLess => 'Weniger';

  @override
  String get personSource => 'Quelle: TMDB';

  @override
  String get unlockScreen => 'Entsperren';

  @override
  String get infoDecoder => 'Bild entpackt mit';

  @override
  String decoderHardware(String name) {
    return 'Grafikchip ($name)';
  }

  @override
  String get decoderSoftware => 'Prozessor';

  @override
  String get infoDropped => 'Verworfene Bilder';

  @override
  String get musicRepeatAll => 'Alles wiederholen';

  @override
  String get musicRepeatOne => 'Stück wiederholen';

  @override
  String get musicNoLyrics => 'Kein Liedtext vorhanden';

  @override
  String get playlistNew => 'Neue Playlist';

  @override
  String get playlistRename => 'Umbenennen';

  @override
  String get playlistDelete => 'Playlist löschen';

  @override
  String get playlistName => 'Name';

  @override
  String get playlistAdded => 'Zur Playlist hinzugefügt';

  @override
  String get playlistAddTo => 'Zur Playlist hinzufügen';

  @override
  String get playlistEmpty =>
      'Noch keine Stücke. Füge sie über das Menü an einem Stück im Album hinzu.';

  @override
  String playlistDeleteConfirm(String name) {
    return '„$name“ löschen? Die Stücke selbst bleiben.';
  }

  @override
  String get musicFavorites => 'Lieblingslieder';

  @override
  String get musicFavoritesEmpty =>
      'Noch keine Lieblingslieder. Tippe beim Hören auf das Herz.';

  @override
  String get musicFavoriteAdd => 'Zu den Lieblingsliedern';

  @override
  String get musicFavoriteRemove => 'Aus den Lieblingsliedern';

  @override
  String get favorites => 'Favoriten';

  @override
  String get backupRestore => 'Zurückspielen';

  @override
  String backupRestoreConfirm(String date) {
    return 'Sicherung vom $date zurückspielen?';
  }

  @override
  String get backupRestoreText =>
      'Alles seit dieser Sicherung geht verloren: Konten, Gesehen, Bearbeitungen. Der jetzige Stand wird vorher selbst gesichert. Danach startet der Server neu; wer sich seit der Sicherung angemeldet hat, meldet sich neu an.';

  @override
  String get backupRestoring =>
      'Der Server spielt die Sicherung zurück und startet neu. Das dauert einen Moment.';

  @override
  String get transcodeSoftwareHint =>
      'Der Server wandelt ohne Grafikeinheit um. Bis 1080p klappt das meist flüssig, 4K kaum. Spielt eine Datei direkt, betrifft dich das nicht. Mit einer Grafikeinheit (Intel, AMD, NVIDIA) im Server geht es schneller.';

  @override
  String bufferOnDevice(int gb) {
    return '$gb GB auf dem Gerät';
  }

  @override
  String get plotHeading => 'Handlung';

  @override
  String castShowAll(int count) {
    return 'Alle $count anzeigen';
  }

  @override
  String get aboutShow => 'Über die Serie';

  @override
  String get tabEpisodes => 'Folgen';

  @override
  String episodeLong(int season, int episode) {
    return 'Staffel $season · Folge $episode';
  }

  @override
  String get episodeNoPlot => 'Keine Beschreibung vorhanden';

  @override
  String get fromStart => 'Von vorn';

  @override
  String get parentalHeading => 'Jugendschutz';

  @override
  String get parentalMaxAge => 'Höchste Altersfreigabe';

  @override
  String get parentalMaxAgeHint =>
      'Titel darüber sieht das Konto nicht: in Listen, Suche und Startseite';

  @override
  String get parentalUnrated => 'Titel ohne Freigabe';

  @override
  String get parentalUnratedHint => 'Wenn keine FSK bekannt ist';

  @override
  String get parentalUnratedShow => 'Zeigen';

  @override
  String get parentalUnratedHide => 'Ausblenden';

  @override
  String get skipIntro => 'Intro überspringen';

  @override
  String get skipCredits => 'Abspann überspringen';

  @override
  String nextEpisodeIn(int seconds) {
    return 'Nächste Folge in $seconds s';
  }

  @override
  String get playNow => 'Jetzt abspielen';

  @override
  String get skipHeading => 'Intro und Abspann';

  @override
  String get skipIntroHint => 'Knopf zeigen, automatisch springen oder aus';

  @override
  String get skipCreditsHint => 'Bei Filmen und der letzten Folge';

  @override
  String get skipButton => 'Knopf zeigen';

  @override
  String get skipAuto => 'Automatisch springen';

  @override
  String get skipOff => 'Aus';

  @override
  String get nextHeading => 'Nächste Folge';

  @override
  String get nextCountdown => 'Countdown';

  @override
  String get nextCountdownHint => 'So lange wartet die Karte im Abspann';

  @override
  String secondsShort(int seconds) {
    return '$seconds s';
  }

  @override
  String get segmentsHeading => 'Intro-Erkennung';

  @override
  String get segmentsSchedule => 'Serien prüfen';

  @override
  String get segmentsScheduleHint =>
      'Läuft nachts im Hintergrund; zuerst Kapitel, dann Vergleich der Titelmelodie';

  @override
  String dailyAt(int hour) {
    return 'Täglich $hour:00';
  }

  @override
  String get taskThumbs => 'Plakate verkleinern';

  @override
  String get taskSegments => 'Intro und Abspann suchen';

  @override
  String recBecause(String title) {
    return 'Weil du „$title“ geschaut hast';
  }

  @override
  String get recBecauseHint => 'Genre, Besetzung und Regie ähnlich';

  @override
  String recWith(String name) {
    return 'Mehr mit $name';
  }

  @override
  String get recWithHint => 'aus deiner Sammlung';

  @override
  String get recStale => 'Lange nicht geschaut';

  @override
  String get recStaleHint => 'angefangen, seit Wochen liegen geblieben';

  @override
  String get navMore => 'Weitere Einstellungen';

  @override
  String get moreIntro => 'Gesehen-Grenze, Downloads, App und Musik.';

  @override
  String get seenAt => 'Als gesehen markieren ab';

  @override
  String get seenAtHint =>
      'Danach erscheint der Titel nicht mehr in „Weiterschauen“';

  @override
  String get downloadsAppOnly => 'Downloads (nur App)';

  @override
  String get downloadsWifiOnly => 'Nur im WLAN laden';

  @override
  String get downloadsWifiOnlyHint =>
      'Im Mobilfunk werden Downloads angehalten';

  @override
  String get downloadsLimit => 'Höchstens belegen';

  @override
  String get downloadsLimitHint =>
      'Neue Downloads warten, wenn die Grenze erreicht ist';

  @override
  String get appHeading => 'App';

  @override
  String get language => 'Sprache';

  @override
  String get textSize => 'Textgröße';

  @override
  String get reduceMotion => 'Bewegungen reduzieren';

  @override
  String get reduceMotionHint => 'Keine Übergänge und Einblendungen';

  @override
  String get normalize => 'Lautstärke angleichen';

  @override
  String get normalizeHint => 'Nutzt ReplayGain aus den Picard-Tags';

  @override
  String get normalizeTrack => 'Pro Lied';

  @override
  String get normalizeAlbum => 'Pro Album';

  @override
  String get navUserDefaults => 'Vorgaben für neue Benutzer';

  @override
  String get userDefaultsIntro =>
      'Gilt beim Anlegen eines Kontos. Jedes Konto kann danach einzeln geändert werden.';

  @override
  String get rightsHeading => 'Rechte';

  @override
  String get userMayDownload => 'Darf herunterladen';

  @override
  String get upNext => 'Als Nächstes';

  @override
  String get upNextHint => 'nächste Folgen angefangener Serien';

  @override
  String get recommendations => 'Empfehlungen';

  @override
  String get recommendationsHint => 'Weil du … geschaut hast';

  @override
  String newIn(String kind) {
    return 'Neu in $kind';
  }

  @override
  String get homeBackground => 'Hintergrund';

  @override
  String get backgroundPlain => 'Schlicht';

  @override
  String get backgroundWall => 'Plakatwand';

  @override
  String get backgroundTitle => 'Aus dem Titel';

  @override
  String get backgroundCustom => 'Eigenes Bild';

  @override
  String get backgroundCustomHint =>
      'JPG, PNG oder WebP, wird auf 2560 px verkleinert';

  @override
  String get chooseImage => 'Bild wählen';

  @override
  String get backgroundDim => 'Abdunkeln';

  @override
  String get backgroundDimHint => 'Damit Schrift und Kacheln lesbar bleiben';

  @override
  String get backgroundBlur => 'Unschärfe';

  @override
  String get backgroundTitleHint =>
      '„Aus dem Titel“ nimmt das Hintergrundbild des Titels oben in „Weiterschauen“.';

  @override
  String get homeRowsHeading => 'Reihen · Ziehen zum Sortieren';

  @override
  String get serverHeading => 'Server';

  @override
  String get serverName => 'Servername';

  @override
  String get serverNameHint =>
      'In der App, im Browser-Tab und auf der Anmeldeseite';

  @override
  String get loginBackgroundHint => 'Plakatwand, eigenes Bild oder schlicht';

  @override
  String get greetingHeading => 'Begrüßung';

  @override
  String get greeting => 'Text';

  @override
  String get greetingHint => 'Leer lassen für „Wer schaut heute?“';

  @override
  String get asBefore => 'Wie bisher';

  @override
  String get avatarHeading => 'Kontobild';

  @override
  String get avatarHint => 'Erscheint auf der Anmeldeseite und oben rechts.';

  @override
  String get avatarPhoto => 'Foto wählen';

  @override
  String get avatarChoose => 'Oder ein Bild aus der Auswahl';

  @override
  String get avatarInitials => 'Initialen';

  @override
  String get avatarInitialsHint => 'Das letzte Feld zeigt die Initialen.';

  @override
  String get avatarCrop => 'Bild zuschneiden';

  @override
  String get avatarCropHint =>
      'Ziehen zum Verschieben, Spreizen oder Regler zum Zoomen';

  @override
  String get avatarZoom => 'Zoom';

  @override
  String get avatarApply => 'Übernehmen';

  @override
  String get download => 'Herunterladen';

  @override
  String get downloaded => 'Geladen';

  @override
  String get downloadFailed => 'Fehler';

  @override
  String downloadSeason(int season, String size) {
    return 'Staffel $season herunterladen · $size';
  }

  @override
  String downloadSeasonLoading(int season, int done, int total, int percent) {
    return 'Staffel $season wird geladen · $done von $total Folgen · $percent %';
  }

  @override
  String get downloads => 'Downloads';

  @override
  String downloadsUsed(String size) {
    return '$size belegt';
  }

  @override
  String downloadsFree(String size) {
    return '$size frei auf dem Gerät';
  }

  @override
  String get downloadsRemoveAll => 'Alle löschen';

  @override
  String get downloadsRemoveAllText =>
      'Alle Downloads werden vom Gerät gelöscht. Auf dem Server bleibt alles.';

  @override
  String get downloadsOffline =>
      'Kein Server erreichbar: Du siehst nur, was auf dem Gerät liegt. Gesehen-Stand wird nachgetragen, sobald der Server wieder da ist.';

  @override
  String get downloadsEmpty =>
      'Noch nichts heruntergeladen. Filme und Folgen lädst du auf ihrer Seite herunter.';

  @override
  String get downloadWaiting => 'Wartet';

  @override
  String get downloadPaused => 'Angehalten';

  @override
  String downloadOf(String done, String total) {
    return '$done von $total';
  }

  @override
  String get segmentsRunNow => 'Jetzt prüfen';

  @override
  String get segmentsRunNowHint =>
      'Sucht sofort in neuen und geänderten Folgen; dauert auf der NAS eine Weile';

  @override
  String get castNone => 'Keine Besetzung vorhanden';

  @override
  String get musicEnd => 'Musik beenden';

  @override
  String skippedTitle(String name) {
    return 'Nicht eingelesen: $name';
  }

  @override
  String get skipUnreadable => 'Nicht lesbar – Leserechte des Benutzers prüfen';

  @override
  String get skipBadName =>
      'Name nicht lesbar (Zeichen nicht als UTF-8 gespeichert)';

  @override
  String get skipNoVideo => 'Kein Video gefunden';

  @override
  String get skipDisc =>
      'DVD- oder Blu-ray-Ordner, kann nicht abgespielt werden';

  @override
  String get skipIso =>
      'ISO-Abbild, wird nicht abgespielt (bitte in MKV umwandeln)';

  @override
  String get skipTooDeep => 'Zu tief verschachtelt';

  @override
  String get skipLooseFile => 'Liegt nicht in einem Serienordner';

  @override
  String get skipNoEpisode => 'Staffel und Folge nicht erkannt';

  @override
  String get fieldLogo => 'Logo';

  @override
  String get logoRemove => 'Logo entfernen';

  @override
  String get logoHint =>
      'Kariert heißt durchsichtig. Ein „logo.png“ oder „clearlogo.png“ im Ordner des Titels (wie bei anderen Anbietern) wird beim Einlesen gelesen und gilt vor einem geladenen Logo. Ein hier gewähltes gilt vor beiden.';

  @override
  String get picturesApplyLogo => 'Logo übernehmen';

  @override
  String get libraryEdit => 'Bearbeiten';

  @override
  String libraryEditTitle(String name) {
    return 'Bibliothek bearbeiten · $name';
  }

  @override
  String get libraryGeneral => 'Allgemein';

  @override
  String get autoMatchTab => 'Automatischer Abgleich';

  @override
  String get autoSectionAuto => 'Automatisch';

  @override
  String get autoEnabled => 'Nach jedem Einlesen abgleichen';

  @override
  String get autoEnabledHint =>
      'Nur neue Titel und Titel, die noch nie abgeglichen wurden';

  @override
  String get autoById => 'Titel mit Nummer aus der NFO';

  @override
  String get autoByIdHint => 'Ohne Suche, gilt immer als sicher';

  @override
  String get autoSearch => 'Titel ohne Nummer suchen';

  @override
  String get autoSearchHint => 'Über Name und Jahr aus dem Ordner, mit Punkten';

  @override
  String get autoSectionSources => 'Quellen';

  @override
  String get autoTmdbHint => 'Zuerst gefragt';

  @override
  String get autoTvdbHint => 'Für Serien, wenn TMDB nichts Sicheres findet';

  @override
  String get autoSectionSafety => 'Sicherheit';

  @override
  String get autoMin => 'Mindestwert';

  @override
  String get autoMinHint => 'Darunter wird nichts übernommen';

  @override
  String get autoLead => 'Vorsprung vor dem zweiten Treffer';

  @override
  String get autoLeadHint => 'Sonst entscheidest du in „Abgleich prüfen“';

  @override
  String autoLeadValue(int count) {
    return '$count Prozentpunkte';
  }

  @override
  String get autoInfoTitle => 'So wird „passt zu“ gezählt';

  @override
  String get autoPointsIntro =>
      'Jeder Treffer der Quelle bekommt Punkte, höchstens 100:';

  @override
  String get autoPointTitle =>
      'Titel gleich (ohne Groß/Klein, Satzzeichen, „Der/Die/The“)';

  @override
  String get autoPointSimilar => 'Titel ähnlich (z. B. Untertitel fehlt)';

  @override
  String get autoPointYear => 'Jahr gleich';

  @override
  String get autoPointYearNear => 'Jahr ±1';

  @override
  String get autoPointOriginal =>
      'Originaltitel gleich (oder hier unbekannt und Titel gleich)';

  @override
  String get autoPointLength =>
      'Film: Laufzeit ±5 Min. · Serie: Zahl der Staffeln gleich';

  @override
  String get autoPointId => 'Nummer aus der NFO (TMDB, IMDb, TVDB)';

  @override
  String get autoPointIdValue => 'sofort 100';

  @override
  String get autoExample =>
      'Beispiel: Ordner „Akte X - Der Film (1998)“\n1. „Akte X – Der Film“, 1998: Titel 40 + Jahr 25 + Originaltitel 15 + Laufzeit 10 = 90\n2. „Akte X – Jenseits der Wahrheit“, 2008: Titel ähnlich 20 = 20\n90 liegt über dem Mindestwert 80 und 70 Prozentpunkte vor dem zweiten Treffer: wird übernommen.\n\nVorsprung: Liegen zwei Treffer dicht beieinander (z. B. Neuverfilmung mit gleichem Titel), entscheidet CouchOwl nicht selbst. Der Titel kommt in „Abgleich prüfen“.';

  @override
  String get autoSectionFields => 'Was übernommen wird';

  @override
  String get autoFieldCast => 'Besetzung und Stab';

  @override
  String get fieldGenres => 'Genres';

  @override
  String get autoFieldSeasons => 'Staffelbilder';

  @override
  String get autoFieldEpisodeNames => 'Folgennamen';

  @override
  String get autoFieldEpisodePlots => 'Folgentexte';

  @override
  String get autoFieldEpisodeImages => 'Folgenbilder';

  @override
  String get autoFieldMore => 'Weitere Angaben';

  @override
  String get autoMoreHint =>
      'Originaltitel, Jahr, Laufzeit, Erstausstrahlung, Studios, Untertitel des Films';

  @override
  String get autoTitleHint => 'Titel aus dem Ordnernamen gilt als leer';

  @override
  String get autoProtection =>
      'Es werden nur leere Felder gefüllt. Was aus der NFO eines anderen Anbieters kommt, bleibt stehen. Von Hand geänderte oder gesperrte Felder fasst der Abgleich nie an. Ein Titel, der schon abgeglichen ist, wird nicht erneut abgeglichen.';

  @override
  String get reviewTitle => 'Abgleich prüfen';

  @override
  String get reviewIntro =>
      'Alle Titel und Alben, die noch nicht sicher abgeglichen sind – aus dem automatischen Abgleich und ohne Angaben. Nichts davon wurde verändert.';

  @override
  String get reviewUnsure => 'Unsicher';

  @override
  String get reviewNone => 'Kein Treffer';

  @override
  String get reviewNever => 'Nie abgleichen';

  @override
  String get reviewAllLibraries => 'Alle Bibliotheken';

  @override
  String get reviewEmpty => 'Nichts zu prüfen.';

  @override
  String get reviewFoot =>
      '„Anderen wählen“ öffnet die Trefferliste des Abgleichs, bei Alben die Albumsuche. „Nie abgleichen“ sperrt den Titel oder das Album für den automatischen Abgleich, von Hand geht es weiter. Tippen auf ein Bild (eigenes oder Vorschlag) zeigt es kurz groß.';

  @override
  String get reviewReasonClose => 'Zwei Treffer dicht beieinander';

  @override
  String get reviewReasonNoYear => 'Kein Jahr im Ordnernamen';

  @override
  String get reviewReasonBelowMin => 'Unter dem Mindestwert';

  @override
  String get reviewReasonPart => 'Nur der Titel nach dem Strich passt';

  @override
  String get reviewReasonNone => 'Kein Treffer bei TMDB und TVDB';

  @override
  String get reviewAllowAgain => 'Wieder abgleichen';

  @override
  String get reviewAccept => 'Passt';

  @override
  String get reviewOther => 'Anderen wählen';

  @override
  String get reviewOtherShort => 'Anderen';

  @override
  String get reviewSearch => 'Selbst suchen';

  @override
  String get reviewNeverMatch => 'Nie abgleichen';

  @override
  String get reviewNoSuggestion => 'Kein Vorschlag';

  @override
  String reviewSeasons(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Staffeln',
      one: '1 Staffel',
    );
    return '$_temp0';
  }

  @override
  String get taskAutoMatch => 'Automatisch abgleichen';

  @override
  String get mixesDaily => 'ändert sich jeden Tag';

  @override
  String get mixGenreKicker => 'Mix';

  @override
  String mixGenreTitle(String genre) {
    return 'Mix: $genre';
  }

  @override
  String mixGenreSub(int count) {
    return '$count Stücke · dein Lieblingsgenre';
  }

  @override
  String get mixOftenKicker => 'Oft gehört';

  @override
  String get mixOftenTitle => 'Deine Dauerbrenner';

  @override
  String mixOftenSub(int count) {
    return '$count Stücke · letzte 90 Tage';
  }

  @override
  String get mixOldKicker => 'Lange nicht gehört';

  @override
  String get mixOldTitle => 'Wiederentdecken';

  @override
  String mixOldSub(int count) {
    return '$count Stücke · seit 2 Monaten nicht gehört';
  }

  @override
  String get mixNewKicker => 'Neu entdecken';

  @override
  String get mixNewTitle => 'Noch nie gehört';

  @override
  String mixNewSub(int count) {
    return '$count Stücke aus Alben, die du noch nie gehört hast';
  }

  @override
  String get imageCacheHeading => 'Bilder';

  @override
  String get imageCache => 'Bilder auf dem Gerät merken';

  @override
  String get imageCacheHint =>
      'Plakate und Bilder erscheinen sofort, auch nach dem Neustart. Neue Bilder vom Server kommen trotzdem an.';

  @override
  String get imageCacheOff => 'Aus';

  @override
  String imageCacheUsed(int mb) {
    return 'Belegt: $mb MB';
  }

  @override
  String get imageCacheClearHint =>
      'Löscht die gemerkten Bilder; sie laden beim nächsten Mal neu.';

  @override
  String get imageCacheClear => 'Leeren';

  @override
  String get explanation => 'Erklärung';

  @override
  String get taskScanInfo =>
      'Sucht in allen Bibliotheken neue, geänderte und verschwundene Dateien und liest die NFO-Dateien. Danach starten der automatische Abgleich und das Verkleinern der Plakate von selbst.';

  @override
  String get taskAutoMatchInfo =>
      'Holt für Titel, die noch nicht abgeglichen sind, Angaben von TMDB, TheTVDB und OMDb: über eine bekannte Nummer oder per Suche mit Punkten. Füllt nur leere Felder. Was nicht sicher genug ist, landet in „Abgleich prüfen“. Danach die Alben: mit der Nummer von Picard oder einem eindeutigen Treffer bei MusicBrainz; unsichere bleiben für den Abgleich von Hand. Läuft nach jedem Einlesen von selbst.';

  @override
  String get taskFilesInfo =>
      'Legt für jeden Titel eine couchowl.json neben die Medien, damit die Angaben eine neue Einrichtung überstehen. Braucht Schreibrecht auf den Medienordnern; bei Ordnern, die nur zum Lesen eingebunden sind (:ro), schlägt sie fehl.';

  @override
  String get taskSegmentsInfo =>
      'Findet Intro und Abspann, damit die App sie überspringen kann: zuerst über Kapitelnamen, bei Serien sonst über den Ton benachbarter Folgen. Läuft jede Nacht zur eingestellten Stunde von selbst.';

  @override
  String get taskThumbsInfo =>
      'Legt Plakate und Hintergründe in den Kachelgrößen im Datenordner ab, damit Bibliothek und Startseite schneller laden. Die Originale bleiben unberührt. Läuft nach jedem Einlesen von selbst.';

  @override
  String get libraryShowPoster => 'Cover auf der Titelseite';

  @override
  String get libraryShowPosterHint =>
      'Zeigt das Cover neben dem Kasten mit Titel und Handlung.';

  @override
  String get userPasswordMissing => 'Bitte ein Passwort setzen.';

  @override
  String aboutCoffee(String name) {
    return 'Wenn du das Projekt unterstützen willst, freue ich mich über einen Kaffee. $name bleibt kostenlos und freie Software.';
  }

  @override
  String get aboutLicence =>
      'Freie Software unter der GNU Affero General Public License, Version 3.';

  @override
  String get aboutReport => 'Problem melden';

  @override
  String get aboutNotesTitle => 'Zweckbestimmung und Hinweise';

  @override
  String get aboutNote1Title => '1. Wofür CouchOwl gedacht ist.';

  @override
  String get aboutNote1Text =>
      'Deine eigenen Filme, Serien und deine Musik auf deinem eigenen Server – zum Ansehen und Hören in der App und im Browser.';

  @override
  String get aboutNote2Title => '2. Inhalte.';

  @override
  String get aboutNote2Text =>
      'Gedacht für eigene, rechtmäßig erworbene oder selbst erstellte Medien. Beschreibungen, Bilder und Songtexte von TMDB, TheTVDB, OMDb, fanart.tv, MusicBrainz, TheAudioDB und LRCLIB gehören ihren Rechteinhabern und dienen nur dem privaten Gebrauch.';

  @override
  String get aboutNote3Title => '3. Betrieb.';

  @override
  String get aboutNote3Text =>
      'Gedacht für das Heimnetz oder den Zugriff per VPN. Wer den Server direkt aus dem Internet erreichbar macht, ist selbst für Absicherung und Updates verantwortlich.';

  @override
  String get aboutNote4Title => '4. Daten sichern.';

  @override
  String get aboutNote4Text =>
      'Den Datenordner des Servers (Datenbank, Bilder, Sicherungen) regelmäßig zusätzlich auf einem anderen Datenträger sichern. Die Medienordner liest CouchOwl nur; Schreibrecht braucht es dort nur für die eigenen Metadaten-Dateien.';

  @override
  String get aboutNote5Title => '5. Open Source.';

  @override
  String get aboutNote5Text =>
      'Kostenlos und außerhalb einer Geschäftstätigkeit bereitgestellt; der Quellcode ist öffentlich.';

  @override
  String get aboutNote6Title => '6. Kontakt.';

  @override
  String get aboutNote6Text =>
      'Fehler und Sicherheitslücken bitte über „Problem melden“ auf GitHub melden.';

  @override
  String get privacyTitle => 'Datenschutz';

  @override
  String get privacy1 =>
      'Die App spricht nur mit deinem Server, unverschlüsselt per http nur im lokalen Netz, sonst nur per https. Sie überträgt keine Daten an den Entwickler und enthält keine Werbung, keine Analyse und keine Absturzberichte.';

  @override
  String get privacy2 =>
      'Auf dem Gerät liegen die Anmeldung im geschützten Speicher des Systems, Einstellungen, zwischengespeicherte Bilder und heruntergeladene Filme, Folgen und Musik. Einstellungen, die auf allen Geräten gelten sollen, liegen bei deinem Konto auf dem Server.';

  @override
  String get privacyWeb =>
      'Im Browser liegen Anmeldung, Einstellungen und zwischengespeicherte Bilder im lokalen Speicher deines Browsers. Alles andere kommt von deinem Server; der Browser lädt nichts von fremden Rechnern. Es gibt keine Cookies, keine Werbung und keine Analyse.';

  @override
  String get privacy3 =>
      'Für die Daten auf dem Server ist sein Betreiber verantwortlich, in der Regel du selbst. Nach außen sendet der Server nur Anfragen an die Metadaten-Quellen: TMDB, TheTVDB, OMDb und fanart.tv (Titel, Jahr oder Nummer eines Films und dein Schlüssel), bei Musik MusicBrainz, Cover Art Archive, TheAudioDB und LRCLIB (Album, Künstler und Name eines Stücks), und lädt von dort Bilder. Die Musik-Quellen lassen sich einzeln ausschalten.';

  @override
  String get privacy4 =>
      'Bei jeder Anmeldung und jedem Fehlversuch schreibt der Server Benutzername und IP-Adresse in sein Protokoll. Die Einträge bleiben so lange, wie Docker das Container-Protokoll aufbewahrt.';

  @override
  String get imprintTitle => 'Impressum';

  @override
  String get imprintProvider =>
      'Anbieter der Software und verantwortlich für den Inhalt';

  @override
  String get imprintCountry => 'Deutschland';

  @override
  String get logoInsteadOfTitle => 'Logo statt Titelschrift';

  @override
  String get logoInsteadOfTitleHint =>
      'Hat ein Film oder eine Serie ein Logo, steht es auf der Titelseite statt des Namens. Ohne Logo bleibt die Schrift.';

  @override
  String get qualityBadge => 'Auflösung auf den Covern';

  @override
  String get qualityBadgeHint =>
      'Zeigt HD oder 4K oben links auf den Covern von Filmen und Serien.';

  @override
  String get trailerViaYoutube =>
      'Wiedergabe über YouTube (youtube-nocookie.com).';

  @override
  String get trailerViaYoutubeLoad =>
      'Wiedergabe über YouTube (youtube-nocookie.com). Erst beim Abspielen wird etwas geladen.';

  @override
  String get trailerViaYoutubePhone =>
      'Wiedergabe über YouTube. Quer drehen für Vollbild.';

  @override
  String get trailerOpenYoutube => 'Auf YouTube öffnen';

  @override
  String get trailerPlay => 'Trailer abspielen';

  @override
  String get trailerBlockedTitle =>
      'Dieser Trailer darf nur auf YouTube laufen';

  @override
  String get trailerBlockedText =>
      'Der Anbieter hat das Einbetten in andere Apps gesperrt.';

  @override
  String get trailerMissingTitle =>
      'Dieser Trailer lässt sich hier nicht abspielen';

  @override
  String get trailerMissingText =>
      'YouTube meldet, dass das Video nicht verfügbar ist.';

  @override
  String get trailersTitle => 'Trailer';

  @override
  String get trailersIntro =>
      'Was der Knopf „Trailer“ auf der Titelseite abspielt. Gilt für alle Benutzer. Ist für einen Titel nichts davon da, verschwindet der Knopf.';

  @override
  String get trailersLocal => 'Lokale Trailer';

  @override
  String get trailersLocalHint =>
      'Videos im Ordner „Trailer“ oder „Trailers“ neben dem Film oder Dateien, deren Name auf „-trailer“ endet (z. B. „Alien (1979)-trailer.mkv“). Ein lokaler Trailer hat Vorrang vor YouTube.';

  @override
  String get trailersYoutube => 'YouTube-Trailer';

  @override
  String get trailersYoutubeHint =>
      'Der Trailer aus den Metadaten läuft im eingebetteten Player von YouTube (youtube-nocookie.com). Geladen wird erst beim Abspielen.';

  @override
  String get subtitleAppOnly => 'Bild-Untertitel als Datei: nur in der App';

  @override
  String multiFileLink(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Titel mit mehreren Dateien',
      one: '1 Titel mit mehreren Dateien',
    );
    return '$_temp0';
  }

  @override
  String multiFileTitle(String name) {
    return 'Mehrere Dateien in „$name“';
  }

  @override
  String get libraryCreateHint =>
      'Alles hier lässt sich später unter „Bibliothek bearbeiten“ ändern.';

  @override
  String get libraryCreateHintShort =>
      'Später unter „Bibliothek bearbeiten“ änderbar.';

  @override
  String get libraryCreateAndScan => 'Anlegen und einlesen';

  @override
  String get libraryDisplay => 'Anzeige';

  @override
  String get reviewReasonUntried => 'Noch nie abgeglichen, ohne Angaben';

  @override
  String reviewOpenTitles(int count) {
    return '$count offen';
  }

  @override
  String get reviewOneByOne => 'Der Reihe nach abgleichen';

  @override
  String get reviewReasonNoneAlbum =>
      'Kein Treffer bei MusicBrainz und TheAudioDB';

  @override
  String get reviewKindMovie => 'FILM';

  @override
  String get reviewKindShow => 'SERIE';

  @override
  String get reviewKindAlbum => 'ALBUM';

  @override
  String get kindMusic => 'Musik';

  @override
  String get autoEnabledHintMusic =>
      'Nur neue Alben und Alben, die noch nie abgeglichen wurden';

  @override
  String get autoByIdMusic => 'Alben mit MusicBrainz-Nummer aus den Tags';

  @override
  String get autoSearchMusic => 'Alben ohne Nummer suchen';

  @override
  String get autoSearchHintMusic =>
      'Über Album, Künstler, Jahr und Zahl der Stücke, mit Punkten';

  @override
  String get autoMusicbrainzHint => 'Alben: zuerst gefragt';

  @override
  String get autoAudiodbHint =>
      'Alben, wenn MusicBrainz nichts Sicheres findet; Texte und Fotos der Künstler';

  @override
  String get autoFanartHint => 'Hintergründe und Logos der Künstler';

  @override
  String get autoFieldArtistInfo => 'Künstler-Angaben';

  @override
  String get autoFieldArtistInfoHint => 'Foto, Text, Hintergrund, Logo';

  @override
  String get autoProtectionMusic =>
      'Es werden nur leere Felder gefüllt. Albumname, Künstler und Namen der Stücke übernimmt nur der Abgleich von Hand. Von Hand geänderte Angaben fasst der Abgleich nie an. Ein Album, das schon abgeglichen ist, wird nicht erneut abgeglichen.';

  @override
  String get autoPointAlbum =>
      'Album gleich (ohne Groß/Klein, Satzzeichen, „Der/Die/The“)';

  @override
  String get autoPointAlbumSimilar => 'Album ähnlich (z. B. Zusatz fehlt)';

  @override
  String get autoPointArtist => 'Künstler gleich';

  @override
  String get autoPointArtistStart => 'Künstler: Anfang gleich';

  @override
  String get autoPointTracks => 'Zahl der Stücke gleich';

  @override
  String get autoPointTracksNear => 'Zahl der Stücke bis 2 daneben';

  @override
  String get autoPointMbid => 'MusicBrainz-Nummer aus den Tags gleich';

  @override
  String get scanWaiting =>
      'Wartet, bis eine andere Bibliothek fertig eingelesen ist …';

  @override
  String scanWaitingFor(String name) {
    return 'Wartet, bis „$name“ fertig eingelesen ist …';
  }

  @override
  String get sourcesMovies => 'Filme und Serien';

  @override
  String get sourcesMusic => 'Musik';

  @override
  String get sourceFanartHint =>
      'Logos, Hintergründe und Plakate in hoher Qualität, auch für ältere und deutsche Titel. Bei Musik: Hintergründe und Logos der Künstler. Kostenloser Schlüssel unter fanart.tv.';

  @override
  String get sourceMusicbrainzHint =>
      'Album, Künstler, Jahr, Titelliste und Cover in hoher Auflösung (Cover Art Archive). Ohne Schlüssel; höchstens eine Anfrage pro Sekunde, das erste Abgleichen großer Sammlungen dauert daher. Nummern von Picard in den Tags nutzt der Server direkt.';

  @override
  String get sourceAudiodbHint =>
      'Künstlerfotos, Biografien und Künstler-Logos. Ohne eigenen Schlüssel gilt der freie Testschlüssel mit weniger Treffern; voller Zugang gegen kleinen Beitrag bei TheAudioDB.';

  @override
  String get sourceLrclibHint =>
      'Songtexte, wo vorhanden zeitgenau zum Mitlesen. Ohne Schlüssel. Der Server fragt erst, wenn du im Player auf „Songtext“ tippst und kein Text neben der Datei oder in den Tags steht.';

  @override
  String get sourceKeyOptional => 'Eigener Schlüssel (freiwillig)';

  @override
  String get sourceUse => 'Verwenden';

  @override
  String get sourceNoKeyNeeded => 'Eingeschaltet, ohne Schlüssel';

  @override
  String get sourceOff => 'Ausgeschaltet';

  @override
  String get albumMatch => 'Album abgleichen';

  @override
  String get albumMatchPoints =>
      'Punkte wie beim Film: Album, Künstler, Jahr und Zahl der Stücke. Steht eine MusicBrainz-Nummer von Picard in den Tags, ist der Treffer sicher (100).';

  @override
  String get albumMatchNote =>
      'Ausgegraut: stimmt schon. Der automatische Abgleich ändert ein abgeglichenes Album nicht mehr. In die Musikdateien wird nichts geschrieben.';

  @override
  String get albumMatchNoSources =>
      'MusicBrainz und TheAudioDB sind ausgeschaltet. Das geht unter Einstellungen › Metadaten-Quellen.';

  @override
  String get albumFieldCover => 'Cover';

  @override
  String get albumFieldName => 'Album';

  @override
  String get albumFieldArtist => 'Albumkünstler';

  @override
  String get albumFieldYear => 'Jahr';

  @override
  String get albumFieldGenre => 'Genre';

  @override
  String get albumFieldLabel => 'Label';

  @override
  String get albumFieldTracks => 'Titelliste';

  @override
  String get albumFieldArtistInfo => 'Künstlerbild';

  @override
  String albumTracksNamed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Stücke mit Namen und Reihenfolge',
      one: '1 Stück mit Namen',
    );
    return '$_temp0';
  }

  @override
  String get albumArtistInfoNext =>
      'Foto und Biografie von TheAudioDB und fanart.tv';

  @override
  String get artistLabel => 'Künstler';

  @override
  String artistAbout(String name) {
    return 'Über $name';
  }

  @override
  String get artistAlbums => 'Alben bei dir';

  @override
  String get artistPlayAll => 'Alle abspielen';

  @override
  String get artistShuffle => 'Zufällig';

  @override
  String artistSince(int year) {
    return 'seit $year';
  }

  @override
  String artistSource(String source) {
    return 'Foto und Biografie: $source';
  }

  @override
  String get artistBackdropSource => 'Hintergrund: fanart.tv';

  @override
  String get lyricsSynced => 'zeitgenau';

  @override
  String get lyricsFromFile => 'aus der .lrc-Datei';

  @override
  String get lyricsFromTags => 'aus den Tags';

  @override
  String get lyricsHint => 'Tippen auf eine Zeile springt an die Stelle.';

  @override
  String get mediaImagesTitle => 'Bilder in den Medienordnern speichern';

  @override
  String get mediaImagesHint =>
      'Geladene und gewählte Bilder liegen neben den Dateien statt nur im Datenordner des Servers. So bleiben sie bei einem Umzug erhalten und gehören zu deinen Medien.';

  @override
  String get mediaImagesWarning =>
      'Bereits vorhandene Bilder werden überschrieben oder gelöscht.';

  @override
  String get mediaImagesFilms => 'Filme und Serien';

  @override
  String get mediaImagesMusic => 'Musik';

  @override
  String get mediaImagesRemoved =>
      'Gelöscht werden andere Namen für dieselbe Art Bild';

  @override
  String get mediaImagesArtistFolder =>
      'folder.jpg · fanart.jpg · logo.png (Künstlerordner)';

  @override
  String get mediaImagesAlbumFolder => 'cover.jpg (Albumordner)';

  @override
  String get mediaImagesSeasonFolder => 'poster.jpg im Staffelordner';

  @override
  String get mediaImagesConfirmTitle => 'Bilder in die Medienordner schreiben?';

  @override
  String get mediaImagesConfirmText =>
      'Eine Aufgabe schreibt jetzt alle geladenen und gewählten Bilder neben die Dateien und löscht fremde Bilder derselben Art. Danach kommt jedes neue Bild gleich dorthin.';

  @override
  String get mediaImagesWrite => 'Bilder schreiben';

  @override
  String get mediaImagesOverwrite => 'Vorhandene überschreiben';

  @override
  String get mediaImagesDelete => 'Fremde Bilder löschen';

  @override
  String get mediaImagesIrreversible =>
      'Das lässt sich nicht rückgängig machen. Ohne Schreibrecht auf einem Ordner bleibt er, wie er ist.';

  @override
  String get mediaImagesOn => 'Einschalten und schreiben';

  @override
  String get settingsImages => 'Bilder';

  @override
  String get settingsFiles => 'Dateien';

  @override
  String get taskMediaImages => 'Bilder in die Medienordner schreiben';

  @override
  String get taskMediaImagesInfo =>
      'Schreibt die Bilder, die die App zeigt, unter festen Namen neben die Dateien und löscht fremde Bilder derselben Art. Startet beim Einschalten unter Metadaten-Dateien.';

  @override
  String get cleanupTitle => 'Bibliothek aufräumen';

  @override
  String get cleanupIntro =>
      'Dateien in deinen Bibliotheken, die CouchOwl nie liest. Nichts ist vorab angehakt.';

  @override
  String get cleanupSearch => 'Neu suchen';

  @override
  String get cleanupKindText => 'Textdateien (.txt)';

  @override
  String get cleanupKindWeb => 'Webseiten und Links (.html, .htm, .url)';

  @override
  String get cleanupKindChecksums => 'Prüfsummen (.sfv, .md5)';

  @override
  String get cleanupKindPrograms => 'Programme (.exe)';

  @override
  String get cleanupKindSystem =>
      'Reste von Windows und macOS (Thumbs.db, desktop.ini, .DS_Store)';

  @override
  String get cleanupKindSamples => 'Beispiel-Videos (-sample)';

  @override
  String get cleanupKindImages =>
      'Bilder, die CouchOwl nicht nutzt (thumb.jpg, banner.jpg, landscape.jpg …)';

  @override
  String cleanupFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dateien',
      one: '1 Datei',
    );
    return '$_temp0';
  }

  @override
  String cleanupMore(int count) {
    return '… $count weitere';
  }

  @override
  String get cleanupNotListed =>
      'Nicht in der Liste: NFO-Dateien (eigener Knopf unter Metadaten-Dateien), @eaDir und #recycle der Synology, Untertitel, Trailer und Extras.';

  @override
  String cleanupDelete(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dateien löschen ($size)',
      one: '1 Datei löschen ($size)',
    );
    return '$_temp0';
  }

  @override
  String cleanupChecked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Arten angehakt',
      one: '1 Art angehakt',
      zero: 'Nichts angehakt',
    );
    return '$_temp0';
  }

  @override
  String cleanupStep(int step) {
    return 'Schritt $step von 2';
  }

  @override
  String cleanupConfirmTitle(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dateien ($size) löschen?',
      one: '1 Datei ($size) löschen?',
    );
    return '$_temp0';
  }

  @override
  String cleanupConfirmFinal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dateien endgültig löschen?',
      one: '1 Datei endgültig löschen?',
    );
    return '$_temp0';
  }

  @override
  String cleanupConfirmType(String word) {
    return 'Die Dateien gehen nicht in den Papierkorb der Synology. Zum Bestätigen tippe $word ein.';
  }

  @override
  String get cleanupWord => 'LÖSCHEN';

  @override
  String get cleanupFinal => 'Endgültig löschen';

  @override
  String cleanupResult(int deleted, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      deleted,
      locale: localeName,
      other: '$deleted Dateien gelöscht',
      one: '1 Datei gelöscht',
    );
    return '$_temp0 ($size).';
  }

  @override
  String cleanupFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dateien ließen sich nicht löschen:',
      one: '1 Datei ließ sich nicht löschen:',
    );
    return '$_temp0';
  }

  @override
  String cleanupRunning(int done, int total) {
    return 'Lösche … $done von $total Dateien';
  }

  @override
  String get cleanupReasonPermission => 'keine Berechtigung';

  @override
  String get cleanupReasonReadOnly => 'Ordner nur lesbar eingehängt';

  @override
  String get cleanupReasonGone => 'schon nicht mehr da';

  @override
  String get cleanupReasonOther => 'anderer Fehler';

  @override
  String get cleanupNothing =>
      'Nichts gefunden, die Bibliothek ist aufgeräumt.';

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
    return '$count nicht eingelesen';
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
    return '$count min';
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
  String get mediaAudio => 'Ton';

  @override
  String get mediaSubtitles => 'Untertitel';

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
  String get detailFolder => 'Ordner';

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
  String get navMatching => 'Metadaten-Dateien';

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
  String get glowStrengthHint =>
      'OLED hat einen eigenen Wert, von Haus aus aus';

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
    return 'Folge $number';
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
    return 'Staffel $season · Folge $episode weiterschauen';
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

  @override
  String get close => 'Schließen';

  @override
  String get save => 'Speichern';

  @override
  String get saved => 'Gespeichert.';

  @override
  String get kindMovie => 'Film';

  @override
  String get kindShow => 'Serie';

  @override
  String get creator => 'Idee';

  @override
  String get writer => 'Buch';

  @override
  String chapterNumber(int number) {
    return 'Kapitel $number';
  }

  @override
  String chapterNamed(int number, String name) {
    return 'Kapitel $number „$name“';
  }

  @override
  String get fileNotWritable =>
      'Übernommen. Die Metadaten-Datei ließ sich nicht schreiben: Der Medienordner ist nur lesbar.';

  @override
  String get matchOnline => 'Online abgleichen';

  @override
  String matchProgress(int current, int total) {
    return 'Abgleich prüfen · $current von $total';
  }

  @override
  String get matchTvdbShows => 'TheTVDB (nur Serien)';

  @override
  String get matchLocalNfo => 'NFO lokal';

  @override
  String get matchSearchHint => 'Suche nach Titel oder ID';

  @override
  String get matchSearchIds =>
      'Auch möglich: tmdb:12345, tvdb:12345 oder tt1234567';

  @override
  String get matchNoKeys =>
      'Noch ist kein Schlüssel für eine Quelle eingetragen. Das geht unter Einstellungen › Metadaten-Quellen.';

  @override
  String get matchNoHits =>
      'Keine Treffer. Versuche es mit dem Originaltitel oder einer Nummer.';

  @override
  String get matchExact => 'Titel + Jahr passen';

  @override
  String get matchTitleOnly => 'nur Titel ähnlich';

  @override
  String get matchCompare => 'Vergleich';

  @override
  String get matchSameHidden => 'gleiche Werte ausgeblendet';

  @override
  String get matchShowAll => 'Alle Felder zeigen';

  @override
  String get matchPickHit => 'Links einen Treffer wählen.';

  @override
  String get matchNothingNew =>
      'Die Quelle weiß nichts, was hier nicht schon steht.';

  @override
  String get matchNow => 'Jetzt';

  @override
  String matchNewFrom(String source) {
    return 'Neu von $source';
  }

  @override
  String get matchLocked => 'gesperrt, wird nicht geändert';

  @override
  String matchTake(String field) {
    return '$field übernehmen';
  }

  @override
  String get matchHasCover => 'vorhanden';

  @override
  String get matchNewCover => 'neues Bild';

  @override
  String matchCastMore(String names, int count) {
    return '$names und $count weitere';
  }

  @override
  String matchEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Namen und Beschreibungen für $count Folgen',
      one: 'Name und Beschreibung für 1 Folge',
    );
    return '$_temp0';
  }

  @override
  String get matchWriteFile => 'Metadaten-Datei neben die Datei schreiben';

  @override
  String get matchSkip => 'Überspringen';

  @override
  String matchApply(int count) {
    return '$count übernehmen & weiter';
  }

  @override
  String get fieldCover => 'Cover';

  @override
  String get fieldBackdrop => 'Hintergrundbild';

  @override
  String get fieldTitle => 'Titel';

  @override
  String get fieldSortTitle => 'Sortiertitel';

  @override
  String get fieldSortTitleHint =>
      'Danach sortiert die Bibliothek, z. B. „American Pie 1“. Leer: nach dem Titel.';

  @override
  String get fieldOriginalTitle => 'Originaltitel';

  @override
  String get fieldYear => 'Jahr';

  @override
  String get fieldPlot => 'Beschreibung';

  @override
  String get fieldTagline => 'Untertitel des Films';

  @override
  String get fieldRatings => 'Bewertungen';

  @override
  String get fieldAge => 'Altersfreigabe';

  @override
  String get fieldRuntime => 'Laufzeit';

  @override
  String get fieldRuntimeMinutes => 'Laufzeit in Minuten';

  @override
  String get fieldPremiered => 'Erstveröffentlichung';

  @override
  String get fieldEpisodes => 'Folgen';

  @override
  String get editLockHint =>
      'Ein geschlossenes Schloss schützt das Feld: Ein Abgleich ändert es dann nicht mehr. Was du hier änderst, schließt sein Schloss von selbst.';

  @override
  String get editFromMatch => 'AUS DEM ABGLEICH · NUR SPERREN';

  @override
  String get editFromMatchHint =>
      'Diese Angaben kommen von der Quelle. Hier siehst du, was gerade da ist; ein geschlossenes Schloss verhindert, dass ein neuer Abgleich sie ersetzt.';

  @override
  String editImageFile(String name) {
    return 'Datei im Ordner: $name';
  }

  @override
  String get editImageNet => 'aus dem Netz';

  @override
  String get editNoImage => 'noch keins';

  @override
  String get editNothing => 'keine';

  @override
  String editPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen',
      one: '1 Person',
    );
    return '$_temp0';
  }

  @override
  String get editCommaHint => 'Mehrere mit Komma trennen';

  @override
  String get editDateHint => 'TT.MM.JJJJ';

  @override
  String get editTrailerHint => 'Adresse mit https://';

  @override
  String get lockOpen => 'Sperre aufheben';

  @override
  String get lockClose => 'Feld sperren';

  @override
  String get searchAll => 'Alles';

  @override
  String get searchTitles => 'Filme & Serien';

  @override
  String get searchPeople => 'Personen';

  @override
  String get searchEpisodes => 'Folgen';

  @override
  String get searchNothing => 'Nichts gefunden.';

  @override
  String searchBest(String kind) {
    return 'Bester Treffer · $kind';
  }

  @override
  String searchPersonTitles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Titel in deiner Bibliothek',
      one: '1 Titel in deiner Bibliothek',
    );
    return '$_temp0';
  }

  @override
  String get musicDiscover => 'Entdecken';

  @override
  String get musicAlbums => 'Alben';

  @override
  String get musicArtists => 'Künstler';

  @override
  String get musicPlaylists => 'Playlists';

  @override
  String get musicMixes => 'Für dich gemischt';

  @override
  String get musicNew => 'Neu in der Sammlung';

  @override
  String get musicAllAlbums => 'Alle Alben';

  @override
  String get musicEmpty =>
      'Noch keine Musik. Der Verwalter legt unter Einstellungen › Bibliotheken eine Bibliothek der Art „Musik“ an.';

  @override
  String musicAlbumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Alben',
      one: '1 Album',
    );
    return '$_temp0';
  }

  @override
  String musicTrackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Stücke',
      one: '1 Stück',
    );
    return '$_temp0';
  }

  @override
  String get musicNowPlaying => 'Jetzt läuft';

  @override
  String get musicNothing => 'Nichts läuft';

  @override
  String get musicPickAlbum => 'Wähle ein Album';

  @override
  String get musicFavorite => 'Favorit';

  @override
  String get musicLyrics => 'Songtext';

  @override
  String get musicShuffle => 'Zufällige Reihenfolge';

  @override
  String get musicPrevious => 'Zurück';

  @override
  String get musicNext => 'Weiter';

  @override
  String get musicAlbum => 'Album';

  @override
  String get musicSong => 'Song';

  @override
  String accountIntro(String username) {
    return 'Angemeldet als $username.';
  }

  @override
  String get changePassword => 'Passwort ändern';

  @override
  String get currentPassword => 'Aktuelles Passwort';

  @override
  String get newPassword => 'Neues Passwort';

  @override
  String get passwordChanged =>
      'Passwort geändert. Auf anderen Geräten ist dieses Konto jetzt abgemeldet.';

  @override
  String get passwordChangeDisabled =>
      'Für dieses Konto hat der Verwalter das Ändern des Passworts abgeschaltet.';

  @override
  String get playbackIntro => 'Gilt für den Player auf diesem Gerät.';

  @override
  String get autoplayNext => 'Nächste Folge von selbst';

  @override
  String get autoplayNextHint =>
      'Nach dem Ende einer Folge läuft die nächste weiter.';

  @override
  String get preferredAudio => 'Tonspur';

  @override
  String get preferredAudioHint =>
      'Diese Sprache wählt der Player, wenn die Datei sie hat.';

  @override
  String get preferredSubtitles => 'Untertitel';

  @override
  String get preferredSubtitlesHint =>
      'In dieser Sprache einschalten, wenn die Datei sie hat.';

  @override
  String get serverWait => 'Warten auf den Server';

  @override
  String get serverWaitHint =>
      'So lange wartet der Player, bis der Server mit einer Umwandlung beginnt. Ohne Grafikeinheit braucht 4K länger. Gilt ab dem nächsten Film.';

  @override
  String get playerPreparing => 'Der Server bereitet den Film vor …';

  @override
  String get playbackBuffer => 'Puffer';

  @override
  String get playbackBufferHint =>
      'So viel lädt der Player auf diesem Gerät voraus. Mehr hilft bei kurzen Aussetzern im Netz und belegt mehr Arbeitsspeicher. „Auf dem Gerät“ legt den Puffer in den Gerätespeicher: Dann lädt der Player weiter voraus, so schnell das WLAN es schafft. Ist das WLAN langsamer als der Film, hilft es, ihn nach dem Start eine Weile pausiert laden zu lassen. Mindestens 2 GB bleiben frei; nach dem Film wird der Platz wieder frei. Gilt ab dem nächsten Film.';

  @override
  String get languageOfFile => 'Wie die Datei';

  @override
  String get homeIntro => 'Welche Reihen „Für dich“ zeigt.';

  @override
  String get homeMusicHint => 'Die neuesten Alben, sobald es Musik gibt.';

  @override
  String get aboutSource => 'Quelltext';

  @override
  String get aboutAttribution =>
      'Dieses Produkt nutzt die Schnittstelle von TMDB, ist aber weder von TMDB unterstützt noch zertifiziert. Metadaten stammen außerdem von TheTVDB, OMDb und fanart.tv, für Musik von MusicBrainz, dem Cover Art Archive, TheAudioDB und LRCLIB; bitte erwäge, dort fehlende Angaben zu ergänzen oder die Dienste zu unterstützen.';

  @override
  String get aboutLicenses => 'Lizenzen der verwendeten Bausteine';

  @override
  String get sourcesIntro =>
      'Schlüssel für die Dienste, von denen Beschreibungen, Besetzung, Bewertungen und Bilder kommen. Der Server zeigt einen Schlüssel nie wieder an.';

  @override
  String get sourceKey => 'Schlüssel (API-Key)';

  @override
  String get sourceKeyOwn => 'Eigener Schlüssel (API-Key)';

  @override
  String get sourceTvdbPin => 'PIN deines TheTVDB-Abos';

  @override
  String get sourceKeySet => 'Schlüssel eingetragen';

  @override
  String get sourceKeyMissing => 'Kein Schlüssel';

  @override
  String get sourceOk => 'Verbindung in Ordnung';

  @override
  String get sourceTmdbHint =>
      'Kostenlos unter themoviedb.org › Einstellungen › API. Beide Arten von Schlüssel gehen. Liefert deutsche Texte, Besetzung, Bilder und Trailer.';

  @override
  String get sourceTvdbHint =>
      'Für Serien. Ein Schlüssel gehört zu einem Projekt bei thetvdb.com. Verlangt er ein Abo, kommt die PIN aus deinem TheTVDB-Konto dazu.';

  @override
  String get sourceTvdbBuiltin =>
      'Für Serien. Dieser Server bringt einen Schlüssel mit; ein eigener hat Vorrang. Verlangt der Schlüssel ein Abo, kommt die PIN aus deinem TheTVDB-Konto dazu.';

  @override
  String get sourceOmdbHint =>
      'Kostenlos unter omdbapi.com. Liefert die Bewertungen von IMDb, Rotten Tomatoes und Metacritic.';

  @override
  String get sourceLanguage => 'Sprache der Texte';

  @override
  String get sourceLanguageHint =>
      'In dieser Sprache holt der Server Titel und Beschreibungen.';

  @override
  String get sourcesTest => 'Verbindung prüfen';

  @override
  String get matchingIntro =>
      'Die eigene Metadaten-Datei neben den Medien pflegen. Gesperrte Felder (Schloss unter „Metadaten bearbeiten“) ändert kein Abgleich.';

  @override
  String get matchOpenHint =>
      'Der Reihe nach prüfen: Treffer wählen, Felder anhaken, übernehmen.';

  @override
  String get taskScan => 'Alle Bibliotheken einlesen';

  @override
  String get taskFiles => 'Metadaten-Dateien schreiben';

  @override
  String get taskFilesHint =>
      'Legt für jeden Titel couchowl.json neben die Medien. Braucht Schreibrecht auf den Medienordnern.';

  @override
  String get taskRun => 'Starten';

  @override
  String get taskStarted => 'Gestartet. Den Stand zeigt „Laufende Aufgaben“.';

  @override
  String get nfoClean => 'Alte NFO-Dateien aufräumen';

  @override
  String get nfoCleanHint =>
      'Entfernt die NFO anderer Anbieter bei Titeln, die schon eine eigene Metadaten-Datei haben. Vorher siehst du die Liste.';

  @override
  String get nfoPreview => 'Vorschau';

  @override
  String get nfoNothing =>
      'Es gibt keine NFO, die eine eigene Metadaten-Datei abgelöst hat.';

  @override
  String nfoConfirmTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count NFO-Dateien entfernen?',
      one: '1 NFO-Datei entfernen?',
    );
    return '$_temp0';
  }

  @override
  String get nfoConfirmText =>
      'Die Dateien werden von der Platte gelöscht. Die Angaben stehen in den Metadaten-Dateien daneben.';

  @override
  String nfoDeleted(int deleted, int failed) {
    return '$deleted entfernt, $failed nicht löschbar.';
  }

  @override
  String get usersIntro =>
      'Jedes Konto hat seinen eigenen Stand, seine Merkliste und seine Einstellungen.';

  @override
  String get userAdd => 'Konto anlegen';

  @override
  String get userEdit => 'Konto ändern';

  @override
  String get userPasswordHint => 'Leer lassen, um es nicht zu ändern';

  @override
  String get userMayChangePassword => 'Darf das eigene Passwort ändern';

  @override
  String userDeleteConfirm(String name) {
    return 'Konto „$name“ entfernen?';
  }

  @override
  String get userDeleteHint =>
      'Stand, Merkliste und Einstellungen dieses Kontos gehen verloren.';

  @override
  String get tasksIntro => 'Arbeiten, die der Server im Hintergrund erledigt.';

  @override
  String get taskNever => 'Noch nicht gelaufen';

  @override
  String get taskCancel => 'Abbrechen';

  @override
  String get taskStopping => 'Wird abgebrochen …';

  @override
  String logTaskCancelled(String task) {
    return '„$task“ von Hand abgebrochen';
  }

  @override
  String taskRunning(int done, int total) {
    return 'Läuft: $done von $total';
  }

  @override
  String taskCurrent(String current) {
    return 'gerade: $current';
  }

  @override
  String taskSkipped(int count) {
    return '$count ausgelassen';
  }

  @override
  String taskWaiting(String source, String time) {
    return 'Wartet auf $source, geht um $time weiter';
  }

  @override
  String get taskRunningBadge => 'Läuft';

  @override
  String get taskPausedBadge => 'Pausiert';

  @override
  String get taskRunAgain => 'Erneut starten';

  @override
  String tasksRunningCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count laufen',
      one: '1 läuft',
    );
    return '$_temp0';
  }

  @override
  String tasksPausedCount(int count) {
    return '$count pausiert';
  }

  @override
  String tasksFailedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Fehler',
      one: '1 Fehler',
    );
    return '$_temp0';
  }

  @override
  String logTaskPaused(String task) {
    return '„$task“ pausiert: Tageslimit von OMDb erreicht, geht in der nächsten Nacht weiter';
  }

  @override
  String logFileTooSlow(String path) {
    return 'Übersprungen, ffmpeg brauchte zu lange: $path';
  }

  @override
  String taskProgress(int done, int total) {
    return '$done von $total';
  }

  @override
  String taskDone(int done, int skipped) {
    String _temp0 = intl.Intl.pluralLogic(
      skipped,
      locale: localeName,
      other: 'Fertig: $done erledigt, $skipped übersprungen',
      zero: 'Fertig: $done erledigt',
    );
    return '$_temp0';
  }

  @override
  String get taskRatings => 'Bewertungen aktualisieren';

  @override
  String get taskRatingsInfo =>
      'Holt für alle Titel mit Nummer die Bewertungen neu: TMDB, dazu über OMDb die von IMDb, Rotten Tomatoes und Metacritic. Titel ohne diese Werte kommen zuerst. Der kostenlose Schlüssel von OMDb reicht für 1.000 Anfragen am Tag. Am Limit hält die Aufgabe an und macht jede Nacht von selbst weiter, bis alle Titel durch sind.';

  @override
  String taskRatingsPaused(int done, int total) {
    return 'Tageslimit von OMDb erreicht: $done von $total. Weiter in der nächsten Nacht.';
  }

  @override
  String get taskYears => 'Jahre abgleichen';

  @override
  String get taskYearsInfo =>
      'Holt für alle abgeglichenen Titel das Jahr bei der Quelle. Das Jahr aus dem Ordnernamen stimmt oft nicht; der Abgleich übernimmt es seitdem immer. Läuft nach dem Update einmal von selbst; von Hand gestartet sieht sie alle Titel neu nach. Ein gesperrtes Jahr bleibt.';

  @override
  String get tasksHelpers => 'Helfer';

  @override
  String get tasksHelpersIntro =>
      'Einmalige Korrekturen; sie verschwinden in einer späteren Version wieder.';

  @override
  String get logTitle => 'Protokoll';

  @override
  String get logEmpty => 'Noch keine Einträge.';

  @override
  String get logMore => 'Ältere laden';

  @override
  String logTaskStarted(String task) {
    return '„$task“ gestartet';
  }

  @override
  String logTaskFailed(String task, String reason) {
    return '„$task“ abgebrochen: $reason';
  }

  @override
  String logFileNotDeleted(String path, String reason) {
    return 'Nicht gelöscht: $path · $reason';
  }

  @override
  String get taskRefresh => 'Alles neu laden';

  @override
  String get taskRefreshInfo =>
      'Gleicht alle abgeglichenen Titel einmal voll neu ab: Titel, Jahr, Texte, Bilder, Besetzung, Bewertungen und Folgen kommen frisch von der Quelle. Überschreibt auch gesperrte Felder; die Schlösser bleiben danach bestehen.';

  @override
  String get taskRefreshConfirm => 'Alles neu laden?';

  @override
  String get taskRefreshConfirmText =>
      'Alle abgeglichenen Titel bekommen Titel, Texte und Bilder neu von der Quelle, auch gesperrte Felder. Eigene Änderungen gehen dabei verloren. Die Aufgabe dauert bei großen Sammlungen eine Weile.';

  @override
  String get taskRefreshStart => 'Neu laden';

  @override
  String get backupIntro =>
      'Kopien der Datenbank im Ordner „backups“ neben der Datenbank. Jeden Tag entsteht eine von selbst, die letzten zehn bleiben.';

  @override
  String get backupNow => 'Jetzt sichern';

  @override
  String get backupNone => 'Noch keine Sicherung.';

  @override
  String get backupRestoreHint =>
      'Zurückspielen startet den Server neu; Docker muss ihn wieder starten (restart: unless-stopped in der Compose-Datei). Die Sicherung enthält auch die Schlüssel der Metadaten-Quellen.';

  @override
  String get err_no_key => 'Für diese Quelle ist kein Schlüssel eingetragen.';

  @override
  String get err_invalid_key => 'Die Quelle lehnt den Schlüssel ab.';

  @override
  String get err_rate_limited =>
      'Die Quelle nimmt gerade keine Anfragen mehr an: Limit erreicht. Später noch einmal.';

  @override
  String err_rate_limited_at(String source) {
    return '$source nimmt gerade keine Anfragen mehr an: Limit erreicht. Später noch einmal.';
  }

  @override
  String get err_source_unreachable => 'Die Quelle antwortet nicht.';

  @override
  String get err_invalid_value => 'Ein Wert passt nicht.';

  @override
  String get err_invalid_field => 'Dieses Feld gibt es nicht.';

  @override
  String get err_invalid_query => 'Der Suchtext ist zu lang.';

  @override
  String get err_task_running => 'Diese Aufgabe läuft schon.';

  @override
  String get err_cancelled => 'Von Hand abgebrochen.';

  @override
  String get err_not_running => 'Diese Aufgabe läuft gerade nicht.';

  @override
  String get err_not_cancellable =>
      'Diese Aufgabe lässt sich nicht abbrechen, sie ändert Dateien und Datenbank in einem Zug.';

  @override
  String get err_wrong_password => 'Das aktuelle Passwort stimmt nicht.';

  @override
  String get err_password_change_disabled =>
      'Für dieses Konto ist das Ändern des Passworts abgeschaltet.';

  @override
  String get err_cannot_demote_self =>
      'Du kannst dir die Verwalter-Rolle nicht selbst nehmen.';

  @override
  String get err_cannot_delete_self =>
      'Das eigene Konto lässt sich nicht entfernen.';

  @override
  String get err_user_not_found => 'Dieses Konto gibt es nicht mehr.';

  @override
  String get playerConverted => 'Umgewandelt';

  @override
  String get playerRepacked => 'Umgepackt';

  @override
  String get playerAudioConverted => 'Ton umgewandelt';

  @override
  String get playerQuality => 'Qualität';

  @override
  String get playerQualityOriginal => 'Original';

  @override
  String get playerNoAudio =>
      'Diese Tonspur kann der Browser nicht abspielen, und der Server kann sie nicht umwandeln.';

  @override
  String get fullscreen => 'Vollbild';

  @override
  String personPlaysHere(String role) {
    return 'spielt hier $role';
  }

  @override
  String personAs(String role) {
    return 'als $role';
  }

  @override
  String get personNothingElse => 'Kommt in deiner Bibliothek sonst nicht vor.';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'Englisch';

  @override
  String get picturesTitle => 'Bilder auswählen';

  @override
  String get picturesAll => 'Alle';

  @override
  String get picturesTextless => 'Ohne Schrift';

  @override
  String get picturesOwn => 'Eigenes Bild hochladen';

  @override
  String get picturesOwnFormats => 'JPG, PNG oder WebP';

  @override
  String get picturesCurrent => 'Aktuell';

  @override
  String get picturesYourChoice => 'Deine Auswahl';

  @override
  String get picturesPickOne => 'Wähle links ein Bild.';

  @override
  String get picturesLockNote =>
      'Das Bild wird gesperrt. Der nächste Abgleich lässt es stehen.';

  @override
  String get picturesApply => 'Cover übernehmen';

  @override
  String get picturesApplyBackdrop => 'Hintergrundbild übernehmen';

  @override
  String get picturesNone =>
      'Die Quellen haben dazu keine Bilder. Ein Abgleich mit TMDB oder TheTVDB trägt die Nummer des Titels ein.';

  @override
  String get err_image_not_loaded => 'Das Bild ließ sich nicht laden.';

  @override
  String get err_not_an_image => 'Das ist kein Bild in JPG, PNG oder WebP.';

  @override
  String get picturesSources => 'Quellen: TMDB, TheTVDB, fanart.tv';

  @override
  String get picturesSize => 'Größe';

  @override
  String get picturesSource => 'Quelle';

  @override
  String get picturesLanguage => 'Sprache';

  @override
  String personMovies(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Filmen',
      one: '1 Film',
    );
    return '$_temp0';
  }

  @override
  String personShows(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Serien',
      one: '1 Serie',
    );
    return '$_temp0';
  }

  @override
  String personAlbums(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Alben',
      one: '1 Album',
    );
    return '$_temp0';
  }

  @override
  String personWithYou(String text) {
    return 'bei dir in $text';
  }

  @override
  String get listAnd => 'und';

  @override
  String get seasonsHeading => 'Staffeln';

  @override
  String seasonEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Folgen',
      one: '1 Folge',
    );
    return '$_temp0';
  }

  @override
  String get seasonAllSeen => 'gesehen';

  @override
  String seasonSomeSeen(int seen) {
    return '$seen gesehen';
  }

  @override
  String extrasVideos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Videos',
      one: '1 Video',
    );
    return '$_temp0';
  }

  @override
  String get picturesFor => 'Für';

  @override
  String picturesBeside(String file) {
    return 'neben der Datei · $file';
  }

  @override
  String get musicRepeat => 'Wiederholen';

  @override
  String get musicCast => 'Übertragen';

  @override
  String get picturesDone => 'Fertig';

  @override
  String get playerConvertStopped =>
      'Der Server hat die Umwandlung abgebrochen. Wähle bei Qualität „Original“ oder versuche es noch einmal.';

  @override
  String get playerQualityDirect => 'direkt abgespielt';

  @override
  String get playerQualityConverted => 'wird vom Server umgewandelt';

  @override
  String get playerQualityNote =>
      'Umwandeln braucht Rechenleistung auf dem Server. Die Wahl gilt auf diesem Gerät für alle Titel.';

  @override
  String get playbackQualityHint =>
      'Wird beim Abspielen vom Server umgewandelt. „Original“ spielt die Datei direkt.';

  @override
  String get renameMenu => 'Ordner umbenennen';

  @override
  String get renameTitle => 'Ordner und Dateien umbenennen';

  @override
  String get renameIntro =>
      'Nur abgeglichene Titel. Gesehen-Stand, Fortsetzen und Downloads bleiben erhalten.';

  @override
  String get renamePatternMovies => 'Titel (Jahr)/Titel (Jahr).mkv';

  @override
  String get renamePatternShows =>
      'Serie (2005 - 2019)/Staffel 01/S01E02 - Folgentitel.mkv';

  @override
  String get renameRules =>
      'Im Namen steht nur das Werk und was die Datei von anderen unterscheidet: Fassung (Extended, Director\'s Cut …), Teil einer Folge (a, b), CD oder Disc. Weg fallen Auflösung wie [480p], Nummern wie „(1)“, doppelte Folgennummern und Punkte am Anfang. Mit um ziehen alle Dateien, die CouchOwl nutzt (Video, Untertitel, NFO, Trailer); feste Namen wie poster.jpg und couchowl.json bleiben. „?“ fällt weg, „:“ wird zu „ - “, dazu weg: < > \" / \\ | * und Punkte am Ende. Läuft eine Serie noch: (2005 - ). Was sich nicht eindeutig benennen lässt, bleibt und steht in der Liste.';

  @override
  String get renamePatternVersions =>
      'Titel (Jahr)/Titel (Jahr) - Extended.mkv';

  @override
  String get renamePatternParts => 'Staffel 01/S01E01a - Titel des Teils.mkv';

  @override
  String get renameFlat => 'Sammelordner auflösen';

  @override
  String get renameFlatOn =>
      'Filme aus Ordnern wie „Der Herr der Ringe Sammlung“ kommen direkt in die Bibliothek. Ein Sammelordner wird nur gelöscht, wenn danach nichts mehr darin liegt.';

  @override
  String get renameFlatOff =>
      'Aus: Sammelordner bleiben, nur die Titel darin werden umbenannt. Lose Filme in einem Sammelordner bekommen darin einen eigenen Ordner.';

  @override
  String renameCollectionsCount(int count) {
    return '$count Sammelordner';
  }

  @override
  String renameEmptied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Sammelordner werden leer',
      one: '1 Sammelordner wird leer',
    );
    return '$_temp0';
  }

  @override
  String get renameFilterCollections => 'Sammelordner';

  @override
  String renameMerged(int count) {
    return 'aus $count Titeln wird einer mit $count Fassungen';
  }

  @override
  String renameLeaves(String parent) {
    return 'verlässt „$parent“';
  }

  @override
  String get renameLoose => 'bekommt einen eigenen Ordner';

  @override
  String renameInto(String folder) {
    return 'kommt als Fassung zu „$folder“';
  }

  @override
  String renameCollectionsTitle(int count) {
    return 'SAMMELORDNER ($count)';
  }

  @override
  String get renameCollectionGone => 'Wird gelöscht';

  @override
  String renameCollectionGoneText(String path) {
    return '$path: danach leer';
  }

  @override
  String get renameCollectionKept => 'Bleibt';

  @override
  String renameCollectionLeft(String path, String names) {
    return '$path: darin bleibt $names';
  }

  @override
  String renameAndMore(int count) {
    return 'und $count weitere';
  }

  @override
  String renameCollectionHeld(String path, String name) {
    return '$path: bleibt, weil „$name“ sonst allein darin läge. Das Einlesen hielte den Ordner dann für den Ordner dieses Films.';
  }

  @override
  String get renameReasonDuplicate => 'Doppelt abgeglichen';

  @override
  String renameDuplicate(String title, String path, String other) {
    return '„$path“ und „$other“ sind beide auf „$title“ abgeglichen';
  }

  @override
  String get renameReasonEpisodeKept => 'Folge bleibt';

  @override
  String renameEpisodeKept(String title, String file) {
    return '$title: $file behält seinen Namen, der neue wäre schon belegt. Der Rest der Serie wird umbenannt.';
  }

  @override
  String renameConfirmCollections(int count, int gone) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Sammelordner werden aufgelöst',
      one: '1 Sammelordner wird aufgelöst',
    );
    return '$_temp0, $gone davon danach gelöscht, weil leer';
  }

  @override
  String renameConfirmMerged(int works, int titles) {
    String _temp0 = intl.Intl.pluralLogic(
      works,
      locale: localeName,
      other: '$works Filme mit mehreren Fassungen werden',
      one: '1 Film mit mehreren Fassungen wird',
    );
    return '$_temp0 zusammengelegt (aus $titles Titeln werden $works)';
  }

  @override
  String get renameConfirmFolders =>
      'Beim Zurücknehmen entstehen gelöschte leere Ordner wieder, und zusammengelegte Fassungen werden wieder eigene Titel.';

  @override
  String renameSummary(int titles, int files) {
    final intl.NumberFormat titlesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String titlesString = titlesNumberFormat.format(titles);
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);

    String _temp0 = intl.Intl.pluralLogic(
      files,
      locale: localeName,
      other: '$filesString Dateien',
      one: '1 Datei',
    );
    return '$titlesString Titel zu ändern · $_temp0';
  }

  @override
  String renameSkippedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString übersprungen';
  }

  @override
  String get renameFilterChanges => 'Nur Änderungen';

  @override
  String get renameFilterMovies => 'Filme';

  @override
  String get renameFilterShows => 'Serien';

  @override
  String get renameFilterSkipped => 'Übersprungen';

  @override
  String get renameSearch => 'Neu suchen';

  @override
  String get renameLog => 'Protokoll';

  @override
  String get renameSearching => 'Sieht die Ordner an …';

  @override
  String renameSearchingState(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Sieht die Ordner an: $doneString von $totalString';
  }

  @override
  String get renameNothing => 'Alle abgeglichenen Titel heißen schon richtig.';

  @override
  String get renameNoPlan => 'Nach einem Lauf braucht es eine neue Vorschau.';

  @override
  String renameFormerly(String old) {
    return 'bisher: $old';
  }

  @override
  String get renameCollectionStays => 'Sammelordner bleibt';

  @override
  String renameIn(String parent) {
    return 'in $parent';
  }

  @override
  String renameTagMovie(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Dateien',
      one: '1 Datei',
    );
    return 'Film · $_temp0';
  }

  @override
  String renameTagShow(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Dateien',
      one: '1 Datei',
    );
    return 'Serie · $_temp0';
  }

  @override
  String get renameExpand => 'Aufklappen';

  @override
  String get renameCollapse => 'Zuklappen';

  @override
  String renameCheck(String title) {
    return '$title umbenennen';
  }

  @override
  String renameStay(String names) {
    return 'Bleiben: $names';
  }

  @override
  String renameMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Weitere $countString anzeigen';
  }

  @override
  String renameSkippedTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'ÜBERSPRUNGEN ($countString)';
  }

  @override
  String get renameReasonSameName => 'Gleicher Name';

  @override
  String renameSameName(String title, String path) {
    return '$title: $path gibt es schon, oder zwei Titel würden so heißen';
  }

  @override
  String get renameReasonPlaying => 'Läuft gerade';

  @override
  String renamePlaying(String title) {
    return '$title wird abgespielt';
  }

  @override
  String get renameReasonNoYear => 'Jahr fehlt';

  @override
  String renameNoYear(String title) {
    return '$title hat kein Jahr';
  }

  @override
  String get renameReasonNoEnd => 'Ende unbekannt';

  @override
  String renameNoEnd(String title) {
    return '$title: Die Quelle nennt nicht, ob die Serie noch läuft';
  }

  @override
  String get renameReasonStale => 'Erst neu einlesen';

  @override
  String renameStale(String path) {
    return '$path: Die Dateien haben sich seit dem Einlesen geändert';
  }

  @override
  String get renameReasonBadName => 'Name nicht möglich';

  @override
  String renameBadName(String title) {
    return '$title: Das Einlesen übergeht Namen, die mit . @ oder # beginnen';
  }

  @override
  String get renameReasonUnmatched => 'Nicht abgeglichen';

  @override
  String renameUnmatched(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Titel, siehe';
  }

  @override
  String renameChecked(int checked, int total) {
    final intl.NumberFormat checkedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String checkedString = checkedNumberFormat.format(checked);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$checkedString von $totalString angehakt';
  }

  @override
  String get renameStart => 'Umbenennen …';

  @override
  String get renameStep2 => 'SCHRITT 2 VON 2';

  @override
  String renameConfirmTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Titel wirklich umbenennen?';
  }

  @override
  String renameConfirmCounts(int files, int folders, String libraries) {
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);
    final intl.NumberFormat foldersNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String foldersString = foldersNumberFormat.format(folders);

    String _temp0 = intl.Intl.pluralLogic(
      files,
      locale: localeName,
      other: '$filesString Dateien',
      one: '1 Datei',
    );
    String _temp1 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '$foldersString Ordner',
      one: '1 Ordner',
    );
    return '$_temp0 und $_temp1 in $libraries';
  }

  @override
  String renameConfirmSkipped(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Titel werden übersprungen';
  }

  @override
  String get renameConfirmLog =>
      'Das Protokoll hält fest, was umbenannt wurde. Unter „Protokoll“ lässt sich der ganze Lauf zurücknehmen.';

  @override
  String get renameConfirmOthers =>
      'Andere Programme, die auf dieselben Ordner zeigen, finden die Dateien danach unter neuem Namen.';

  @override
  String renameConfirmGo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Titel umbenennen';
  }

  @override
  String get renameLogIntro =>
      'Die letzten 10 Läufe. „Zurücknehmen“ gibt allen Ordnern und Dateien eines Laufs ihre alten Namen zurück.';

  @override
  String get renameBack => 'Zur Vorschau';

  @override
  String get renameRunning => 'Läuft gerade';

  @override
  String renameRunningState(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString von $totalString Titeln';
  }

  @override
  String get renameRunningHint =>
      'Steht auch unter „Laufende Aufgaben“. Bricht der Lauf ab, bleibt das Protokoll bis dorthin und lässt sich zurücknehmen.';

  @override
  String renameRunLine(int titles, int files, String user) {
    final intl.NumberFormat titlesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String titlesString = titlesNumberFormat.format(titles);
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);

    String _temp0 = intl.Intl.pluralLogic(
      files,
      locale: localeName,
      other: '$filesString Dateien',
      one: '1 Datei',
    );
    return '$user · $titlesString Titel, $_temp0';
  }

  @override
  String get renameUndo => 'Zurücknehmen …';

  @override
  String get renameUndone => 'Zurückgenommen';

  @override
  String get renameAborted => 'Abgebrochen';

  @override
  String renameMoreEntries(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString weitere Einträge',
      one: '1 weiterer Eintrag',
    );
    return '… $_temp0';
  }

  @override
  String get renameDownload => 'Als Textdatei laden';

  @override
  String renameSaved(String path) {
    return 'Gespeichert: $path';
  }

  @override
  String get renameLogNote =>
      'Zurücknehmen prüft vorher jeden Eintrag: Wurde ein Ordner seitdem verschoben, umbenannt oder gelöscht, oder ist der alte Name wieder belegt, wird er übersprungen und gemeldet. Ältere Läufe als die letzten 10 fallen weg.';

  @override
  String get renameNoRuns => 'Noch kein Lauf.';

  @override
  String renameUndoConfirmTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Titel zurücknehmen?';
  }

  @override
  String get renameUndoConfirmText =>
      'Alle Ordner und Dateien dieses Laufs bekommen ihre alten Namen zurück. Was sich seitdem geändert hat, bleibt und wird gemeldet.';

  @override
  String get renameUndoGo => 'Zurücknehmen';

  @override
  String renameUndoReport(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Titel zurückgenommen.';
  }

  @override
  String renameUndoSkipped(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Titel ließen sich nicht zurücknehmen (verschoben, gelöscht, oder der alte Name ist belegt):';
  }

  @override
  String get taskRename => 'Ordner und Dateien umbenennen';

  @override
  String get taskRenameInfo =>
      'Läuft, wenn du unter „Ordner umbenennen“ einen Lauf startest oder zurücknimmst. Starten lässt sie sich nur dort, nach Vorschau und Bestätigung.';

  @override
  String get taskCleanup => 'Bibliothek aufräumen';

  @override
  String get taskCleanupInfo =>
      'Löscht die Dateien, die du auf der Seite „Bibliothek aufräumen“ angehakt hast. Startet nur dort.';

  @override
  String taskRenameState(int done, int total, String current) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString von $totalString · $current';
  }

  @override
  String get err_plan_outdated =>
      'Die Vorschau ist veraltet. Bitte neu suchen.';
}
