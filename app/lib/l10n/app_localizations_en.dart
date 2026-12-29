// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class LEn extends L {
  LEn([String locale = 'en']) : super(locale);

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeOled => 'OLED';

  @override
  String get languageSetting => 'Language';

  @override
  String get serverAddress => 'Server address';

  @override
  String get serverAddressHint =>
      'e.g. 192.168.178.30:7070 or https://media.example.org';

  @override
  String get connect => 'Connect';

  @override
  String get username => 'Username';

  @override
  String get password => 'Password';

  @override
  String get passwordRepeat => 'Repeat password';

  @override
  String get displayName => 'Display name';

  @override
  String get login => 'Sign in';

  @override
  String get logout => 'Sign out';

  @override
  String get loginWelcome => 'Welcome back';

  @override
  String get setupTitle => 'Set up the server';

  @override
  String get setupIntro =>
      'Create the first account. It becomes the server\'s administrator.';

  @override
  String get setupCreate => 'Create account';

  @override
  String get passwordsDiffer => 'The passwords don\'t match.';

  @override
  String get fieldRequired => 'Required';

  @override
  String get changeServer => 'Change server';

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
    return 'Hello $name';
  }

  @override
  String get homeEmpty =>
      'You are connected. Movies, shows and music follow with the next stages.';

  @override
  String get roleAdmin => 'Administrator';

  @override
  String get roleUser => 'User';

  @override
  String get errorNetwork =>
      'Server unreachable. Check the address and your connection.';

  @override
  String get errorApp =>
      'An unexpected error occurred in the app. Please try again.';

  @override
  String get errorAppWeb =>
      'An unexpected error occurred in the app. Details are in the browser console (F12).';

  @override
  String errorGeneric(String code) {
    return 'Something went wrong ($code).';
  }

  @override
  String err_wrong_server(String name) {
    return 'This is not a $name.';
  }

  @override
  String get err_invalid_credentials => 'Wrong username or password.';

  @override
  String get err_too_many_attempts =>
      'Too many failed attempts. Please wait 15 minutes.';

  @override
  String get err_unauthorized => 'Please sign in again.';

  @override
  String get err_forbidden => 'You don\'t have permission for this.';

  @override
  String get err_already_exists => 'This already exists.';

  @override
  String get err_already_set_up => 'The server is already set up.';

  @override
  String get err_password_too_short =>
      'The password is too short (at least 8 characters).';

  @override
  String get err_password_too_long => 'The password is too long.';

  @override
  String get err_invalid_username => 'Invalid username.';

  @override
  String get err_network_not_allowed =>
      'The server only accepts connections from the home network or via VPN.';

  @override
  String get err_http_not_local =>
      'The app only connects without encryption (http) inside your own network. Please use https for this address.';

  @override
  String get err_invalid_server_url => 'This is not a valid server address.';

  @override
  String get err_certificate =>
      'The server\'s certificate is not valid, so the app does not connect.';

  @override
  String get loginWho => 'Who\'s watching?';

  @override
  String get loginGo => 'Go';

  @override
  String get loginOtherAccount => 'Other account';

  @override
  String get loginBackToAccounts => 'Back to accounts';

  @override
  String loginPasswordFor(String name) {
    return 'Password for $name';
  }

  @override
  String get loginSettingsTitle => 'Sign-in page';

  @override
  String get loginSettingsIntro =>
      'Accounts and the poster wall only appear on the home network or via VPN. From outside, the server always asks for username and password.';

  @override
  String get loginShowAccounts => 'Show accounts';

  @override
  String get loginShowAccountsHint =>
      'Tiles with the names of all accounts instead of typing the username';

  @override
  String get loginShowWall => 'Show poster wall';

  @override
  String get loginShowWallHint =>
      'Posters from the library as background, without titles';

  @override
  String get loginWallMaxAge => 'Poster wall: titles up to';

  @override
  String get loginWallMaxAgeHint =>
      'Titles without a known rating only appear with no limit.';

  @override
  String ageRating(int age) {
    return 'Age $age';
  }

  @override
  String get ageNoLimit => 'No limit';

  @override
  String get loginWallMinTitles => 'Poster wall from';

  @override
  String get loginWallMinTitlesHint =>
      'With fewer matching titles the background stays plain.';

  @override
  String titlesCount(int count) {
    return '$count titles';
  }

  @override
  String get back => 'Back';

  @override
  String get err_invalid_setting => 'This value is not allowed.';

  @override
  String get menuLibraries => 'Libraries';

  @override
  String get menuAccount => 'Account and settings';

  @override
  String get homeNoLibrariesAdmin =>
      'No library yet. Add one so the server reads in your movies and shows.';

  @override
  String get homeNoLibrariesUser =>
      'No library yet. The administrator has to add one first.';

  @override
  String get homeLibraryEmpty => 'Nothing has been read in here yet.';

  @override
  String get libraryAdd => 'Add library';

  @override
  String get libraryName => 'Name';

  @override
  String get libraryKind => 'Type';

  @override
  String get kindMovies => 'Movies';

  @override
  String get kindShows => 'Shows';

  @override
  String get libraryFolder => 'Folder';

  @override
  String get libraryNoFolders =>
      'The server\'s media folder contains no folders. Check the volumes in docker-compose.yml.';

  @override
  String get create => 'Add';

  @override
  String get cancel => 'Cancel';

  @override
  String get remove => 'Remove';

  @override
  String get libraryScan => 'Scan again';

  @override
  String libraryDeleteConfirm(String name) {
    return 'Remove “$name” from the server? The files on disk stay.';
  }

  @override
  String get scanRunning => 'Scanning …';

  @override
  String get scanNever => 'Not scanned yet';

  @override
  String scanSummary(int titles, int files) {
    return '$titles titles, $files files';
  }

  @override
  String scanUnrecognized(int count) {
    return '$count files not recognised';
  }

  @override
  String get scanNoFfprobe =>
      'ffprobe is missing: runtime, resolution and audio tracks are unknown.';

  @override
  String get scanErrorNotFound =>
      'Folder not found or not readable. Nothing was changed.';

  @override
  String get scanErrorEmpty =>
      'The folder is empty. Is the drive mounted? Nothing was changed.';

  @override
  String get scanErrorOther => 'The scan failed.';

  @override
  String minutes(int count) {
    return '$count min';
  }

  @override
  String seasonNumber(int number) {
    return 'Season $number';
  }

  @override
  String get specials => 'Specials';

  @override
  String episodeNumber(int number) {
    return 'Episode $number';
  }

  @override
  String get titleFiles => 'Files';

  @override
  String get mediaUnknown => 'Technical details not read yet';

  @override
  String get mediaAudio => 'Audio';

  @override
  String get mediaSubtitles => 'Subtitles';

  @override
  String get mediaNone => 'none';

  @override
  String get err_invalid_path =>
      'This folder does not exist in the media folder.';

  @override
  String get err_invalid_name =>
      'Please enter a name (100 characters at most).';

  @override
  String get err_scan_running => 'This library is being scanned right now.';

  @override
  String get err_not_found => 'This no longer exists.';

  @override
  String get navForYou => 'For you';

  @override
  String get navMusic => 'Music';

  @override
  String get navWatchlist => 'Watchlist';

  @override
  String get searchHint => 'Titles, people, songs …';

  @override
  String get todayForYou => 'Today for you';

  @override
  String get todaySub => 'from your movies and shows';

  @override
  String get play => 'Play';

  @override
  String get continueWatching => 'Continue watching';

  @override
  String get edit => 'Edit';

  @override
  String get musicMatching => 'Music to match';

  @override
  String get musicMatchingSub => 'from your collection';

  @override
  String get tagNew => 'New';

  @override
  String get trailer => 'Trailer';

  @override
  String get tabOverview => 'Overview';

  @override
  String get tabCast => 'Cast';

  @override
  String get tabChapters => 'Chapters';

  @override
  String get tabExtras => 'Extras';

  @override
  String similarTo(String title) {
    return 'More like $title';
  }

  @override
  String get playback => 'Playback';

  @override
  String get playbackVersion => 'Version';

  @override
  String get subtitlesOff => 'Off';

  @override
  String get details => 'Details';

  @override
  String get director => 'Director';

  @override
  String get studio => 'Studio';

  @override
  String get detailFile => 'File';

  @override
  String get sources => 'Sources';

  @override
  String get comingLater => 'Coming with a later stage';

  @override
  String hoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String get watchlistAdd => 'Add to watchlist';

  @override
  String get markSeen => 'Mark as watched';

  @override
  String get editMetadata => 'Edit metadata';

  @override
  String get moreInfo => 'More info';

  @override
  String get moreActions => 'More actions';

  @override
  String get ratingFromNfo => 'NFO';

  @override
  String get unknownValue => '–';

  @override
  String get settings => 'Settings';

  @override
  String get sectionPersonal => 'Personal';

  @override
  String get navAccount => 'Account';

  @override
  String get navCustomizeHome => 'Customise home';

  @override
  String get sectionLibrary => 'Library';

  @override
  String get navMetadataSources => 'Metadata sources';

  @override
  String get navMatching => 'Matching & locks';

  @override
  String get sectionServer => 'Server';

  @override
  String get navUsers => 'Users';

  @override
  String get navTasks => 'Running tasks';

  @override
  String get navBackup => 'Backup';

  @override
  String get navAbout => 'About';

  @override
  String get appearanceIntro =>
      'Applies to this device. Same on all devices: switch on below.';

  @override
  String get colorScheme => 'Colour scheme';

  @override
  String get schemeSystem => 'Like the system';

  @override
  String get schemeOled => 'OLED (true black)';

  @override
  String get colorFromTitle => 'Colour from the title';

  @override
  String get colorFromTitleHint =>
      'Pages take their colour from the cover and backdrop of the selected title';

  @override
  String get glowStrength => 'Glow strength';

  @override
  String get glowStrengthHint => 'Automatically weak with OLED';

  @override
  String get fixedAccent => 'Fixed accent colour';

  @override
  String get fixedAccentHint => 'Used when “Colour from the title” is off';

  @override
  String get sameOnAllDevices => 'Same appearance on all devices';

  @override
  String get sameOnAllDevicesHint => 'Synchronised through the server';

  @override
  String get languageHint => 'Language of the app on this device';

  @override
  String accentName(int number) {
    return 'Accent colour $number';
  }

  @override
  String showSeasons(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show · $count seasons',
      one: 'Show · 1 season',
    );
    return '$_temp0';
  }

  @override
  String get randomEpisode => 'Random episode';

  @override
  String episodesSeen(int seen, int total) {
    return '$seen of $total episodes watched';
  }

  @override
  String get markSeasonSeen => 'Mark season as watched';

  @override
  String episodeShort(int number) {
    return 'E$number';
  }

  @override
  String get filterAll => 'All';

  @override
  String get filterUnseen => 'Unwatched';

  @override
  String get filterGenre => 'Genre';

  @override
  String get filterDecade => 'Decade';

  @override
  String decadeName(String decade) {
    return '${decade}s';
  }

  @override
  String get filterNoMetadata => 'No metadata';

  @override
  String sortBy(String order) {
    return 'Sort: $order';
  }

  @override
  String get sortAdded => 'recently added';

  @override
  String get sortTitle => 'title A–Z';

  @override
  String get sortYear => 'year, newest first';

  @override
  String get libraryNoMatch => 'No title matches this selection.';

  @override
  String jumpToLetter(String letter) {
    return 'Jump to $letter';
  }

  @override
  String get navSearch => 'Search';

  @override
  String newIn(String kind) {
    return 'New in $kind';
  }

  @override
  String countMovies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count movies',
      one: '1 movie',
    );
    return '$_temp0';
  }

  @override
  String countShows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shows',
      one: '1 show',
    );
    return '$_temp0';
  }

  @override
  String get sortAndView => 'Sort and view';

  @override
  String get castToTv => 'Play on TV';

  @override
  String get watchlistShort => 'Save';

  @override
  String get seenShort => 'Seen';

  @override
  String get allSeen => 'All seen';

  @override
  String get subtitlesShort => 'Subs off';

  @override
  String get playerPaused => 'Paused';

  @override
  String get playerDirect => 'Direct';

  @override
  String get back10 => 'Back 10 seconds';

  @override
  String get forward10 => 'Forward 10 seconds';

  @override
  String get pause => 'Pause';

  @override
  String get audioAndSubs => 'Audio and subtitles';

  @override
  String get lockScreen => 'Lock screen';

  @override
  String get playerError => 'This file cannot be played here.';

  @override
  String get playerErrorWeb =>
      'A browser only plays the formats it knows. The app for phone and tablet plays this file.';

  @override
  String get resume => 'Resume';

  @override
  String continueEpisode(int season, int episode) {
    return 'Continue S$season E$episode';
  }

  @override
  String episodeLabel(int season, int episode) {
    return 'S$season · E$episode';
  }

  @override
  String episodeQuoted(int number, String name) {
    return 'E$number “$name”';
  }

  @override
  String trackNumber(int number) {
    return 'Track $number';
  }

  @override
  String get trackAuto => 'Automatic';

  @override
  String get statusSeen => 'Seen';

  @override
  String get statusNext => 'Up next';

  @override
  String timeLeft(String time) {
    return '$time left';
  }

  @override
  String get watchlistRemove => 'Remove from watchlist';

  @override
  String get markUnseen => 'Mark as unseen';

  @override
  String countTitles(int count) {
    return '$count titles';
  }

  @override
  String get watchlistEmpty =>
      'Your watchlist is empty. Use the plus on a title\'s page to add it.';

  @override
  String get markSeasonUnseen => 'Mark season as unseen';

  @override
  String get allUnseen => 'All unseen';

  @override
  String get err_invalid_position => 'The position could not be saved.';
}
