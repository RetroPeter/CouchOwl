import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/texts.dart';

/// Runder Knopf über dem Bild.
class PlayerCircle extends StatelessWidget {
  const PlayerCircle({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.clear = false,
    this.size = 40,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Ohne Fläche dahinter
  final bool clear;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Material(
      color: clear ? Colors.transparent : Colors.black.withValues(alpha: .35),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Icon(icon, size: clear ? 28 : 20, color: Colors.white),
        ),
      ),
    ),
  );
}

/// Die Datei lässt sich nicht abspielen: Meldung mit Weg zurück.
class PlayerFailed extends StatelessWidget {
  const PlayerFailed({
    super.key,
    required this.detail,
    required this.onBack,
    this.readable = false,
  });

  final String detail;

  /// Die Meldung ist für Menschen geschrieben und gilt auch im Browser
  final bool readable;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return ColoredBox(
      color: Colors.black,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l.playerError,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    kIsWeb && !readable ? l.playerErrorWeb : detail,
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Color(0xFFD9D9E0),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(onPressed: onBack, child: Text(l.back)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
