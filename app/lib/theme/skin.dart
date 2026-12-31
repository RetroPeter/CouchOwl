import 'package:flutter/material.dart';

/// Die Farben des Ambient-Designs. Jede Seite liest sie über `context.skin`.
@immutable
class Skin extends ThemeExtension<Skin> {
  const Skin({
    required this.brightness,
    required this.background,
    required this.panel,
    required this.line,
    required this.glow,
    required this.accent,
    required this.fill,
    required this.onFill,
    required this.text,
    required this.body,
    required this.muted,
  });

  final Brightness brightness;
  final Color background;
  final Color panel;
  final Color line;

  /// Farbschein hinter dem Inhalt. Später kommt er je Titel vom Server; das hier ist die
  /// feste Farbe, wenn kein Titel eine vorgibt.
  final Color glow;

  /// Schrift, Links und Symbole
  final Color accent;

  /// Flächen wie Knöpfe und Schalter. Im Hellen kräftiger als [accent] und mit weißer Schrift.
  final Color fill;
  final Color onFill;
  final Color text;

  /// Lesetexte wie Beschreibungen
  final Color body;

  /// Nebeninformationen
  final Color muted;

  static const danger = Color(0xFFE5634A);

  /// Fertig geladen und Fortschritt beim Herunterladen
  static const success = Color(0xFF3FB950);

  /// Die festen Akzentfarben der Einstellungen. Die erste ist die des Entwurfs.
  static const accents = [
    Accent(
      Color(0xFFEE8A3C),
      Color(0xFFC9641F),
      Color(0xFFC9542C),
      Color(0xFFA8421F),
    ),
    Accent(
      Color(0xFF7EC8FF),
      Color(0xFF3478D6),
      Color(0xFF2B7FBF),
      Color(0xFF1F6699),
    ),
    Accent(
      Color(0xFF5CF2B5),
      Color(0xFF1E9E6B),
      Color(0xFF1E8F6B),
      Color(0xFF177055),
    ),
    Accent(
      Color(0xFFB08CFF),
      Color(0xFF7A4FD6),
      Color(0xFF6B4BD6),
      Color(0xFF5638B8),
    ),
  ];

  /// Diese Variante mit gewählter Akzentfarbe und Stärke des Farbscheins (0 bis 1).
  /// Bei der Vorgabe 0,7 ist der Schein so stark wie im Entwurf.
  Skin themed(Accent accent, double strength) {
    final light = brightness == Brightness.light;
    // Im Hellen und bei OLED ist der Schein von Haus aus schwächer; im Dunkeln ergibt
    // die Vorgabe 0,7 die Deckkraft 0,22 des Entwurfs „Graphit“
    final oled = background == const Color(0xFF000000);
    final full = light
        ? .43
        : oled
        ? .23
        : .31;
    return Skin(
      brightness: brightness,
      background: background,
      panel: panel,
      line: line,
      glow: (oled ? accent.glow : accent.color).withValues(
        alpha: full * strength,
      ),
      accent: light ? accent.lightText : accent.color,
      fill: light ? accent.lightFill : accent.color,
      onFill: onFill,
      text: text,
      body: body,
      muted: muted,
    );
  }

  /// Diese Variante in der Farbe eines Titels: Vom Plakat kommt nur der Farbton, Helligkeit
  /// und Sättigung stehen fest, damit Schrift und Knöpfe bei jedem Plakat lesbar bleiben.
  Skin tinted(Color seed, double strength) {
    final hue = HSLColor.fromColor(seed).hue;
    Color tone(double saturation, double lightness) =>
        HSLColor.fromAHSL(1, hue, saturation, lightness).toColor();
    // Gelb und Grün wirken bei gleicher Helligkeit heller als Blau: So lange abdunkeln
    // oder aufhellen, bis der Kontrast zur Gegenfarbe für Schrift reicht (4,5 zu 1)
    Color readable(double saturation, double lightness, Color against) {
      final step = against.computeLuminance() > .5 ? -.02 : .02;
      var color = tone(saturation, lightness);
      for (var l = lightness; l > .05 && l < .95; l += step) {
        color = tone(saturation, l);
        final (a, b) = (color.computeLuminance(), against.computeLuminance());
        if ((a > b ? a + .05 : b + .05) / (a > b ? b + .05 : a + .05) >= 4.6) {
          break;
        }
      }
      return color;
    }

    final light = brightness == Brightness.light;
    final ground = light
        ? tone(.5, .96)
        : background == const Color(0xFF000000)
        ? background
        : tone(.45, .055);
    final base = themed(
      Accent(
        readable(.9, .72, ground),
        tone(.65, .52),
        readable(.65, .38, onFill),
        readable(.7, .32, ground),
      ),
      strength,
    );
    if (light) {
      return base.copyWith(background: ground, line: tone(.35, .87));
    }
    // OLED bleibt schwarz; dort färben sich nur Schein, Knöpfe und Links
    if (background == const Color(0xFF000000)) return base;
    return base.copyWith(
      background: ground,
      // Titelseiten behalten ihren kräftigeren Schein in der Farbe des Plakats
      glow: tone(.65, .52).withValues(alpha: .6 * strength),
      panel: tone(.2, .125),
      line: tone(.22, .19),
      text: tone(.6, .955),
      body: tone(.27, .82),
      muted: tone(.2, .7),
    );
  }

