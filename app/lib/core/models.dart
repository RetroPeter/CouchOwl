typedef Json = Map<String, dynamic>;

/// Was der Server ohne Anmeldung über sich sagt (`GET /system`).
class SystemInfo {
  SystemInfo.fromJson(Json j)
    : id = j['id'] as String?,
      version = j['version'] as String,
      setupRequired = j['setup_required'] as bool,
      transcode = j['transcode'] as bool? ?? false,
      transcodeHardware = j['transcode_hardware'] as bool? ?? false,
      serverName = j['server_name'] as String? ?? '';

  /// Vom Verwalter vergebener Name des Servers; leer: keiner
  final String serverName;

  /// Feste Nummer des Servers, unter jeder Adresse gleich
  final String? id;
  final String version;

  /// Noch kein Konto angelegt: Die App zeigt die Ersteinrichtung.
  final bool setupRequired;

  /// Der Server kann Dateien beim Abspielen umwandeln
  final bool transcode;

  /// … und hat dafür eine Grafikeinheit
  final bool transcodeHardware;
}

class User {
  User.fromJson(Json j)
    : id = j['id'] as int,
      username = j['username'] as String,
      displayName = j['display_name'] as String,
      isAdmin = j['is_admin'] as bool,
      canChangePassword = j['can_change_password'] as bool? ?? true,
      maxAge = j['max_age'] as int?,
      hideUnrated = j['hide_unrated'] as bool? ?? false,
      canDownload = j['can_download'] as bool? ?? true,
      avatar = j['avatar'] as String?,
      blockedLibraries = {
        for (final id in j['blocked_libraries'] as List? ?? const []) id as int,
      };

  final int id;
  final String username;
  final String displayName;
  final bool isAdmin;

  /// Darf sein Passwort selbst ändern (Verwalter immer)
  final bool canChangePassword;

  /// Jugendschutz: höchste Altersfreigabe (`null` ohne Grenze), Titel ohne Freigabe
  /// ausblenden, gesperrte Bibliotheken. Für Verwalter ohne Wirkung.
  final int? maxAge;
  final bool hideUnrated;
  final Set<int> blockedLibraries;

  /// Darf Titel auf das Gerät laden (Verwalter immer)
  final bool canDownload;

  /// Kontobild: `null` Initialen, `file` eigenes Foto, sonst ein Bild der Auswahl
  final String? avatar;

  /// Wählbare Grenzen wie auf dem Server (`access::AGES`)
  static const ages = [0, 6, 12, 16, 18];
}

/// Ein Konto auf der Anmeldeseite, so viel wie der Server ohne Anmeldung nennt.
class LoginAccount {
  LoginAccount.fromJson(Json j)
    : username = j['username'] as String,
      displayName = j['display_name'] as String,
      avatar = j['avatar'] as String?;

  final String username;
  final String displayName;

  /// Kontobild wie bei [User.avatar]
  final String? avatar;
}

/// Was die Anmeldeseite ohne Anmeldung zeigen darf (`GET /system/login-page`).
/// Außerhalb des Heimnetzes ist beides leer.
class LoginPageInfo {
  const LoginPageInfo.empty()
    : accounts = const [],
      wall = const [],
      background = null,
      dim = 0,
      greeting = '';

  LoginPageInfo.fromJson(Json j)
    : accounts = [
        for (final a in j['accounts'] as List) LoginAccount.fromJson(a as Json),
      ],
      wall = (j['wall'] as List).cast<String>(),
      background = j['background'] as String?,
      dim = j['dim'] as int? ?? 0,
      greeting = j['greeting'] as String? ?? '';

  /// Leer: nach dem Benutzernamen fragen
  final List<LoginAccount> accounts;

  /// Pfade der Plakate ab der Server-Adresse. Leer: schlichter Hintergrund.
  final List<String> wall;

  /// Eigenes Hintergrundbild statt der Wand (Pfad ab der Server-Adresse)
  final String? background;

  /// Abdunkeln des eigenen Bilds in Prozent
  final int dim;

  /// Begrüßung des Verwalters; leer: „Wer schaut heute?“
  final String greeting;
}

/// Einstellungen des Verwalters für die Anmeldeseite (`/settings/login-page`).
class LoginPageSettings {
  const LoginPageSettings({
    required this.showAccounts,
    required this.showWall,
    required this.wallMaxAge,
    required this.wallMinTitles,
    required this.customBackground,
    required this.dim,
    required this.greeting,
    required this.serverName,
  });

  LoginPageSettings.fromJson(Json j)
    : showAccounts = j['show_accounts'] as bool,
      showWall = j['show_wall'] as bool,
      wallMaxAge = j['wall_max_age'] as int,
      wallMinTitles = j['wall_min_titles'] as int,
      customBackground = j['custom_background'] as bool? ?? false,
      dim = j['dim'] as int? ?? 50,
      greeting = j['greeting'] as String? ?? '',
      serverName = j['server_name'] as String? ?? '';

  final bool showAccounts;
  final bool showWall;

  /// Höchste Altersfreigabe der Titel in der Plakatwand; [noAgeLimit] = keine Grenze
  final int wallMaxAge;
  final int wallMinTitles;

  /// Eigenes Bild statt Plakatwand
  final bool customBackground;

  /// Abdunkeln des eigenen Bilds in Prozent (0 bis 90)
  final int dim;

  /// Begrüßung über den Konten; leer: „Wer schaut heute?“
  final String greeting;

  /// Name des Servers; leer: keiner
  final String serverName;

  static const ages = [0, 6, 12, 16, noAgeLimit];
  static const noAgeLimit = 18;

  Json toJson() => {
    'show_accounts': showAccounts,
    'show_wall': showWall,
    'wall_max_age': wallMaxAge,
    'wall_min_titles': wallMinTitles,
    'custom_background': customBackground,
    'dim': dim,
    'greeting': greeting,
    'server_name': serverName,
  };

  LoginPageSettings copyWith({
    bool? showAccounts,
    bool? showWall,
    int? wallMaxAge,
    int? wallMinTitles,
    bool? customBackground,
    int? dim,
    String? greeting,
    String? serverName,
  }) => LoginPageSettings(
    showAccounts: showAccounts ?? this.showAccounts,
    showWall: showWall ?? this.showWall,
    wallMaxAge: wallMaxAge ?? this.wallMaxAge,
    wallMinTitles: wallMinTitles ?? this.wallMinTitles,
    customBackground: customBackground ?? this.customBackground,
    dim: dim ?? this.dim,
    greeting: greeting ?? this.greeting,
    serverName: serverName ?? this.serverName,
  );
}
