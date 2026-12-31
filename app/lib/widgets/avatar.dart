import 'package:flutter/material.dart';

import 'api_image.dart';

/// Bilder aus der Auswahl für das Kontobild: Name wie auf dem Server
/// (`own_images::PRESETS`), Tier und Grundfarbe.
/// Ein neues Tier braucht sein Zeichen auch in `assets/fonts/AvatarEmoji.ttf`
/// (Auszug aus Noto Color Emoji, mit `pyftsubset --unicodes=…` neu erzeugen).
const avatarPresets = <String, (String, Color)>{
  'owl': ('🦉', Color(0xFF3B5B8C)),
  'fox': ('🦊', Color(0xFF8C3B3B)),
  'frog': ('🐸', Color(0xFF5B8C3B)),
  'lion': ('🦁', Color(0xFF8C7A3B)),
  'whale': ('🐳', Color(0xFF3B8C84)),
  'alien': ('👾', Color(0xFF6A3B8C)),
  'cat': ('🐱', Color(0xFF8C3B6E)),
};

/// Inhalt eines Kontobilds. `avatar`: `null` Initialen ([initials]), `file` eigenes Foto,
/// sonst ein Bild der Auswahl. Das Foto kommt mit Anmeldung über [photoPath], auf der
/// Anmeldeseite ohne Anmeldung über [photoUrl].
class AvatarFace extends StatelessWidget {
  const AvatarFace({
    super.key,
    required this.avatar,
    required this.initials,
    required this.size,
    this.photoPath,
    this.photoUrl,
  });

  final String? avatar;
  final Widget initials;
  final double size;
  final String? photoPath;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    if (avatar == 'file') {
      if (photoPath case final path?) {
        return ApiImage(path, fallback: initials);
      }
      if (photoUrl case final url?) {
        return Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => initials,
        );
      }
    }
    final preset = avatarPresets[avatar];
    if (preset == null) return initials;
    return ColoredBox(
      color: preset.$2,
      child: Center(
        child: Text(
          preset.$1,
          style: TextStyle(fontFamily: 'AvatarEmoji', fontSize: size * .45),
        ),
      ),
    );
  }
}
