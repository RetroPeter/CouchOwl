typedef Json = Map<String, dynamic>;

/// Was der Server ohne Anmeldung über sich sagt (`GET /system`).
class SystemInfo {
  SystemInfo.fromJson(Json j)
    : id = j['id'] as String?,
      version = j['version'] as String,
      setupRequired = j['setup_required'] as bool,
      transcode = j['transcode'] as bool? ?? false,
      transcodeHardware = j['transcode_hardware'] as bool? ?? false;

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
      canChangePassword = j['can_change_password'] as bool? ?? true;

  final int id;
  final String username;
  final String displayName;
  final bool isAdmin;

  /// Darf sein Passwort selbst ändern (Verwalter immer)
  final bool canChangePassword;
}

/// Ein Konto auf der Anmeldeseite, so viel wie der Server ohne Anmeldung nennt.
class LoginAccount {
  LoginAccount.fromJson(Json j)
    : username = j['username'] as String,
      displayName = j['display_name'] as String;

  final String username;
  final String displayName;
}

/// Was die Anmeldeseite ohne Anmeldung zeigen darf (`GET /system/login-page`).
/// Außerhalb des Heimnetzes ist beides leer.
class LoginPageInfo {
  const LoginPageInfo.empty() : accounts = const [], wall = const [];

  LoginPageInfo.fromJson(Json j)
    : accounts = [
        for (final a in j['accounts'] as List) LoginAccount.fromJson(a as Json),
      ],
      wall = (j['wall'] as List).cast<String>();

  /// Leer: nach dem Benutzernamen fragen
  final List<LoginAccount> accounts;

  /// Pfade der Plakate ab der Server-Adresse. Leer: schlichter Hintergrund.
  final List<String> wall;
}

/// Einstellungen des Verwalters für die Anmeldeseite (`/settings/login-page`).
class LoginPageSettings {
  const LoginPageSettings({
    required this.showAccounts,
    required this.showWall,
    required this.wallMaxAge,
    required this.wallMinTitles,
  });

  LoginPageSettings.fromJson(Json j)
    : showAccounts = j['show_accounts'] as bool,
      showWall = j['show_wall'] as bool,
      wallMaxAge = j['wall_max_age'] as int,
      wallMinTitles = j['wall_min_titles'] as int;

  final bool showAccounts;
  final bool showWall;

  /// Höchste Altersfreigabe der Titel in der Plakatwand; [noAgeLimit] = keine Grenze
  final int wallMaxAge;
  final int wallMinTitles;

  static const ages = [0, 6, 12, 16, noAgeLimit];
  static const noAgeLimit = 18;

  Json toJson() => {
    'show_accounts': showAccounts,
    'show_wall': showWall,
    'wall_max_age': wallMaxAge,
    'wall_min_titles': wallMinTitles,
  };

  LoginPageSettings copyWith({
    bool? showAccounts,
    bool? showWall,
    int? wallMaxAge,
    int? wallMinTitles,
  }) => LoginPageSettings(
    showAccounts: showAccounts ?? this.showAccounts,
    showWall: showWall ?? this.showWall,
    wallMaxAge: wallMaxAge ?? this.wallMaxAge,
    wallMinTitles: wallMinTitles ?? this.wallMinTitles,
  );
}
