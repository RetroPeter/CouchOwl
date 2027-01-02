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
  String get librariesIntro =>
      'The folders the server reads. Rescan picks up new and changed files.';

  @override
  String removeFromContinue(String title) {
    return 'Remove $title from Continue watching';
  }

  @override
  String playerEndsAt(String time) {
    return 'Ends at $time';
  }

  @override
  String get aspectAuto => 'Automatic';

  @override
  String get aspectFill => 'Fill';

  @override
  String get aspectStretch => 'Stretch';

  @override
  String get playerAspect => 'Aspect ratio';

  @override
  String get playerSpeed => 'Speed';

  @override
  String get playerRepeat => 'Repeat';

  @override
  String get repeatOff => 'Off';

  @override
  String get repeatOn => 'Repeat title';

  @override
  String get playerInfo => 'Playback info';

  @override
  String get infoWay => 'Path';

  @override
  String get infoPicture => 'Picture';

  @override
  String get infoSound => 'Sound';

  @override
  String get infoContainer => 'Container';

  @override
  String get infoBuffered => 'Loaded ahead';

  @override
  String seconds(int count) {
    return '$count s';
  }

  @override
  String get chapterPrevious => 'Previous chapter';

  @override
  String get chapterNext => 'Next chapter';

  @override
  String get syncPlay => 'SyncPlay';

  @override
  String get favorite => 'Favourite';

  @override
  String get airPlay => 'AirPlay';

  @override
  String get infoSpeed => 'Currently loading at';

  @override
  String get infoBitrate => 'Film needs on average';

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
      'When the buffer is full the player stops loading, so this shows little. The value is telling right after starting or after a jump. If it stays below what the film needs, the connection is not fast enough.';

  @override
  String personBorn(String date) {
    return '* $date';
  }

  @override
  String personAge(int years) {
    return '$years years';
  }

  @override
  String personDied(String date) {
    return '† $date';
  }

  @override
  String personDiedAge(int years) {
    return 'aged $years';
  }

  @override
  String get personNoBio => 'No biography available';

  @override
  String get personMore => 'Read more';

  @override
  String get personLess => 'Less';

  @override
  String get personSource => 'Source: TMDB';

  @override
  String get unlockScreen => 'Unlock';

  @override
  String get infoDecoder => 'Picture decoded by';

  @override
  String decoderHardware(String name) {
    return 'Graphics chip ($name)';
  }

  @override
  String get decoderSoftware => 'Processor';

  @override
  String get infoDropped => 'Dropped frames';

  @override
  String get musicRepeatAll => 'Repeat all';

  @override
  String get musicRepeatOne => 'Repeat track';

  @override
  String get musicNoLyrics => 'No lyrics available';

  @override
  String get playlistNew => 'New playlist';

  @override
  String get playlistRename => 'Rename';

  @override
  String get playlistDelete => 'Delete playlist';

  @override
  String get playlistName => 'Name';

  @override
  String get playlistAdded => 'Added to playlist';

  @override
  String get playlistAddTo => 'Add to playlist';

  @override
  String get playlistEmpty =>
      'No tracks yet. Add them from the menu on a track in an album.';

  @override
  String playlistDeleteConfirm(String name) {
    return 'Delete “$name”? The tracks themselves stay.';
  }

  @override
  String get musicFavorites => 'Favourite songs';

  @override
  String get musicFavoritesEmpty =>
      'No favourite songs yet. Tap the heart while listening.';

  @override
  String get musicFavoriteAdd => 'Add to favourite songs';

  @override
  String get musicFavoriteRemove => 'Remove from favourite songs';

  @override
  String get favorites => 'Favourites';

  @override
  String get backupRestore => 'Restore';

  @override
  String backupRestoreConfirm(String date) {
    return 'Restore the backup from $date?';
  }

  @override
  String get backupRestoreText =>
      'Everything since this backup is lost: accounts, watched, edits. The current state is backed up first. Then the server restarts; anyone who signed in since the backup signs in again.';

  @override
  String get backupRestoring =>
      'The server is restoring the backup and restarting. This takes a moment.';

  @override
  String get transcodeSoftwareHint =>
      'The server converts without a graphics unit. Up to 1080p usually runs smoothly, 4K hardly. Files that play directly are not affected. A graphics unit (Intel, AMD, NVIDIA) in the server makes it faster.';

  @override
  String bufferOnDevice(int gb) {
    return '$gb GB on the device';
  }

  @override
  String get plotHeading => 'Plot';

  @override
  String castShowAll(int count) {
    return 'Show all $count';
  }

  @override
  String get aboutShow => 'About the show';

  @override
  String get tabEpisodes => 'Episodes';

  @override
  String episodeLong(int season, int episode) {
    return 'Season $season · Episode $episode';
  }

  @override
  String get episodeNoPlot => 'No description available';

  @override
  String get fromStart => 'From the start';

  @override
  String get parentalHeading => 'Parental controls';

  @override
  String get parentalMaxAge => 'Highest age rating';

  @override
  String get parentalMaxAgeHint =>
      'Titles above it stay hidden for this account: in lists, search and home';

  @override
  String get parentalUnrated => 'Titles without rating';

  @override
  String get parentalUnratedHint => 'When no age rating is known';

  @override
  String get parentalUnratedShow => 'Show';

  @override
  String get parentalUnratedHide => 'Hide';

  @override
  String get skipIntro => 'Skip intro';

  @override
  String get skipCredits => 'Skip credits';

  @override
  String nextEpisodeIn(int seconds) {
    return 'Next episode in $seconds s';
  }

  @override
  String get playNow => 'Play now';

  @override
  String get skipHeading => 'Intro and credits';

  @override
  String get skipIntroHint => 'Show a button, skip automatically or off';

  @override
  String get skipCreditsHint => 'For movies and the last episode';

  @override
  String get skipButton => 'Show button';

  @override
  String get skipAuto => 'Skip automatically';

  @override
  String get skipOff => 'Off';

  @override
  String get nextHeading => 'Next episode';

  @override
  String get nextCountdown => 'Countdown';

  @override
  String get nextCountdownHint => 'How long the card waits during the credits';

  @override
  String secondsShort(int seconds) {
    return '$seconds s';
  }

  @override
  String get segmentsHeading => 'Intro detection';

  @override
  String get segmentsSchedule => 'Check shows';

  @override
  String get segmentsScheduleHint =>
      'Runs at night in the background; chapters first, then comparing the theme music';

  @override
  String dailyAt(int hour) {
    return 'Daily at $hour:00';
  }

  @override
  String get taskThumbs => 'Shrink posters';

  @override
  String get taskSegments => 'Find intros and credits';

  @override
  String recBecause(String title) {
    return 'Because you watched “$title”';
  }

  @override
  String get recBecauseHint => 'Similar genre, cast and director';

  @override
  String recWith(String name) {
    return 'More with $name';
  }

  @override
  String get recWithHint => 'from your collection';

  @override
  String get recStale => 'Not watched in a while';

  @override
  String get recStaleHint => 'started, left for weeks';

  @override
  String get navMore => 'More settings';

  @override
  String get moreIntro => 'Watched threshold, downloads, app and music.';

  @override
  String get seenAt => 'Mark as watched from';

  @override
  String get seenAtHint => 'After that the title leaves “Continue watching”';

  @override
  String get downloadsAppOnly => 'Downloads (app only)';

  @override
  String get downloadsWifiOnly => 'Download on Wi-Fi only';

  @override
  String get downloadsWifiOnlyHint => 'Downloads pause on mobile data';

  @override
  String get downloadsLimit => 'Use at most';

  @override
  String get downloadsLimitHint =>
      'New downloads wait once the limit is reached';

  @override
  String get appHeading => 'App';

  @override
  String get language => 'Language';

  @override
  String get textSize => 'Text size';

  @override
  String get reduceMotion => 'Reduce motion';

  @override
  String get reduceMotionHint => 'No transitions or fades';

  @override
  String get normalize => 'Normalize volume';

  @override
  String get normalizeHint => 'Uses ReplayGain from the Picard tags';

  @override
  String get normalizeTrack => 'Per track';

  @override
  String get normalizeAlbum => 'Per album';

  @override
  String get navUserDefaults => 'Defaults for new users';

  @override
  String get userDefaultsIntro =>
      'Applied when an account is created. Each account can be changed afterwards.';

  @override
  String get rightsHeading => 'Permissions';

  @override
  String get userMayDownload => 'May download';

  @override
  String get upNext => 'Up next';

  @override
  String get upNextHint => 'next episodes of shows you started';

  @override
  String get recommendations => 'Recommendations';

  @override
  String get recommendationsHint => 'Because you watched …';

  @override
  String newIn(String kind) {
    return 'New in $kind';
  }

  @override
  String get homeBackground => 'Background';

  @override
  String get backgroundPlain => 'Plain';

  @override
  String get backgroundWall => 'Poster wall';

  @override
  String get backgroundTitle => 'From the title';

  @override
  String get backgroundCustom => 'Own image';

  @override
  String get backgroundCustomHint => 'JPG, PNG or WebP, scaled down to 2560 px';

  @override
  String get chooseImage => 'Choose image';

  @override
  String get backgroundDim => 'Darken';

  @override
  String get backgroundDimHint => 'Keeps text and tiles readable';

  @override
  String get backgroundBlur => 'Blur';

  @override
  String get backgroundTitleHint =>
      '“From the title” uses the backdrop of the title at the top of “Continue watching”.';

  @override
  String get homeRowsHeading => 'Rows · drag to sort';

  @override
  String get serverHeading => 'Server';

  @override
  String get serverName => 'Server name';

  @override
  String get serverNameHint =>
      'In the app, the browser tab and on the sign-in page';

  @override
  String get loginBackgroundHint => 'Poster wall, own image or plain';

  @override
  String get greetingHeading => 'Greeting';

  @override
  String get greeting => 'Text';

  @override
  String get greetingHint => 'Leave empty for “Who is watching?”';

  @override
  String get asBefore => 'As before';

  @override
  String get avatarHeading => 'Account picture';

  @override
  String get avatarHint => 'Shown on the sign-in page and at the top right.';

  @override
  String get avatarPhoto => 'Choose photo';

  @override
  String get avatarChoose => 'Or pick one';

  @override
  String get avatarInitials => 'Initials';

  @override
  String get avatarInitialsHint => 'The last one shows your initials.';

  @override
  String get avatarCrop => 'Crop picture';

  @override
  String get avatarCropHint => 'Drag to move, pinch or use the slider to zoom';

  @override
  String get avatarZoom => 'Zoom';

  @override
  String get avatarApply => 'Apply';

  @override
  String get download => 'Download';

  @override
  String get downloaded => 'Downloaded';

  @override
  String get downloadFailed => 'Failed';

  @override
  String downloadSeason(int season, String size) {
    return 'Download season $season · $size';
  }

  @override
  String downloadSeasonLoading(int season, int done, int total, int percent) {
    return 'Downloading season $season · $done of $total episodes · $percent %';
  }

  @override
  String get downloads => 'Downloads';

  @override
  String downloadsUsed(String size) {
    return '$size used';
  }

  @override
  String downloadsFree(String size) {
    return '$size free on the device';
  }

  @override
  String get downloadsRemoveAll => 'Delete all';

  @override
  String get downloadsRemoveAllText =>
      'All downloads are deleted from the device. Nothing changes on the server.';

  @override
  String get downloadsOffline =>
      'No server reachable: you only see what is on the device. Watched progress is sent once the server is back.';

  @override
  String get downloadsEmpty =>
      'Nothing downloaded yet. Download movies and episodes on their page.';

  @override
  String get downloadWaiting => 'Waiting';

  @override
  String get downloadPaused => 'Paused';

  @override
  String downloadOf(String done, String total) {
    return '$done of $total';
  }

  @override
  String get segmentsRunNow => 'Check now';

  @override
  String get segmentsRunNowHint =>
      'Searches new and changed episodes right away; takes a while on a NAS';

  @override
  String get castNone => 'No cast available';

  @override
  String get musicEnd => 'Stop music';

  @override
  String skippedTitle(String name) {
    return 'Not scanned: $name';
  }

  @override
  String get skipUnreadable =>
      'Not readable – check the user\'s read permissions';

  @override
  String get skipBadName =>
      'Name not readable (characters not stored as UTF-8)';

  @override
  String get skipNoVideo => 'No video found';

  @override
  String get skipDisc => 'DVD or Blu-ray folder, cannot be played';

  @override
  String get skipIso => 'ISO image, not played (please convert to MKV)';

  @override
  String get skipTooDeep => 'Nested too deeply';

  @override
  String get skipLooseFile => 'Not inside a show folder';

  @override
  String get skipNoEpisode => 'Season and episode not recognised';

  @override
  String get fieldLogo => 'Logo';

  @override
  String get logoRemove => 'Remove logo';

  @override
  String get logoHint =>
      'Checkered means transparent. A “logo.png” or “clearlogo.png” in the title\'s folder (as with other providers) is read when scanning and comes before a downloaded logo. One picked here comes before both.';

  @override
  String get picturesApplyLogo => 'Use logo';

  @override
  String get libraryEdit => 'Edit';

  @override
  String libraryEditTitle(String name) {
    return 'Edit library · $name';
  }

  @override
  String get libraryGeneral => 'General';

  @override
  String get autoMatchTab => 'Automatic matching';

  @override
  String get autoSectionAuto => 'Automatic';

  @override
  String get autoEnabled => 'Match after every scan';

  @override
  String get autoEnabledHint =>
      'Only new titles and titles that were never matched';

  @override
  String get autoById => 'Titles with an ID from the NFO';

  @override
  String get autoByIdHint => 'No search, always counts as certain';

  @override
  String get autoSearch => 'Search titles without an ID';

  @override
  String get autoSearchHint => 'By name and year from the folder, with points';

  @override
  String get autoSectionSources => 'Sources';

  @override
  String get autoTmdbHint => 'Asked first';

  @override
  String get autoTvdbHint => 'For shows, when TMDB finds nothing certain';

  @override
  String get autoSectionSafety => 'Safety';

  @override
  String get autoMin => 'Minimum score';

  @override
  String get autoMinHint => 'Nothing below this is applied';

  @override
  String get autoLead => 'Lead over the second match';

  @override
  String get autoLeadHint => 'Otherwise you decide in “Review matches”';

  @override
  String autoLeadValue(int count) {
    return '$count percentage points';
  }

  @override
  String get autoInfoTitle => 'How “matches” is scored';

  @override
  String get autoPointsIntro =>
      'Every match from a source gets points, at most 100:';

  @override
  String get autoPointTitle => 'Same title (ignoring case, punctuation, “The”)';

  @override
  String get autoPointSimilar => 'Similar title (e.g. subtitle missing)';

  @override
  String get autoPointYear => 'Same year';

  @override
  String get autoPointYearNear => 'Year ±1';

  @override
  String get autoPointOriginal =>
      'Same original title (or unknown here and same title)';

  @override
  String get autoPointLength =>
      'Movie: runtime ±5 min · Show: same number of seasons';

  @override
  String get autoPointId => 'ID from the NFO (TMDB, IMDb, TVDB)';

  @override
  String get autoPointIdValue => 'instantly 100';

  @override
  String get autoExample =>
      'Example: folder “The X Files - The Movie (1998)”\n1. “The X Files – The Movie”, 1998: title 40 + year 25 + original title 15 + runtime 10 = 90\n2. “The X Files – I Want to Believe”, 2008: similar title 20 = 20\n90 is above the minimum of 80 and 70 percentage points ahead of the second match: applied.\n\nLead: If two matches are close (e.g. a remake with the same title), CouchOwl doesn\'t decide on its own. The title goes to “Review matches”.';

  @override
  String get autoSectionFields => 'What is applied';

  @override
  String get autoFieldCast => 'Cast and crew';

  @override
  String get fieldGenres => 'Genres';

  @override
  String get autoFieldSeasons => 'Season images';

  @override
  String get autoFieldEpisodeNames => 'Episode names';

  @override
  String get autoFieldEpisodePlots => 'Episode descriptions';

  @override
  String get autoFieldEpisodeImages => 'Episode images';

  @override
  String get autoFieldMore => 'More details';

  @override
  String get autoMoreHint =>
      'Original title, year, runtime, release date, studios, tagline';

  @override
  String get autoTitleHint => 'A title from the folder name counts as empty';

  @override
  String get autoProtection =>
      'Only empty fields are filled. What comes from another provider\'s NFO stays. Fields changed by hand or locked are never touched. A title that was matched before is not matched again.';

  @override
  String get reviewTitle => 'Review matches';

  @override
  String get reviewIntro =>
      'All titles and albums not yet matched with confidence – from automatic matching and without any details. None of them were changed.';

  @override
  String get reviewUnsure => 'Uncertain';

  @override
  String get reviewNone => 'No match';

  @override
  String get reviewNever => 'Never match';

  @override
  String get reviewAllLibraries => 'All libraries';

  @override
  String get reviewEmpty => 'Nothing to review.';

  @override
  String get reviewFoot =>
      '“Choose another” opens the match list, for albums the album search. “Never match” excludes the title or album from automatic matching; matching by hand still works. Tap a picture (your own or the suggestion) to see it large.';

  @override
  String get reviewReasonClose => 'Two matches close together';

  @override
  String get reviewReasonNoYear => 'No year in the folder name';

  @override
  String get reviewReasonBelowMin => 'Below the minimum score';

  @override
  String get reviewReasonPart => 'Only the title after the dash matches';

  @override
  String get reviewReasonNone => 'No match at TMDB and TVDB';

  @override
  String get reviewAllowAgain => 'Match again';

  @override
  String get reviewAccept => 'Correct';

  @override
  String get reviewOther => 'Choose another';

  @override
  String get reviewOtherShort => 'Another';

  @override
  String get reviewSearch => 'Search yourself';

  @override
  String get reviewNeverMatch => 'Never match';

  @override
  String get reviewNoSuggestion => 'No suggestion';

  @override
  String reviewSeasons(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seasons',
      one: '1 season',
    );
    return '$_temp0';
  }

  @override
  String get taskAutoMatch => 'Match automatically';

  @override
  String get mixesDaily => 'changes every day';

  @override
  String get mixGenreKicker => 'Mix';

  @override
  String mixGenreTitle(String genre) {
    return 'Mix: $genre';
  }

  @override
  String mixGenreSub(int count) {
    return '$count tracks · your favourite genre';
  }

  @override
  String get mixOftenKicker => 'Played often';

  @override
  String get mixOftenTitle => 'Your heavy rotation';

  @override
  String mixOftenSub(int count) {
    return '$count tracks · last 90 days';
  }

  @override
  String get mixOldKicker => 'Not played in a while';

  @override
  String get mixOldTitle => 'Rediscover';

  @override
  String mixOldSub(int count) {
    return '$count tracks · not played for 2 months';
  }

  @override
  String get mixNewKicker => 'Discover';

  @override
  String get mixNewTitle => 'Never played';

  @override
  String mixNewSub(int count) {
    return '$count tracks from albums you have never played';
  }

  @override
  String get imageCacheHeading => 'Images';

  @override
  String get imageCache => 'Keep images on this device';

  @override
  String get imageCacheHint =>
      'Posters and images appear instantly, even after a restart. New images from the server still arrive.';

  @override
  String get imageCacheOff => 'Off';

  @override
  String imageCacheUsed(int mb) {
    return 'In use: $mb MB';
  }

  @override
  String get imageCacheClearHint =>
      'Deletes the kept images; they load again next time.';

  @override
  String get imageCacheClear => 'Clear';

  @override
  String get explanation => 'Explanation';

  @override
  String get taskScanInfo =>
      'Looks for new, changed and missing files in all libraries and reads the NFO files. Afterwards, automatic matching and poster shrinking start on their own.';

  @override
  String get taskAutoMatchInfo =>
      'Fetches details from TMDB, TheTVDB and OMDb for titles that are not matched yet: by a known ID or by a search with points. Only fills empty fields. Anything not certain enough goes to “Review matches”. Then the albums: with the Picard ID or a clear match at MusicBrainz; uncertain ones are left for matching by hand. Runs on its own after every scan.';

  @override
  String get taskFilesInfo =>
      'Puts a couchowl.json next to the media for every title, so the details survive a new setup. Needs write access to the media folders; it fails for folders mounted read-only (:ro).';

  @override
  String get taskSegmentsInfo =>
      'Finds intros and credits so the app can skip them: first by chapter names, otherwise for shows by the sound of neighbouring episodes. Runs on its own every night at the set hour.';

  @override
  String get taskThumbsInfo =>
      'Stores posters and backdrops in tile sizes in the data folder so the library and home page load faster. The originals stay untouched. Runs on its own after every scan.';

  @override
  String get libraryShowPoster => 'Cover on the title page';

  @override
  String get libraryShowPosterHint =>
      'Shows the cover next to the box with title and plot.';

  @override
  String get userPasswordMissing => 'Please set a password.';

  @override
  String aboutCoffee(String name) {
    return 'If you want to support the project, I’m happy about a coffee. $name stays free of charge and free software.';
  }

  @override
  String get aboutLicence =>
      'Free software under the GNU Affero General Public License, version 3.';

  @override
  String get aboutReport => 'Report a problem';

  @override
  String get aboutNotesTitle => 'Intended use and notes';

  @override
  String get aboutNote1Title => '1. What CouchOwl is for.';

  @override
  String get aboutNote1Text =>
      'Your own movies, shows and music on your own server – to watch and listen in the app and in the browser.';

  @override
  String get aboutNote2Title => '2. Content.';

  @override
  String get aboutNote2Text =>
      'Meant for your own media, lawfully acquired or created by you. Descriptions, images and lyrics from TMDB, TheTVDB, OMDb, fanart.tv, MusicBrainz, TheAudioDB and LRCLIB belong to their rights holders and are for private use only.';

  @override
  String get aboutNote3Title => '3. Operation.';

  @override
  String get aboutNote3Text =>
      'Meant for the home network or access via VPN. Anyone who exposes the server directly to the internet is responsible for securing and updating it.';

  @override
  String get aboutNote4Title => '4. Back up your data.';

  @override
  String get aboutNote4Text =>
      'Regularly back up the server’s data folder (database, images, backups) to another drive as well. CouchOwl only reads the media folders; it needs write access there only for its own metadata files.';

  @override
  String get aboutNote5Title => '5. Open source.';

  @override
  String get aboutNote5Text =>
      'Provided free of charge and outside of any business activity; the source code is public.';

  @override
  String get aboutNote6Title => '6. Contact.';

  @override
  String get aboutNote6Text =>
      'Please report bugs and security issues via “Report a problem” on GitHub.';

  @override
  String get privacyTitle => 'Privacy';

  @override
  String get privacy1 =>
      'The app only talks to your server, unencrypted over http only in the local network, otherwise only over https. It sends no data to the developer and contains no ads, no analytics and no crash reports.';

  @override
  String get privacy2 =>
      'The device stores the sign-in in the system’s protected storage, settings, cached images and downloaded movies, episodes and music. Settings meant for all devices are stored with your account on the server.';

  @override
  String get privacyWeb =>
      'In the browser, sign-in, settings and cached images are kept in your browser’s local storage. Everything else comes from your server; the browser loads nothing from other hosts. There are no cookies, no ads and no analytics.';

  @override
  String get privacy3 =>
      'The server’s operator, usually you, is responsible for the data on the server. The server only sends requests to the metadata sources: TMDB, TheTVDB, OMDb and fanart.tv (a movie’s title, year or ID and your key), for music MusicBrainz, Cover Art Archive, TheAudioDB and LRCLIB (album, artist and track name), and downloads images from there. The music sources can be switched off one by one.';

  @override
  String get privacy4 =>
      'For every sign-in and every failed attempt, the server writes the user name and IP address to its log. The entries are kept as long as Docker keeps the container log.';

  @override
  String get imprintTitle => 'Legal notice';

  @override
  String get imprintProvider =>
      'Provider of the software and responsible for the content';

  @override
  String get imprintCountry => 'Germany';

  @override
  String get logoInsteadOfTitle => 'Logo instead of title text';

  @override
  String get logoInsteadOfTitleHint =>
      'If a movie or show has a logo, the title page shows it instead of the name. Without a logo, the text stays.';

  @override
  String get qualityBadge => 'Resolution on the covers';

  @override
  String get qualityBadgeHint =>
      'Shows HD or 4K at the top left of film and show covers.';

  @override
  String get trailerViaYoutube =>
      'Playback via YouTube (youtube-nocookie.com).';

  @override
  String get trailerViaYoutubeLoad =>
      'Playback via YouTube (youtube-nocookie.com). Nothing is loaded until you press play.';

  @override
  String get trailerViaYoutubePhone =>
      'Playback via YouTube. Rotate for full screen.';

  @override
  String get trailerOpenYoutube => 'Open on YouTube';

  @override
  String get trailerPlay => 'Play trailer';

  @override
  String get trailerBlockedTitle => 'This trailer may only play on YouTube';

  @override
  String get trailerBlockedText =>
      'The uploader has blocked embedding in other apps.';

  @override
  String get trailerMissingTitle => 'This trailer can’t be played here';

  @override
  String get trailerMissingText =>
      'YouTube reports that the video is unavailable.';

  @override
  String get trailersTitle => 'Trailers';

  @override
  String get trailersIntro =>
      'What the “Trailer” button on the title page plays. Applies to all users. If a title has none of these, the button disappears.';

  @override
  String get trailersLocal => 'Local trailers';

  @override
  String get trailersLocalHint =>
      'Videos in a “Trailer” or “Trailers” folder next to the movie, or files whose name ends in “-trailer” (e.g. “Alien (1979)-trailer.mkv”). A local trailer takes priority over YouTube.';

  @override
  String get trailersYoutube => 'YouTube trailers';

  @override
  String get trailersYoutubeHint =>
      'The trailer from the metadata plays in YouTube’s embedded player (youtube-nocookie.com). Nothing is loaded until you press play.';

  @override
  String get subtitleAppOnly => 'Image subtitle file: app only';

  @override
  String multiFileLink(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count titles with several files',
      one: '1 title with several files',
    );
    return '$_temp0';
  }

  @override
  String multiFileTitle(String name) {
    return 'Several files in “$name”';
  }

  @override
  String get libraryCreateHint =>
      'Everything here can be changed later under “Edit library”.';

  @override
  String get libraryCreateHintShort =>
      'Can be changed later under “Edit library”.';

  @override
  String get libraryCreateAndScan => 'Create and scan';

  @override
  String get libraryDisplay => 'Display';

  @override
  String get reviewReasonUntried => 'Never matched, no details';

  @override
  String reviewOpenTitles(int count) {
    return '$count open';
  }

  @override
  String get reviewOneByOne => 'Match one by one';

  @override
  String get reviewReasonNoneAlbum => 'No match at MusicBrainz and TheAudioDB';

  @override
  String get reviewKindMovie => 'MOVIE';

  @override
  String get reviewKindShow => 'SHOW';

  @override
  String get reviewKindAlbum => 'ALBUM';

  @override
  String get kindMusic => 'Music';

  @override
  String get autoEnabledHintMusic =>
      'Only new albums and albums that were never matched';

  @override
  String get autoByIdMusic => 'Albums with a MusicBrainz ID in their tags';

  @override
  String get autoSearchMusic => 'Search albums without an ID';

  @override
  String get autoSearchHintMusic =>
      'By album, artist, year and number of tracks, with points';

  @override
  String get autoMusicbrainzHint => 'Albums: asked first';

  @override
  String get autoAudiodbHint =>
      'Albums when MusicBrainz finds nothing certain; artist texts and photos';

  @override
  String get autoFanartHint => 'Artist backgrounds and logos';

  @override
  String get autoFieldArtistInfo => 'Artist details';

  @override
  String get autoFieldArtistInfoHint => 'Photo, text, background, logo';

  @override
  String get autoProtectionMusic =>
      'Only empty fields are filled. Album name, artist and track names are only taken over when matching by hand. Details changed by hand are never touched. An album that is already matched is not matched again.';

  @override
  String get autoPointAlbum =>
      'Album equal (ignoring case, punctuation, “The”)';

  @override
  String get autoPointAlbumSimilar =>
      'Album similar (e.g. an addition is missing)';

  @override
  String get autoPointArtist => 'Artist equal';

  @override
  String get autoPointArtistStart => 'Artist: same beginning';

  @override
  String get autoPointTracks => 'Same number of tracks';

  @override
  String get autoPointTracksNear => 'Number of tracks off by up to 2';

  @override
  String get autoPointMbid => 'Same MusicBrainz ID as in the tags';

  @override
  String get scanWaiting =>
      'Waiting until another library has finished scanning …';

  @override
  String scanWaitingFor(String name) {
    return 'Waiting until “$name” has finished scanning …';
  }

  @override
  String get sourcesMovies => 'Films and shows';

  @override
  String get sourcesMusic => 'Music';

  @override
  String get sourceFanartHint =>
      'High-quality logos, backgrounds and posters, also for older and German titles. For music: artist backgrounds and logos. Free key at fanart.tv.';

  @override
  String get sourceMusicbrainzHint =>
      'Album, artist, year, track list and high-resolution covers (Cover Art Archive). No key; at most one request per second, so the first match of a large collection takes a while. The server uses Picard IDs from the tags directly.';

  @override
  String get sourceAudiodbHint =>
      'Artist photos, biographies and artist logos. Without your own key the free test key applies with fewer results; full access for a small contribution at TheAudioDB.';

  @override
  String get sourceLrclibHint =>
      'Lyrics, time-synced where available. No key. The server only asks when you tap “Lyrics” in the player and there is no text next to the file or in the tags.';

  @override
  String get sourceKeyOptional => 'Own key (optional)';

  @override
  String get sourceUse => 'Use';

  @override
  String get sourceNoKeyNeeded => 'On, no key needed';

  @override
  String get sourceOff => 'Off';

  @override
  String get albumMatch => 'Match album';

  @override
  String get albumMatchPoints =>
      'Points as for films: album, artist, year and number of tracks. If a MusicBrainz ID from Picard is in the tags, the match is certain (100).';

  @override
  String get albumMatchNote =>
      'Greyed out: already correct. Automatic matching no longer changes a matched album. Nothing is written into the music files.';

  @override
  String get albumMatchNoSources =>
      'MusicBrainz and TheAudioDB are switched off. Turn them on under Settings › Metadata sources.';

  @override
  String get albumFieldCover => 'Cover';

  @override
  String get albumFieldName => 'Album';

  @override
  String get albumFieldArtist => 'Album artist';

  @override
  String get albumFieldYear => 'Year';

  @override
  String get albumFieldGenre => 'Genre';

  @override
  String get albumFieldLabel => 'Label';

  @override
  String get albumFieldTracks => 'Track list';

  @override
  String get albumFieldArtistInfo => 'Artist picture';

  @override
  String albumTracksNamed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks with names and order',
      one: '1 named track',
    );
    return '$_temp0';
  }

  @override
  String get albumArtistInfoNext =>
      'Photo and biography from TheAudioDB and fanart.tv';

  @override
  String get artistLabel => 'Artist';

  @override
  String artistAbout(String name) {
    return 'About $name';
  }

  @override
  String get artistAlbums => 'Albums in your collection';

  @override
  String get artistPlayAll => 'Play all';

  @override
  String get artistShuffle => 'Shuffle';

  @override
  String artistSince(int year) {
    return 'since $year';
  }

  @override
  String artistSource(String source) {
    return 'Photo and biography: $source';
  }

  @override
  String get artistBackdropSource => 'Background: fanart.tv';

  @override
  String get lyricsSynced => 'time-synced';

  @override
  String get lyricsFromFile => 'from the .lrc file';

  @override
  String get lyricsFromTags => 'from the tags';

  @override
  String get lyricsHint => 'Tap a line to jump there.';

  @override
  String get mediaImagesTitle => 'Save images in the media folders';

  @override
  String get mediaImagesHint =>
      'Downloaded and chosen images sit next to the files instead of only in the server’s data folder. That way they survive a move and belong to your media.';

  @override
  String get mediaImagesWarning =>
      'Existing images will be overwritten or deleted.';

  @override
  String get mediaImagesFilms => 'Films and shows';

  @override
  String get mediaImagesMusic => 'Music';

  @override
  String get mediaImagesRemoved =>
      'Other names for the same kind of image are deleted';

  @override
  String get mediaImagesArtistFolder =>
      'folder.jpg · fanart.jpg · logo.png (artist folder)';

  @override
  String get mediaImagesAlbumFolder => 'cover.jpg (album folder)';

  @override
  String get mediaImagesSeasonFolder => 'poster.jpg in the season folder';

  @override
  String get mediaImagesConfirmTitle => 'Write images to the media folders?';

  @override
  String get mediaImagesConfirmText =>
      'A task now writes all downloaded and chosen images next to the files and deletes other images of the same kind. After that every new image goes there straight away.';

  @override
  String get mediaImagesWrite => 'Images to write';

  @override
  String get mediaImagesOverwrite => 'Existing ones overwritten';

  @override
  String get mediaImagesDelete => 'Other images deleted';

  @override
  String get mediaImagesIrreversible =>
      'This cannot be undone. A folder without write access stays as it is.';

  @override
  String get mediaImagesOn => 'Turn on and write';

  @override
  String get settingsImages => 'Images';

  @override
  String get settingsFiles => 'Files';

  @override
  String get taskMediaImages => 'Write images to the media folders';

  @override
  String get taskMediaImagesInfo =>
      'Writes the images the app shows next to the files under fixed names and deletes other images of the same kind. Starts when you turn it on under Metadata files.';

  @override
  String get cleanupTitle => 'Clean up library';

  @override
  String get cleanupIntro =>
      'Files in your libraries that CouchOwl never reads. Nothing is ticked in advance.';

  @override
  String get cleanupSearch => 'Search again';

  @override
  String get cleanupKindText => 'Text files (.txt)';

  @override
  String get cleanupKindWeb => 'Web pages and links (.html, .htm, .url)';

  @override
  String get cleanupKindChecksums => 'Checksums (.sfv, .md5)';

  @override
  String get cleanupKindPrograms => 'Programs (.exe)';

  @override
  String get cleanupKindSystem =>
      'Windows and macOS leftovers (Thumbs.db, desktop.ini, .DS_Store)';

  @override
  String get cleanupKindSamples => 'Sample videos (-sample)';

  @override
  String get cleanupKindImages =>
      'Images CouchOwl does not use (thumb.jpg, banner.jpg, landscape.jpg …)';

  @override
  String cleanupFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String cleanupMore(int count) {
    return '… $count more';
  }

  @override
  String get cleanupNotListed =>
      'Not in the list: NFO files (own button under Metadata files), the Synology’s @eaDir and #recycle, subtitles, trailers and extras.';

  @override
  String cleanupDelete(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count files ($size)',
      one: 'Delete 1 file ($size)',
    );
    return '$_temp0';
  }

  @override
  String cleanupChecked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kinds ticked',
      one: '1 kind ticked',
      zero: 'Nothing ticked',
    );
    return '$_temp0';
  }

  @override
  String cleanupStep(int step) {
    return 'Step $step of 2';
  }

  @override
  String cleanupConfirmTitle(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count files ($size)?',
      one: 'Delete 1 file ($size)?',
    );
    return '$_temp0';
  }

  @override
  String cleanupConfirmFinal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count files for good?',
      one: 'Delete 1 file for good?',
    );
    return '$_temp0';
  }

  @override
  String cleanupConfirmType(String word) {
    return 'The files do not go to the Synology’s recycle bin. To confirm, type $word.';
  }

  @override
  String get cleanupWord => 'DELETE';

  @override
  String get cleanupFinal => 'Delete for good';

  @override
  String cleanupResult(int deleted, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      deleted,
      locale: localeName,
      other: '$deleted files deleted',
      one: '1 file deleted',
    );
    return '$_temp0 ($size).';
  }

  @override
  String cleanupFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files could not be deleted:',
      one: '1 file could not be deleted:',
    );
    return '$_temp0';
  }

  @override
  String cleanupRunning(int done, int total) {
    return 'Deleting … $done of $total files';
  }

  @override
  String get cleanupReasonPermission => 'no permission';

  @override
  String get cleanupReasonReadOnly => 'folder mounted read-only';

  @override
  String get cleanupReasonGone => 'already gone';

  @override
  String get cleanupReasonOther => 'other error';

  @override
  String get cleanupNothing => 'Nothing found, the library is tidy.';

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
    return '$count not scanned';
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
  String get mediaAudio => 'Audio';

  @override
  String get mediaSubtitles => 'Subtitles';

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
  String get detailFolder => 'Folder';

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
  String get navMatching => 'Metadata files';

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
  String get glowStrengthHint => 'OLED has its own value, off by default';

  @override
  String get fixedAccent => 'Fixed accent colour';

  @override
  String get fixedAccentHint => 'Used when “Colour from the title” is off';

  @override
  String get sameOnAllDevices => 'Same appearance on all devices';

  @override
  String get sameOnAllDevicesHint => 'Synchronised through the server';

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
    return 'Episode $number';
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
    return 'Continue season $season · episode $episode';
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

  @override
  String get close => 'Close';

  @override
  String get save => 'Save';

  @override
  String get saved => 'Saved.';

  @override
  String get kindMovie => 'Movie';

  @override
  String get kindShow => 'Series';

  @override
  String get creator => 'Created by';

  @override
  String get writer => 'Written by';

  @override
  String chapterNumber(int number) {
    return 'Chapter $number';
  }

  @override
  String chapterNamed(int number, String name) {
    return 'Chapter $number “$name”';
  }

  @override
  String get fileNotWritable =>
      'Applied. The metadata file could not be written: the media folder is read-only.';

  @override
  String get matchOnline => 'Match online';

  @override
  String matchProgress(int current, int total) {
    return 'Review match · $current of $total';
  }

  @override
  String get matchTvdbShows => 'TheTVDB (series only)';

  @override
  String get matchLocalNfo => 'Local NFO';

  @override
  String get matchSearchHint => 'Search by title or ID';

  @override
  String get matchSearchIds =>
      'Also possible: tmdb:12345, tvdb:12345 or tt1234567';

  @override
  String get matchNoKeys =>
      'No key for any source has been entered yet. Add one under Settings › Metadata sources.';

  @override
  String get matchNoHits => 'No results. Try the original title or a number.';

  @override
  String get matchExact => 'Title + year match';

  @override
  String get matchTitleOnly => 'title only';

  @override
  String get matchCompare => 'Comparison';

  @override
  String get matchSameHidden => 'identical values hidden';

  @override
  String get matchShowAll => 'Show all fields';

  @override
  String get matchPickHit => 'Pick a result on the left.';

  @override
  String get matchNothingNew =>
      'The source has nothing that is not already here.';

  @override
  String get matchNow => 'Now';

  @override
  String matchNewFrom(String source) {
    return 'New from $source';
  }

  @override
  String get matchLocked => 'locked, will not change';

  @override
  String matchTake(String field) {
    return 'Apply $field';
  }

  @override
  String get matchHasCover => 'present';

  @override
  String get matchNewCover => 'new image';

  @override
  String matchCastMore(String names, int count) {
    return '$names and $count more';
  }

  @override
  String matchEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Names and descriptions for $count episodes',
      one: 'Name and description for 1 episode',
    );
    return '$_temp0';
  }

  @override
  String get matchWriteFile => 'Write metadata file next to the media';

  @override
  String get matchSkip => 'Skip';

  @override
  String matchApply(int count) {
    return 'Apply $count & continue';
  }

  @override
  String get fieldCover => 'Cover';

  @override
  String get fieldBackdrop => 'Backdrop';

  @override
  String get fieldTitle => 'Title';

  @override
  String get fieldSortTitle => 'Sort title';

  @override
  String get fieldSortTitleHint =>
      'The library sorts by this, e.g. “American Pie 1”. Empty: by the title.';

  @override
  String get fieldOriginalTitle => 'Original title';

  @override
  String get fieldYear => 'Year';

  @override
  String get fieldPlot => 'Description';

  @override
  String get fieldTagline => 'Tagline';

  @override
  String get fieldRatings => 'Ratings';

  @override
  String get fieldAge => 'Age rating';

  @override
  String get fieldRuntime => 'Runtime';

  @override
  String get fieldRuntimeMinutes => 'Runtime in minutes';

  @override
  String get fieldPremiered => 'First release';

  @override
  String get fieldEpisodes => 'Episodes';

  @override
  String get editLockHint =>
      'A closed lock protects the field: matching will no longer change it. Whatever you change here locks itself.';

  @override
  String get editFromMatch => 'FROM MATCHING · LOCK ONLY';

  @override
  String get editFromMatchHint =>
      'These come from the source. Here you see what is there now; a closed lock stops a new match from replacing them.';

  @override
  String editImageFile(String name) {
    return 'File in the folder: $name';
  }

  @override
  String get editImageNet => 'from the web';

  @override
  String get editNoImage => 'none yet';

  @override
  String get editNothing => 'none';

  @override
  String editPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get editCommaHint => 'Separate several with commas';

  @override
  String get editDateHint => 'YYYY-MM-DD';

  @override
  String get editTrailerHint => 'Address starting with https://';

  @override
  String get lockOpen => 'Unlock';

  @override
  String get lockClose => 'Lock field';

  @override
  String get searchAll => 'All';

  @override
  String get searchTitles => 'Movies & series';

  @override
  String get searchPeople => 'People';

  @override
  String get searchEpisodes => 'Episodes';

  @override
  String get searchNothing => 'Nothing found.';

  @override
  String searchBest(String kind) {
    return 'Best match · $kind';
  }

  @override
  String searchPersonTitles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count titles in your library',
      one: '1 title in your library',
    );
    return '$_temp0';
  }

  @override
  String get musicDiscover => 'Discover';

  @override
  String get musicAlbums => 'Albums';

  @override
  String get musicArtists => 'Artists';

  @override
  String get musicPlaylists => 'Playlists';

  @override
  String get musicMixes => 'Mixed for you';

  @override
  String get musicNew => 'New in the collection';

  @override
  String get musicAllAlbums => 'All albums';

  @override
  String get musicEmpty =>
      'No music yet. The administrator adds a library of the kind “Music” under Settings › Libraries.';

  @override
  String musicAlbumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count albums',
      one: '1 album',
    );
    return '$_temp0';
  }

  @override
  String musicTrackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks',
      one: '1 track',
    );
    return '$_temp0';
  }

  @override
  String get musicNowPlaying => 'Now playing';

  @override
  String get musicNothing => 'Nothing playing';

  @override
  String get musicPickAlbum => 'Pick an album';

  @override
  String get musicFavorite => 'Favourite';

  @override
  String get musicLyrics => 'Lyrics';

  @override
  String get musicShuffle => 'Shuffle';

  @override
  String get musicPrevious => 'Previous';

  @override
  String get musicNext => 'Next';

  @override
  String get musicAlbum => 'Album';

  @override
  String get musicSong => 'Song';

  @override
  String accountIntro(String username) {
    return 'Signed in as $username.';
  }

  @override
  String get changePassword => 'Change password';

  @override
  String get currentPassword => 'Current password';

  @override
  String get newPassword => 'New password';

  @override
  String get passwordChanged =>
      'Password changed. This account is now signed out on other devices.';

  @override
  String get passwordChangeDisabled =>
      'The administrator has disabled password changes for this account.';

  @override
  String get playbackIntro => 'Applies to the player on this device.';

  @override
  String get autoplayNext => 'Play next episode automatically';

  @override
  String get autoplayNextHint => 'When an episode ends, the next one starts.';

  @override
  String get preferredAudio => 'Audio track';

  @override
  String get preferredAudioHint =>
      'The player picks this language if the file has it.';

  @override
  String get preferredSubtitles => 'Subtitles';

  @override
  String get preferredSubtitlesHint =>
      'Turn on in this language if the file has them.';

  @override
  String get serverWait => 'Waiting for the server';

  @override
  String get serverWaitHint =>
      'How long the player waits for the server to start a conversion. Without a graphics unit, 4K takes longer. Applies from the next film on.';

  @override
  String get playerPreparing => 'The server is preparing the film …';

  @override
  String get playbackBuffer => 'Buffer';

  @override
  String get playbackBufferHint =>
      'How much the player loads ahead on this device. More helps with short network dropouts and uses more memory. “On the device” puts the buffer into the device storage: the player then keeps loading ahead as fast as the Wi-Fi allows. If the Wi-Fi is slower than the film, let it load paused for a while after starting. At least 2 GB stay free; the space is released after the film. Applies from the next film on.';

  @override
  String get languageOfFile => 'As in the file';

  @override
  String get homeIntro => 'Which rows “For you” shows.';

  @override
  String get homeMusicHint => 'The newest albums, once there is music.';

  @override
  String get aboutSource => 'Source code';

  @override
  String get aboutAttribution =>
      'This product uses the TMDB API but is not endorsed or certified by TMDB. Metadata is also provided by TheTVDB, OMDb and fanart.tv, for music by MusicBrainz, the Cover Art Archive, TheAudioDB and LRCLIB; please consider adding missing information there or supporting the services.';

  @override
  String get aboutLicenses => 'Licenses of the components used';

  @override
  String get sourcesIntro =>
      'Keys for the services that provide descriptions, cast, ratings and images. The server never shows a key again.';

  @override
  String get sourceKey => 'Key (API key)';

  @override
  String get sourceKeyOwn => 'Own key (API key)';

  @override
  String get sourceTvdbPin => 'PIN of your TheTVDB subscription';

  @override
  String get sourceKeySet => 'Key entered';

  @override
  String get sourceKeyMissing => 'No key';

  @override
  String get sourceOk => 'Connection OK';

  @override
  String get sourceTmdbHint =>
      'Free at themoviedb.org › Settings › API. Both kinds of key work. Provides texts, cast, images and trailers.';

  @override
  String get sourceTvdbHint =>
      'For series. A key belongs to a project at thetvdb.com. If it requires a subscription, add the PIN from your TheTVDB account.';

  @override
  String get sourceTvdbBuiltin =>
      'For series. This server ships with a key; your own takes precedence. If the key requires a subscription, add the PIN from your TheTVDB account.';

  @override
  String get sourceOmdbHint =>
      'Free at omdbapi.com. Provides the ratings from IMDb, Rotten Tomatoes and Metacritic.';

  @override
  String get sourceLanguage => 'Language of texts';

  @override
  String get sourceLanguageHint =>
      'The server fetches titles and descriptions in this language.';

  @override
  String get sourcesTest => 'Test connection';

  @override
  String get matchingIntro =>
      'Maintain the own metadata file next to the media. Locked fields (lock under “Edit metadata”) are never changed by matching.';

  @override
  String get matchOpenHint =>
      'Review one by one: pick a result, tick fields, apply.';

  @override
  String get taskScan => 'Scan all libraries';

  @override
  String get taskFiles => 'Write metadata files';

  @override
  String get taskFilesHint =>
      'Puts couchowl.json next to the media for every title. Needs write access to the media folders.';

  @override
  String get taskRun => 'Run';

  @override
  String get taskStarted => 'Started. “Running tasks” shows the progress.';

  @override
  String get nfoClean => 'Clean up old NFO files';

  @override
  String get nfoCleanHint =>
      'Removes other providers\' NFO for titles that already have their own metadata file. You see the list first.';

  @override
  String get nfoPreview => 'Preview';

  @override
  String get nfoNothing => 'There is no NFO that a metadata file has replaced.';

  @override
  String nfoConfirmTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remove $count NFO files?',
      one: 'Remove 1 NFO file?',
    );
    return '$_temp0';
  }

  @override
  String get nfoConfirmText =>
      'The files are deleted from disk. The information is in the metadata files next to them.';

  @override
  String nfoDeleted(int deleted, int failed) {
    return '$deleted removed, $failed could not be deleted.';
  }

  @override
  String get usersIntro =>
      'Every account has its own progress, watchlist and settings.';

  @override
  String get userAdd => 'Add account';

  @override
  String get userEdit => 'Edit account';

  @override
  String get userPasswordHint => 'Leave empty to keep it';

  @override
  String get userMayChangePassword => 'May change own password';

  @override
  String userDeleteConfirm(String name) {
    return 'Remove account “$name”?';
  }

  @override
  String get userDeleteHint =>
      'Progress, watchlist and settings of this account will be lost.';

  @override
  String get tasksIntro => 'Work the server does in the background.';

  @override
  String get taskNever => 'Not run yet';

  @override
  String get taskCancel => 'Cancel';

  @override
  String get taskStopping => 'Stopping …';

  @override
  String logTaskCancelled(String task) {
    return '“$task” cancelled by hand';
  }

  @override
  String taskRunning(int done, int total) {
    return 'Running: $done of $total';
  }

  @override
  String taskCurrent(String current) {
    return 'now: $current';
  }

  @override
  String taskSkipped(int count) {
    return '$count skipped';
  }

  @override
  String taskWaiting(String source, String time) {
    return 'Waiting for $source, continues at $time';
  }

  @override
  String get taskRunningBadge => 'Running';

  @override
  String get taskPausedBadge => 'Paused';

  @override
  String get taskRunAgain => 'Start again';

  @override
  String tasksRunningCount(int count) {
    return '$count running';
  }

  @override
  String tasksPausedCount(int count) {
    return '$count paused';
  }

  @override
  String tasksFailedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count errors',
      one: '1 error',
    );
    return '$_temp0';
  }

  @override
  String logTaskPaused(String task) {
    return '“$task” paused: OMDb daily limit reached, continues next night';
  }

  @override
  String logFileTooSlow(String path) {
    return 'Skipped, ffmpeg took too long: $path';
  }

  @override
  String taskProgress(int done, int total) {
    return '$done of $total';
  }

  @override
  String taskDone(int done, int skipped) {
    String _temp0 = intl.Intl.pluralLogic(
      skipped,
      locale: localeName,
      other: 'Done: $done completed, $skipped skipped',
      zero: 'Done: $done completed',
    );
    return '$_temp0';
  }

  @override
  String get taskRatings => 'Update ratings';

  @override
  String get taskRatingsInfo =>
      'Fetches the ratings again for every title with a number: TMDB, plus IMDb, Rotten Tomatoes and Metacritic through OMDb. Titles without those values come first. OMDb\'s free key covers 1,000 requests a day. At the limit the task stops and continues by itself every night until all titles are done.';

  @override
  String taskRatingsPaused(int done, int total) {
    return 'OMDb\'s daily limit reached: $done of $total. Continues next night.';
  }

  @override
  String get taskYears => 'Match years';

  @override
  String get taskYearsInfo =>
      'Fetches the year from the source for every matched title. The year in a folder name is often wrong; matching now always takes the source\'s year. Runs once by itself after the update; started by hand it checks every title again. A locked year stays.';

  @override
  String get tasksHelpers => 'Helpers';

  @override
  String get tasksHelpersIntro =>
      'One-off corrections; they disappear again in a later version.';

  @override
  String get logTitle => 'Log';

  @override
  String get logEmpty => 'No entries yet.';

  @override
  String get logMore => 'Load older';

  @override
  String logTaskStarted(String task) {
    return '“$task” started';
  }

  @override
  String logTaskFailed(String task, String reason) {
    return '“$task” stopped: $reason';
  }

  @override
  String logFileNotDeleted(String path, String reason) {
    return 'Not deleted: $path · $reason';
  }

  @override
  String get taskRefresh => 'Reload everything';

  @override
  String get taskRefreshInfo =>
      'Matches every matched title once more in full: title, year, texts, images, cast, ratings and episodes come fresh from the source. Also overwrites locked fields; the locks stay in place afterwards.';

  @override
  String get taskRefreshConfirm => 'Reload everything?';

  @override
  String get taskRefreshConfirmText =>
      'All matched titles get their title, texts and images fresh from the source, locked fields too. Your own changes are lost. With large collections this takes a while.';

  @override
  String get taskRefreshStart => 'Reload';

  @override
  String get backupIntro =>
      'Copies of the database in the “backups” folder next to the database. One is made every day, the last ten are kept.';

  @override
  String get backupNow => 'Back up now';

  @override
  String get backupNone => 'No backup yet.';

  @override
  String get backupRestoreHint =>
      'Restoring restarts the server; Docker has to start it again (restart: unless-stopped in the compose file). The backup also contains the keys of the metadata sources.';

  @override
  String get err_no_key => 'No key has been entered for this source.';

  @override
  String get err_invalid_key => 'The source rejects the key.';

  @override
  String get err_rate_limited =>
      'The source accepts no more requests right now: limit reached. Try again later.';

  @override
  String err_rate_limited_at(String source) {
    return '$source accepts no more requests right now: limit reached. Try again later.';
  }

  @override
  String get err_source_unreachable => 'The source does not respond.';

  @override
  String get err_invalid_value => 'A value is not valid.';

  @override
  String get err_invalid_field => 'This field does not exist.';

  @override
  String get err_invalid_query => 'The search text is too long.';

  @override
  String get err_task_running => 'This task is already running.';

  @override
  String get err_cancelled => 'Cancelled by hand.';

  @override
  String get err_not_running => 'This task is not running.';

  @override
  String get err_not_cancellable =>
      'This task cannot be cancelled, it changes files and database in one go.';

  @override
  String get err_wrong_password => 'The current password is wrong.';

  @override
  String get err_password_change_disabled =>
      'Password changes are disabled for this account.';

  @override
  String get err_cannot_demote_self =>
      'You cannot remove your own administrator role.';

  @override
  String get err_cannot_delete_self => 'You cannot remove your own account.';

  @override
  String get err_user_not_found => 'This account no longer exists.';

  @override
  String get playerConverted => 'Converted';

  @override
  String get playerRepacked => 'Repacked';

  @override
  String get playerAudioConverted => 'Audio converted';

  @override
  String get playerQuality => 'Quality';

  @override
  String get playerQualityOriginal => 'Original';

  @override
  String get playerNoAudio =>
      'The browser cannot play this audio track, and the server cannot convert it.';

  @override
  String get fullscreen => 'Full screen';

  @override
  String personPlaysHere(String role) {
    return 'plays $role here';
  }

  @override
  String personAs(String role) {
    return 'as $role';
  }

  @override
  String get personNothingElse =>
      'Does not appear anywhere else in your library.';

  @override
  String get languageGerman => 'German';

  @override
  String get languageEnglish => 'English';

  @override
  String get picturesTitle => 'Choose images';

  @override
  String get picturesAll => 'All';

  @override
  String get picturesTextless => 'No text';

  @override
  String get picturesOwn => 'Upload your own image';

  @override
  String get picturesOwnFormats => 'JPG, PNG or WebP';

  @override
  String get picturesCurrent => 'Current';

  @override
  String get picturesYourChoice => 'Your choice';

  @override
  String get picturesPickOne => 'Pick an image on the left.';

  @override
  String get picturesLockNote =>
      'The image gets locked. The next match leaves it in place.';

  @override
  String get picturesApply => 'Use this cover';

  @override
  String get picturesApplyBackdrop => 'Use this backdrop';

  @override
  String get picturesNone =>
      'The sources have no images for this title. Matching with TMDB or TheTVDB stores the title\'s number.';

  @override
  String get err_image_not_loaded => 'The image could not be loaded.';

  @override
  String get err_not_an_image => 'This is not a JPG, PNG or WebP image.';

  @override
  String get picturesSources => 'Sources: TMDB, TheTVDB, fanart.tv';

  @override
  String get picturesSize => 'Size';

  @override
  String get picturesSource => 'Source';

  @override
  String get picturesLanguage => 'Language';

  @override
  String personMovies(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movies',
      one: '1 movie',
    );
    return '$_temp0';
  }

  @override
  String personShows(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n shows',
      one: '1 show',
    );
    return '$_temp0';
  }

  @override
  String personAlbums(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n albums',
      one: '1 album',
    );
    return '$_temp0';
  }

  @override
  String personWithYou(String text) {
    return 'in $text of yours';
  }

  @override
  String get listAnd => 'and';

  @override
  String get seasonsHeading => 'Seasons';

  @override
  String seasonEpisodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String get seasonAllSeen => 'watched';

  @override
  String seasonSomeSeen(int seen) {
    return '$seen watched';
  }

  @override
  String extrasVideos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos',
      one: '1 video',
    );
    return '$_temp0';
  }

  @override
  String get picturesFor => 'For';

  @override
  String picturesBeside(String file) {
    return 'next to the file · $file';
  }

  @override
  String get musicRepeat => 'Repeat';

  @override
  String get musicCast => 'Cast';

  @override
  String get picturesDone => 'Done';

  @override
  String get playerConvertStopped =>
      'The server stopped the conversion. Choose the quality \"Original\", or try again.';

  @override
  String get playerQualityDirect => 'played directly';

  @override
  String get playerQualityConverted => 'converted by the server';

  @override
  String get playerQualityNote =>
      'Converting takes computing power on the server. The choice applies to all titles on this device.';

  @override
  String get playbackQualityHint =>
      'Converted by the server during playback. \"Original\" plays the file directly.';

  @override
  String get renameMenu => 'Rename folders';

  @override
  String get renameTitle => 'Rename folders and files';

  @override
  String get renameIntro =>
      'Matched titles only. Watched state, resume points and downloads are kept.';

  @override
  String get renamePatternMovies => 'Title (year)/Title (year).mkv';

  @override
  String get renamePatternShows =>
      'Show (2005 - 2019)/Staffel 01/S01E02 - Episode title.mkv';

  @override
  String get renameRules =>
      'The name holds only the work and what sets the file apart from others: version (Extended, Director\'s Cut …), part of an episode (a, b), CD or disc. Dropped: resolution such as [480p], numbers such as \"(1)\", doubled episode numbers and leading dots. Every file CouchOwl uses moves along (video, subtitles, NFO, trailer); fixed names such as poster.jpg and couchowl.json stay. \"?\" is dropped, \":\" becomes \" - \", also dropped: < > \" / \\ | * and trailing dots. A show still running: (2005 - ). Whatever cannot be named clearly stays and is listed.';

  @override
  String get renamePatternVersions =>
      'Title (Year)/Title (Year) - Extended.mkv';

  @override
  String get renamePatternParts => 'Staffel 01/S01E01a - Part title.mkv';

  @override
  String get renameFlat => 'Dissolve collection folders';

  @override
  String get renameFlatOn =>
      'Films from folders such as \"The Lord of the Rings Collection\" move straight into the library. A collection folder is only deleted when nothing is left in it.';

  @override
  String get renameFlatOff =>
      'Off: collection folders stay; only the titles inside them are renamed. Loose films in a collection folder get a folder of their own inside it.';

  @override
  String renameCollectionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count collection folders',
      one: '1 collection folder',
    );
    return '$_temp0';
  }

  @override
  String renameEmptied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count collection folders become empty',
      one: '1 collection folder becomes empty',
    );
    return '$_temp0';
  }

  @override
  String get renameFilterCollections => 'Collection folders';

  @override
  String renameMerged(int count) {
    return '$count titles become one with $count versions';
  }

  @override
  String renameLeaves(String parent) {
    return 'leaves \"$parent\"';
  }

  @override
  String get renameLoose => 'gets a folder of its own';

  @override
  String renameInto(String folder) {
    return 'joins \"$folder\" as a version';
  }

  @override
  String renameCollectionsTitle(int count) {
    return 'COLLECTION FOLDERS ($count)';
  }

  @override
  String get renameCollectionGone => 'Deleted';

  @override
  String renameCollectionGoneText(String path) {
    return '$path: empty afterwards';
  }

  @override
  String get renameCollectionKept => 'Stays';

  @override
  String renameCollectionLeft(String path, String names) {
    return '$path: still holds $names';
  }

  @override
  String renameAndMore(int count) {
    return 'and $count more';
  }

  @override
  String renameCollectionHeld(String path, String name) {
    return '$path: stays, because \"$name\" would otherwise be left alone in it. The scan would then take the folder for that film\'s own folder.';
  }

  @override
  String get renameReasonDuplicate => 'Matched twice';

  @override
  String renameDuplicate(String title, String path, String other) {
    return '\"$path\" and \"$other\" are both matched to \"$title\"';
  }

  @override
  String get renameReasonEpisodeKept => 'Episode stays';

  @override
  String renameEpisodeKept(String title, String file) {
    return '$title: $file keeps its name; the new one is taken. The rest of the show is renamed.';
  }

  @override
  String renameConfirmCollections(int count, int gone) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count collection folders are dissolved',
      one: '1 collection folder is dissolved',
    );
    return '$_temp0, $gone of them deleted afterwards because they are empty';
  }

  @override
  String renameConfirmMerged(int works, int titles) {
    String _temp0 = intl.Intl.pluralLogic(
      works,
      locale: localeName,
      other: '$works films with several versions are',
      one: '1 film with several versions is',
    );
    return '$_temp0 merged ($titles titles become $works)';
  }

  @override
  String get renameConfirmFolders =>
      'Undoing recreates deleted empty folders, and merged versions become titles of their own again.';

  @override
  String renameSummary(int titles, int files) {
    final intl.NumberFormat titlesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String titlesString = titlesNumberFormat.format(titles);
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);

    String _temp0 = intl.Intl.pluralLogic(
      titles,
      locale: localeName,
      other: '$titlesString titles',
      one: '1 title',
    );
    String _temp1 = intl.Intl.pluralLogic(
      files,
      locale: localeName,
      other: '$filesString files',
      one: '1 file',
    );
    return '$_temp0 to change · $_temp1';
  }

  @override
  String renameSkippedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString skipped';
  }

  @override
  String get renameFilterChanges => 'Changes only';

  @override
  String get renameFilterMovies => 'Films';

  @override
  String get renameFilterShows => 'Shows';

  @override
  String get renameFilterSkipped => 'Skipped';

  @override
  String get renameSearch => 'Search again';

  @override
  String get renameLog => 'Log';

  @override
  String get renameSearching => 'Looking at the folders …';

  @override
  String renameSearchingState(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Looking at the folders: $doneString of $totalString';
  }

  @override
  String get renameNothing =>
      'All matched titles already have the right names.';

  @override
  String get renameNoPlan => 'After a run, a new preview is needed.';

  @override
  String renameFormerly(String old) {
    return 'was: $old';
  }

  @override
  String get renameCollectionStays => 'collection folder stays';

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
      other: '$countString files',
      one: '1 file',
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
      other: '$countString files',
      one: '1 file',
    );
    return 'Show · $_temp0';
  }

  @override
  String get renameExpand => 'Expand';

  @override
  String get renameCollapse => 'Collapse';

  @override
  String renameCheck(String title) {
    return 'Rename $title';
  }

  @override
  String renameStay(String names) {
    return 'Stay: $names';
  }

  @override
  String renameMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Show $countString more';
  }

  @override
  String renameSkippedTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'SKIPPED ($countString)';
  }

  @override
  String get renameReasonSameName => 'Same name';

  @override
  String renameSameName(String title, String path) {
    return '$title: $path already exists, or two titles would share that name';
  }

  @override
  String get renameReasonPlaying => 'Playing now';

  @override
  String renamePlaying(String title) {
    return '$title is being played';
  }

  @override
  String get renameReasonNoYear => 'Year missing';

  @override
  String renameNoYear(String title) {
    return '$title has no year';
  }

  @override
  String get renameReasonNoEnd => 'End unknown';

  @override
  String renameNoEnd(String title) {
    return '$title: the source does not say whether the show is still running';
  }

  @override
  String get renameReasonStale => 'Scan first';

  @override
  String renameStale(String path) {
    return '$path: the files have changed since the last scan';
  }

  @override
  String get renameReasonBadName => 'Name not possible';

  @override
  String renameBadName(String title) {
    return '$title: scanning skips names that start with . @ or #';
  }

  @override
  String get renameReasonUnmatched => 'Not matched';

  @override
  String renameUnmatched(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString titles',
      one: '1 title',
    );
    return '$_temp0, see';
  }

  @override
  String renameChecked(int checked, int total) {
    final intl.NumberFormat checkedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String checkedString = checkedNumberFormat.format(checked);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$checkedString of $totalString ticked';
  }

  @override
  String get renameStart => 'Rename …';

  @override
  String get renameStep2 => 'STEP 2 OF 2';

  @override
  String renameConfirmTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString titles',
      one: '1 title',
    );
    return 'Really rename $_temp0?';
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
      other: '$filesString files',
      one: '1 file',
    );
    String _temp1 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '$foldersString folders',
      one: '1 folder',
    );
    return '$_temp0 and $_temp1 in $libraries';
  }

  @override
  String renameConfirmSkipped(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString titles are',
      one: '1 title is',
    );
    return '$_temp0 skipped';
  }

  @override
  String get renameConfirmLog =>
      'The log records what was renamed. Under \"Log\" the whole run can be undone.';

  @override
  String get renameConfirmOthers =>
      'Other programs pointing at the same folders will find the files under their new names afterwards.';

  @override
  String renameConfirmGo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString titles',
      one: '1 title',
    );
    return 'Rename $_temp0';
  }

  @override
  String get renameLogIntro =>
      'The last 10 runs. \"Undo\" gives all folders and files of a run their old names back.';

  @override
  String get renameBack => 'To the preview';

  @override
  String get renameRunning => 'Running';

  @override
  String renameRunningState(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString of $totalString titles';
  }

  @override
  String get renameRunningHint =>
      'Also listed under \"Running tasks\". If the run is interrupted, the log up to that point stays and can be undone.';

  @override
  String renameRunLine(int titles, int files, String user) {
    final intl.NumberFormat titlesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String titlesString = titlesNumberFormat.format(titles);
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);

    String _temp0 = intl.Intl.pluralLogic(
      titles,
      locale: localeName,
      other: '$titlesString titles',
      one: '1 title',
    );
    String _temp1 = intl.Intl.pluralLogic(
      files,
      locale: localeName,
      other: '$filesString files',
      one: '1 file',
    );
    return '$user · $_temp0, $_temp1';
  }

  @override
  String get renameUndo => 'Undo …';

  @override
  String get renameUndone => 'Undone';

  @override
  String get renameAborted => 'Interrupted';

  @override
  String renameMoreEntries(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString more entries',
      one: '1 more entry',
    );
    return '… $_temp0';
  }

  @override
  String get renameDownload => 'Download as text file';

  @override
  String renameSaved(String path) {
    return 'Saved: $path';
  }

  @override
  String get renameLogNote =>
      'Undo checks every entry first: if a folder has since been moved, renamed or deleted, or the old name is taken again, it is skipped and reported. Runs older than the last 10 are dropped.';

  @override
  String get renameNoRuns => 'No run yet.';

  @override
  String renameUndoConfirmTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString titles',
      one: '1 title',
    );
    return 'Undo $_temp0?';
  }

  @override
  String get renameUndoConfirmText =>
      'All folders and files of this run get their old names back. Whatever has changed since then stays and is reported.';

  @override
  String get renameUndoGo => 'Undo';

  @override
  String renameUndoReport(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString titles',
      one: '1 title',
    );
    return '$_temp0 undone.';
  }

  @override
  String renameUndoSkipped(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString titles',
      one: '1 title',
    );
    return '$_temp0 could not be undone (moved, deleted, or the old name is taken):';
  }

  @override
  String get taskRename => 'Rename folders and files';

  @override
  String get taskRenameInfo =>
      'Runs when you start or undo a run under \"Rename folders\". It can only be started there, after preview and confirmation.';

  @override
  String get taskCleanup => 'Clean up library';

  @override
  String get taskCleanupInfo =>
      'Deletes the files you ticked on the “Clean up library” page. Starts only there.';

  @override
  String taskRenameState(int done, int total, String current) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString of $totalString · $current';
  }

  @override
  String get err_plan_outdated =>
      'The preview is outdated. Please search again.';
}
