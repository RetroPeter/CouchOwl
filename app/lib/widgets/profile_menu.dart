import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../pages/account_avatar.dart';
import '../theme/skin.dart';

/// Ein Eintrag im Kontomenü
class ProfileEntry {
  const ProfileEntry(
    this.icon,
    this.label,
    this.onTap, {
    this.badge,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Zahl am Eintrag, beim Öffnen geholt; 0 zeigt nichts
  final Future<int> Function()? badge;

  /// Rot und abgetrennt (Abmelden)
  final bool danger;
}

/// Profilbild oben rechts: Ein Tipp klappt das Menü darunter auf (mit Spitze zum Bild),
/// damit die Leiste daneben frei bleibt. Ein Tipp daneben oder Esc schließt es.
class ProfileMenu extends StatefulWidget {
  const ProfileMenu({
    super.key,
    required this.user,
    required this.entries,
    required this.size,
  });

  final User user;
  final List<ProfileEntry> entries;
  final double size;

  @override
  State<ProfileMenu> createState() => _ProfileMenuState();
}

class _ProfileMenuState extends State<ProfileMenu> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();

  void _choose(ProfileEntry entry) {
    _portal.hide();
    entry.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _portal.hide,
              ),
            ),
            CompositedTransformFollower(
              link: _link,
              targetAnchor: Alignment.bottomRight,
              followerAnchor: Alignment.topRight,
              offset: const Offset(0, 12),
              child: _MenuCard(
                user: widget.user,
                entries: widget.entries,
                // Die Spitze zeigt auf die Mitte des Bilds
                tipFromRight: widget.size / 2,
                onChoose: _choose,
                onClose: _portal.hide,
              ),
            ),
          ],
        ),
        child: Tooltip(
          message: context.l.menuAccount,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _portal.toggle,
            child: UserAvatar(widget.user, size: widget.size),
          ),
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.user,
    required this.entries,
    required this.tipFromRight,
    required this.onChoose,
    required this.onClose,
  });

  final User user;
  final List<ProfileEntry> entries;
  final double tipFromRight;
  final ValueChanged<ProfileEntry> onChoose;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final line = skin.text.withValues(alpha: .07);
    final server = context.app.session.system?.serverName ?? '';
    final role = user.isAdmin ? l.roleAdmin : l.roleUser;
    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          onClose();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: SizedBox(
        width: 300,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              right: tipFromRight - 7,
              top: -7,
              child: Transform.rotate(
                angle: .785398,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: skin.panel,
                    border: Border(
                      left: BorderSide(color: line),
                      top: BorderSide(color: line),
                    ),
                  ),
                ),
              ),
            ),
            Material(
              color: skin.panel,
              elevation: 12,
              shadowColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: line),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 14),
                      child: Row(
                        children: [
                          UserAvatar(user, size: 44),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  [
                                    role,
                                    if (server.isNotEmpty) server,
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: skin.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, indent: 8, endIndent: 8, color: line),
                    const SizedBox(height: 6),
                    for (final entry in entries) ...[
                      if (entry.danger)
                        Divider(
                          height: 13,
                          indent: 8,
                          endIndent: 8,
                          color: line,
                        ),
                      _Entry(entry, onTap: () => onChoose(entry)),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Entry extends StatefulWidget {
  const _Entry(this.entry, {required this.onTap});

  final ProfileEntry entry;
  final VoidCallback onTap;

  @override
  State<_Entry> createState() => _EntryState();
}

class _EntryState extends State<_Entry> {
  late final Future<int>? _badge = widget.entry.badge?.call();

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final entry = widget.entry;
    final color = entry.danger ? Skin.danger : skin.text;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: widget.onTap,
      child: SizedBox(
        height: 44,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(
                entry.icon,
                size: 20,
                color: entry.danger ? Skin.danger : skin.muted,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  entry.label,
                  style: TextStyle(fontSize: 15, color: color),
                ),
              ),
              if (_badge != null)
                FutureBuilder(
                  future: _badge,
                  builder: (context, snapshot) => switch (snapshot.data) {
                    final n? when n > 0 => CountBadge(n),
                    _ => const SizedBox.shrink(),
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Orange Zahl, z. B. offene Titel in „Abgleich prüfen“
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key, this.inverted = false});

  final int count;

  /// Auf orangem Grund: dunkel mit heller Schrift
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      height: 22,
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: inverted ? skin.onFill : skin.fill,
        shape: const StadiumBorder(),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: inverted ? skin.fill : skin.onFill,
        ),
      ),
    );
  }
}

/// Offene Titel in „Abgleich prüfen“ (unsicher und ohne Treffer); 0 bei Fehler
Future<int> reviewCount(BuildContext context) async {
  try {
    final data = await context.app.session.api.get<Json>('/auto-match/review', {
      'tab': 'unsure',
    });
    final counts = data['counts'] as Json;
    return (counts['unsure'] as int) + (counts['none'] as int);
  } on Object {
    return 0;
  }
}
