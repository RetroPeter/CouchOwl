import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/media.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import '../widgets/youtube_frame.dart';

/// Die id eines YouTube-Videos aus den üblichen Adressen (watch?v=, youtu.be/, embed/, shorts/).
/// Nur Zeichen, die YouTube für ids nutzt; alles andere gilt als kein YouTube.
String? youtubeId(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null) return null;
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^(www|m)\.'), '');
  final id = switch (host) {
    'youtu.be' => uri.pathSegments.firstOrNull,
    'youtube.com' || 'youtube-nocookie.com' => switch (uri.pathSegments) {
      ['watch', ...] => uri.queryParameters['v'],
      ['embed' || 'shorts' || 'v', final id, ...] => id,
      _ => null,
    },
    _ => null,
  };
  return id != null && RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id) ? id : null;
}

/// Spielt einen YouTube-Trailer: im Browser und auf dem iPad als Fenster über der Titelseite
/// (TR-1), auf dem Handy als Blatt von unten (TR-2). Geladen wird erst beim Tipp auf Abspielen.
Future<void> showYoutubeTrailer(
  BuildContext context,
  TitleDetail title,
  String id,
) {
  final phone = Layout.of(context) == Layout.phone;
  final content = _TrailerSheet(title: title, id: id, phone: phone);
  if (phone) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.skin.panel,
      builder: (_) => SafeArea(child: content),
    );
  }
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .72),
    builder: (context) => Dialog(
      backgroundColor: context.skin.panel,
      insetPadding: const EdgeInsets.all(40),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: content,
      ),
    ),
  );
}

/// Einbetten gesperrt: nur auf YouTube selbst erlaubt
const _blocked = {101, 150, 152, 153};

class _TrailerSheet extends StatefulWidget {
  const _TrailerSheet({
    required this.title,
    required this.id,
    required this.phone,
  });

  final TitleDetail title;
  final String id;
  final bool phone;

  @override
  State<_TrailerSheet> createState() => _TrailerSheetState();
}

class _TrailerSheetState extends State<_TrailerSheet> {
  bool _playing = false;
  int? _error;

  Future<void> _openYoutube() => launchUrl(
    Uri.parse('https://www.youtube.com/watch?v=${widget.id}'),
    mode: LaunchMode.externalApplication,
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final title = widget.title;
    final muted = TextStyle(fontSize: 13, color: skin.muted);
    final error = _error;
    final screen = switch ((error, _playing)) {
      (final code?, _) => _Refused(
        blocked: _blocked.contains(code),
        onOpen: _openYoutube,
      ),
      (null, true) => YoutubeFrame(
        widget.id,
        onError: (code) => setState(() => _error = code),
      ),
      _ => _Cover(title: title, onPlay: () => setState(() => _playing = true)),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.trailer.toUpperCase(),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: skin.accent,
                      ),
                    ),
                    Text(
                      title.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              GhostCircle(
                icon: Icons.close,
                label: l.close,
                size: 40,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        AspectRatio(
          aspectRatio: 16 / 9,
          child: ColoredBox(color: Colors.black, child: screen),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  error != null
                      ? l.trailerViaYoutube
                      : widget.phone
                      ? l.trailerViaYoutubePhone
                      : l.trailerViaYoutubeLoad,
                  style: muted,
                ),
              ),
              if (error == null)
                TextButton.icon(
                  onPressed: _openYoutube,
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text(l.trailerOpenYoutube),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Vor dem Abspielen: das Hintergrundbild mit Abspielknopf. Noch nichts von YouTube geladen.
class _Cover extends StatelessWidget {
  const _Cover({required this.title, required this.onPlay});

  final TitleDetail title;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Semantics(
      button: true,
      label: context.l.trailerPlay,
      child: GestureDetector(
        onTap: onPlay,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (title.hasBackdrop)
              Opacity(
                opacity: .55,
                child: ApiImage(title.backdropPath, fit: BoxFit.cover),
              ),
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: skin.accent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 44,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// TR-3: YouTube spielt den Trailer hier nicht ab
class _Refused extends StatelessWidget {
  const _Refused({required this.blocked, required this.onOpen});

  final bool blocked;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.block, size: 40, color: Colors.white70),
          const SizedBox(height: 14),
          Text(
            blocked ? l.trailerBlockedTitle : l.trailerMissingTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            blocked ? l.trailerBlockedText : l.trailerMissingText,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onOpen,
            icon: const Icon(Icons.open_in_new, size: 18),
            label: Text(l.trailerOpenYoutube),
          ),
        ],
      ),
    );
  }
}