  static const dark = Skin(
    brightness: Brightness.dark,
    background: Color(0xFF111214),
    panel: Color(0xFF1C1D21),
    line: Color(0xFF2A2C31),
    glow: Color(0x38EE8A3C),
    accent: Color(0xFFEE8A3C),
    fill: Color(0xFFEE8A3C),
    onFill: Color(0xFF111214),
    text: Color(0xFFF3F4F6),
    body: Color(0xFFD4D6DB),
    muted: Color(0xFF9A9EA8),
  );

  /// Echtes Schwarz, nur ein schwacher Schein; Flächen und Linien in Graphit wie „Dunkel“
  static final oled = dark.copyWith(
    background: const Color(0xFF000000),
    panel: const Color(0xFF141518),
    line: const Color(0xFF24262B),
    glow: const Color(0x29C9641F),
  );

  static const light = Skin(
    brightness: Brightness.light,
    background: Color(0xFFFBF3EE),
    panel: Color(0xFFFFFFFF),
    line: Color(0xFFEAD9CF),
    glow: Color(0x4DFF9669),
    // Als Schrift dunkler als die Knopffarbe, sonst zu blass auf dem hellen Grund
    accent: Color(0xFFA8421F),
    fill: Color(0xFFC9542C),
    onFill: Color(0xFFFFFFFF),
    text: Color(0xFF22150F),
    body: Color(0xFF3A2A22),
    muted: Color(0xFF6E5D53),
  );

  @override
  Skin copyWith({
    Color? background,
    Color? panel,
    Color? line,
    Color? glow,
    Color? text,
    Color? body,
    Color? muted,
  }) => Skin(
    brightness: brightness,
    background: background ?? this.background,
    panel: panel ?? this.panel,
    line: line ?? this.line,
    glow: glow ?? this.glow,
    accent: accent,
    fill: fill,
    onFill: onFill,
    text: text ?? this.text,
    body: body ?? this.body,
    muted: muted ?? this.muted,
  );

  // Zwischen den Varianten wird nicht übergeblendet.
  @override
  Skin lerp(Skin? other, double t) => t < .5 || other == null ? this : other;

  ThemeData toTheme() {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: fill,
      onPrimary: onFill,
      secondary: fill,
      onSecondary: onFill,
      error: danger,
      onError: Colors.white,
      surface: background,
      onSurface: text,
      surfaceContainerLowest: background,
      surfaceContainerLow: panel,
      surfaceContainer: panel,
      surfaceContainerHigh: panel,
      surfaceContainerHighest: panel,
      outline: line,
      outlineVariant: line,
      onSurfaceVariant: muted,
    );
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      fontFamily: 'Manrope',
    );
    final field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: line),
    );
    return base.copyWith(
      scaffoldBackgroundColor: background,
      extensions: [this],
      dividerColor: line,
      textTheme: base.textTheme.apply(bodyColor: text, displayColor: text),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionHandleColor: accent,
        selectionColor: fill.withValues(alpha: .4),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: background,
        border: field,
        enabledBorder: field,
        focusedBorder: field.copyWith(
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
        errorBorder: field.copyWith(
          borderSide: const BorderSide(color: danger),
        ),
        focusedErrorBorder: field.copyWith(
          borderSide: const BorderSide(color: danger, width: 1.5),
        ),
        labelStyle: TextStyle(color: muted),
        floatingLabelStyle: TextStyle(color: accent),
        hintStyle: TextStyle(color: muted.withValues(alpha: .7)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: onFill,
          minimumSize: const Size(48, 50),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            fontFamily: 'Manrope',
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          minimumSize: const Size(48, 48),
        ),
      ),
      cardTheme: CardThemeData(
        color: panel,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: line),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: onFill),
    );
  }
}

extension SkinContext on BuildContext {
  Skin get skin => Theme.of(this).extension<Skin>()!;
}

/// Hintergrund jeder Seite: die Grundfarbe mit dem Farbschein von oben.
class GlowBackground extends StatelessWidget {
  const GlowBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: skin.background,
        gradient: RadialGradient(
          center: const Alignment(.2, -1.1),
          radius: 1.1,
          colors: [skin.glow, skin.glow.withValues(alpha: 0)],
        ),
      ),
      child: child,
    );
  }
}

/// Eine Akzentfarbe in allen Rollen.
class Accent {
  const Accent(this.color, this.glow, this.lightFill, this.lightText);

  /// Knöpfe, Links und Schalter im Dunklen
  final Color color;

  /// Satterer Ton für den Farbschein im Dunklen
  final Color glow;

  /// Knöpfe im Hellen, kräftig genug für weiße Schrift
  final Color lightFill;

  /// Schrift und Links im Hellen
  final Color lightText;
}
