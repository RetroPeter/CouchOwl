import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../l10n/app_localizations.dart';
import '../theme/skin.dart';

/// Konto anlegen oder ändern: Name, Passwort, Rolle, Rechte und Jugendschutz.
class UserDialog extends StatefulWidget {
  const UserDialog(this.user, {super.key});

  /// Ohne: ein neues Konto
  final User? user;

  @override
  State<UserDialog> createState() => _State();
}

class _State extends State<UserDialog> {
  late final _username = TextEditingController(text: widget.user?.username);
  late final _display = TextEditingController(text: widget.user?.displayName);
  final _password = TextEditingController();
  late bool _admin = widget.user?.isAdmin ?? false;
  late bool _mayChange = widget.user?.canChangePassword ?? true;
  late int? _maxAge = widget.user?.maxAge;
  late bool _hideUnrated = widget.user?.hideUnrated ?? false;
  late bool _mayDownload = widget.user?.canDownload ?? true;
  late final Set<int> _blocked = {...?widget.user?.blockedLibraries};
  @override
  void initState() {
    super.initState();
    // Neues Konto: Die Vorgaben des Verwalters stehen schon da und lassen sich ändern
    if (widget.user == null) {
      context.app.session.api.get<Json>('/settings/user-defaults').then((d) {
        if (!mounted) return;
        setState(() {
          _maxAge = d['max_age'] as int?;
          _hideUnrated = d['hide_unrated'] as bool;
          _mayChange = d['can_change_password'] as bool;
          _mayDownload = d['can_download'] as bool;
          _blocked
            ..clear()
            ..addAll([
              for (final id in d['blocked_libraries'] as List) id as int,
            ]);
        });
      }, onError: (Object _) {});
    }
  }

  late final Future<List<Library>> _libraries = context.app.session.api
      .get<List<dynamic>>('/libraries')
      .then((all) => [for (final j in all) Library.fromJson(j as Json)]);
  bool _busy = false;
  Object? _error;

  /// Neues Konto ohne Passwort: Hinweis direkt am Feld, ohne Anfrage an den Server
  bool _passwordMissing = false;

  @override
  void dispose() {
    for (final c in [_username, _display, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (widget.user == null && _password.text.isEmpty) {
      setState(() => _passwordMissing = true);
      return;
    }
    final api = context.app.session.api;
    final body = {
      'username': _username.text.trim(),
      'display_name': _display.text.trim(),
      if (_password.text.isNotEmpty) 'password': _password.text,
      'is_admin': _admin,
      'can_change_password': _mayChange,
      'max_age': _maxAge,
      'hide_unrated': _hideUnrated,
      'blocked_libraries': _blocked.toList(),
      'can_download': _mayDownload,
    };
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = widget.user;
      user == null
          ? await api.post<void>('/users', body)
          : await api.patch<void>('/users/${user.id}', body);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  /// Jugendschutz: Altersgrenze, Titel ohne Freigabe, Bibliotheken
  List<Widget> _access(L l) => [
    _Heading(l.parentalHeading),
    ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l.parentalMaxAge),
      subtitle: Text(l.parentalMaxAgeHint),
      trailing: DropdownButton<int?>(
        value: _maxAge,
        underline: const SizedBox.shrink(),
        items: [
          DropdownMenuItem(child: Text(l.ageNoLimit)),
          for (final age in User.ages)
            DropdownMenuItem(value: age, child: Text(l.ageRating(age))),
        ],
        onChanged: (age) => setState(() => _maxAge = age),
      ),
    ),
    ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l.parentalUnrated),
      subtitle: Text(l.parentalUnratedHint),
      enabled: _maxAge != null,
      trailing: DropdownButton<bool>(
        value: _hideUnrated,
        underline: const SizedBox.shrink(),
        items: [
          DropdownMenuItem(value: false, child: Text(l.parentalUnratedShow)),
          DropdownMenuItem(value: true, child: Text(l.parentalUnratedHide)),
        ],
        onChanged: _maxAge == null
            ? null
            : (hide) => setState(() => _hideUnrated = hide ?? false),
      ),
    ),
    _Heading(l.menuLibraries),
    FutureBuilder(
      future: _libraries,
      builder: (context, snap) => Column(
        children: [
          for (final library in snap.data ?? const <Library>[])
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(library.name),
              value: !_blocked.contains(library.id),
              onChanged: (on) => setState(
                () =>
                    on ? _blocked.remove(library.id) : _blocked.add(library.id),
              ),
            ),
        ],
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final isMe = widget.user?.id == context.app.session.user!.id;
    InputDecoration field(String label, [String? hint]) => InputDecoration(
      labelText: label,
      helperText: hint,
      border: const OutlineInputBorder(),
    );
    return AlertDialog(
      backgroundColor: context.skin.panel,
      title: Text(widget.user == null ? l.userAdd : l.userEdit),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _username,
                      autocorrect: false,
                      decoration: field(l.username),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _display,
                      decoration: field(l.displayName),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.newPassword],
                      onChanged: (_) {
                        if (_passwordMissing)
                          setState(() => _passwordMissing = false);
                      },
                      decoration:
                          field(
                            widget.user == null ? l.password : l.newPassword,
                            widget.user == null ? null : l.userPasswordHint,
                          ).copyWith(
                            errorText: _passwordMissing
                                ? l.userPasswordMissing
                                : null,
                          ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.roleAdmin),
                      value: _admin,
                      // Sich selbst kann der Verwalter die Rolle nicht nehmen
                      onChanged: isMe
                          ? null
                          : (v) => setState(() => _admin = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.userMayChangePassword),
                      value: _mayChange,
                      onChanged: (v) => setState(() => _mayChange = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.userMayDownload),
                      value: _mayDownload,
                      onChanged: (v) => setState(() => _mayDownload = v),
                    ),
                    // Verwalter sehen immer alles
                    if (!_admin) ..._access(l),
                  ],
                ),
              ),
            ),
            // Außerhalb des Scrollbereichs: ohne Scrollen zu sehen
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  errorText(context, error),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(l.cancel),
        ),
        FilledButton(onPressed: _busy ? null : _save, child: Text(l.save)),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 4),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
          color: context.skin.muted,
        ),
      ),
    ),
  );
}
