import 'package:flutter/material.dart';

import '../theme/skin.dart';

/// Gesehen: grün gefüllter Kreis mit weißem Haken, oben rechts auf Cover und Folgenbildern
class SeenBadge extends StatelessWidget {
  const SeenBadge({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      color: Skin.success,
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 4)],
    ),
    child: Icon(Icons.check_rounded, size: size * .68, color: Colors.white),
  );
}
