import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/avatar.dart';

/// „Wer schaut heute?“: eine Kachel je Konto, darunter das Passwort für das gewählte.
class AccountTiles extends StatelessWidget {
  const AccountTiles({
    super.key,
    required this.accounts,
    required this.selected,
    required this.onSelect,
    required this.password,
    required this.passwordFocus,
    required this.busy,
    required this.error,
    required this.onSubmit,
    required this.onOtherAccount,
    required this.origin,
    this.greeting = '',
    this.serverName = '',
  });

  /// Name des Servers über der Begrüßung; leer: keiner
  final String serverName;

  /// Adresse des Servers für die Kontobilder (ohne Anmeldung)
  final String origin;

  /// Begrüßung des Verwalters; leer: „Wer schaut heute?“
  final String greeting;

  final List<LoginAccount> accounts;
  final LoginAccount selected;
  final ValueChanged<LoginAccount> onSelect;
  final TextEditingController password;
  final FocusNode passwordFocus;
  final bool busy;
  final String? error;
  final VoidCallback onSubmit;
  final VoidCallback onOtherAccount;

  // shortcut: Farbe nach Platz in der Liste; ändert sich, wenn Konten dazukommen.
  // Eigene Farbe je Konto, sobald es das Profil gibt.
  static const _colors = [
    [Color(0xFFFF9A6B), Color(0xFFD65C34)],
    [Color(0xFF5CF2B5), Color(0xFF1E8F6B)],
    [Color(0xFF7FA8FF), Color(0xFF4B5BD6)],
    [Color(0xFFFF7AB6), Color(0xFFB4418A)],
    [Color(0xFFFFC46B), Color(0xFFC9821F)],
    [Color(0xFFB79CFF), Color(0xFF6B4BD6)],
  ];

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final size = wide ? 176.0 : 132.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (serverName.isNotEmpty) ...[
          Text(
            serverName.toUpperCase(),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
              color: skin.body,
              shadows: [Shadow(color: skin.background, blurRadius: 12)],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Text(
          greeting.isEmpty ? l.loginWho : greeting,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: wide ? 52 : 32,
            fontWeight: FontWeight.w800,
            letterSpacing: wide ? -1.5 : -1,
            height: 1.1,
            color: skin.text,
            // Lesbar auch über der Plakatwand
            shadows: [Shadow(color: skin.background, blurRadius: 18)],
          ),
        ),
        SizedBox(height: wide ? 42 : 22),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: wide ? 40 : 30,
          runSpacing: wide ? 28 : 20,
          children: [
            for (final (i, account) in accounts.indexed)
              _Tile(
                size: size,
                label: account.displayName,
                selected: identical(account, selected),
                onTap: busy ? null : () => onSelect(account),
                colors: _colors[i % _colors.length],
                child: AvatarFace(
                  avatar: account.avatar,
                  size: size,
                  photoUrl:
                      '$origin/api/v1/system/login-page/avatars/'
                      '${Uri.encodeComponent(account.username)}',
                  initials: _Initial(
                    account.displayName.characters.first.toUpperCase(),
                    style: TextStyle(
                      fontSize: size * .43,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1,
                      shadows: const [
                        Shadow(
                          color: Color(0x47111214),
                          blurRadius: 10,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (wide)
              _Tile(
                size: size,
                label: l.loginOtherAccount,
                selected: false,
                onTap: busy ? null : onOtherAccount,
                child: Center(
                  child: Icon(Icons.add, size: 52, color: skin.muted),
                ),
              ),
          ],
        ),
        SizedBox(height: wide ? 34 : 24),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: _PasswordPill(
            controller: password,
            focus: passwordFocus,
            hint: l.loginPasswordFor(selected.displayName),
            busy: busy,
            onSubmit: onSubmit,
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          _Plate(
            child: Text(
              error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Skin.danger),
            ),
          ),
        ],
        if (!wide) ...[
          const SizedBox(height: 10),
          TextButton(
            onPressed: busy ? null : onOtherAccount,
            child: _Plate(
              child: Text(
                l.loginOtherAccount,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Dunkles Schildchen hinter Text, damit er auf jedem Plakat lesbar bleibt.
class _Plate extends StatelessWidget {
  const _Plate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: context.skin.background.withValues(alpha: .86),
      shape: const StadiumBorder(),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: child,
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.size,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
    this.colors,
  });

  final double size;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  /// Verlauf der Kontofarbe; ohne: leere Kachel mit Rand
  final List<Color>? colors;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final radius = size * .19;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      // Kachel und Name zusammen sind die Schaltfläche
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: SizedBox(
            width: size,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: size,
                  height: size,
                  // Heller Rahmen um das gewählte Konto, mit Abstand zur Kachel
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      width: 3,
                      color: selected ? skin.text : Colors.transparent,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius - 7),
                      gradient: colors == null
                          ? null
                          : LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: colors!,
                            ),
                      color: colors == null
                          ? skin.background.withValues(alpha: .8)
                          : null,
                      border: colors == null
                          ? Border.all(width: 2, color: skin.line)
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius - 7),
                      child: SizedBox.expand(child: child),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _Plate(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: size > 150 ? 18 : 15,
                      fontWeight: FontWeight.w800,
                      color: selected ? skin.text : skin.body,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordPill extends StatelessWidget {
  const _PasswordPill({
    required this.controller,
    required this.focus,
    required this.hint,
    required this.busy,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final String hint;
  final bool busy;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return ListenableBuilder(
      listenable: focus,
      builder: (context, _) => Container(
        height: 56,
        padding: const EdgeInsets.only(left: 20, right: 7),
        decoration: ShapeDecoration(
          color: skin.background.withValues(alpha: .9),
          shape: StadiumBorder(
            side: BorderSide(
              color: focus.hasFocus ? skin.accent : skin.line,
              width: focus.hasFocus ? 1.5 : 1,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.lock_outline, size: 18, color: skin.muted),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focus,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => onSubmit(),
                style: TextStyle(color: skin.text, fontWeight: FontWeight.w600),
                // Der Rahmen gehört der ganzen Leiste, nicht dem Feld
                decoration: InputDecoration(
                  hintText: hint,
                  filled: false,
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: busy ? null : onSubmit,
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, 42),
                padding: const EdgeInsets.symmetric(horizontal: 22),
              ),
              child: busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(context.l.loginGo),
            ),
          ],
        ),
      ),
    );
  }
}

/// Anfangsbuchstabe mitten in der Kachel, solange kein Kontobild gewählt ist
class _Initial extends StatelessWidget {
  const _Initial(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Center(child: Text(text, style: style));
}
