import 'package:flutter/material.dart';

import '../core/app_info.dart';
import '../widgets/ambient.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/session.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/poster_wall.dart';
import '../core/downloads.dart';
import 'downloads_page.dart';
import '../widgets/preference_toggles.dart';
import 'login_tiles.dart';

/// Anmeldung, Ersteinrichtung und (nur App) Eingabe der Server-Adresse.
///
/// Im Heimnetz nennt der Server die Konten: Dann stehen sie als Kacheln da, und nur das
/// Passwort fehlt. Sonst fragt das Formular nach Benutzername und Passwort.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _server = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  final _displayName = TextEditingController();
  final _tilePassword = FocusNode();
  bool _busy = false;

  /// Benutzername der angetippten Kachel; ohne: das zuletzt hier angemeldete Konto
  String? _selected;

  /// „Anderes Konto“: Formular statt Kacheln
  bool _manual = false;
  String? _error;

  Session get _session => context.app.session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    for (final c in [_server, _username, _password, _password2, _displayName]) {
      c.dispose();
    }
    _tilePassword.dispose();
    super.dispose();
  }

  /// Im Browser und bei bekannter Adresse gleich verbinden.
  Future<void> _start() async {
    _server.text = _session.serverUrl ?? '';
    final url = Session.fixedServer ? Uri.base.origin : _session.serverUrl;
    if (url == null) return;
    await _guard(() => _session.connect(url));
  }

  Future<void> _guard(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit(SystemInfo? system) async {
    if (!_form.currentState!.validate()) return;
    if (system == null) return _guard(() => _session.connect(_server.text));
    if (system.setupRequired) {
      return _guard(
        () => _session.setup(
          _username.text.trim(),
          _password.text,
          _displayName.text.trim(),
        ),
      );
    }
    return _guard(() => _session.login(_username.text.trim(), _password.text));
  }

  Future<void> _submitTile(LoginAccount account) async {
    if (_password.text.isEmpty) {
      setState(() => _error = context.l.fieldRequired);
      return _tilePassword.requestFocus();
    }
    await _guard(() => _session.login(account.username, _password.text));
  }

  /// Wechsel zwischen Kacheln und Formular oder zu einem anderen Konto: neu anfangen.
  void _switchTo({String? selected, bool? manual}) => setState(() {
    _selected = selected ?? _selected;
    _manual = manual ?? _manual;
    _password.clear();
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final system = _session.hasServer ? _session.system : null;
    final setup = system?.setupRequired ?? false;
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? l.fieldRequired : null;
    // Vor der Einrichtung gibt es weder Konten noch Bibliothek
    final page = system == null || setup
        ? const LoginPageInfo.empty()
        : _session.loginPage;
    final accounts = page.accounts;
    final tiles = accounts.isNotEmpty && !_manual;
    final wanted = (_selected ?? _session.lastUsername)?.toLowerCase();
    final current = tiles
        ? accounts.firstWhere(
            (a) => a.username.toLowerCase() == wanted,
            orElse: () => accounts.first,
          )
        : null;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (page.background case final background?) ...[
            // Eigenes Bild des Verwalters statt der Plakatwand
            Image.network(
              '${_session.origin}$background',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
            ColoredBox(
              color: skin.background.withValues(alpha: page.dim / 100),
            ),
          ] else
            PosterWall(
              images: [for (final path in page.wall) '${_session.origin}$path'],
            ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 40,
                ),
                child: Column(
                  children: [
                    if (tiles) ...[
                      const _Brand(size: 20),
                      const SizedBox(height: 28),
                      AccountTiles(
                        accounts: accounts,
                        selected: current!,
                        onSelect: (a) {
                          _switchTo(selected: a.username);
                          _tilePassword.requestFocus();
                        },
                        password: _password,
                        passwordFocus: _tilePassword,
                        busy: _busy,
                        error: _error,
                        onSubmit: () => _submitTile(current),
                        onOtherAccount: () => _switchTo(manual: true),
                        origin: _session.origin,
                        greeting: page.greeting,
                        serverName: system?.serverName ?? '',
                      ),
                      if (!Session.fixedServer) ...[
                        const SizedBox(height: 4),
                        _ChangeServer(busy: _busy, onWall: true),
                      ],
                    ] else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(32, 36, 32, 28),
                            child: Form(
                              key: _form,
                              child: AutofillGroup(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const _Brand(size: 22),
                                    const SizedBox(height: 20),
                                    Text(
                                      setup ? l.setupTitle : l.loginWelcome,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: skin.body,
                                      ),
                                    ),
                                    if (setup) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        l.setupIntro,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: skin.muted),
                                      ),
                                    ],
                                    const SizedBox(height: 22),
                                    if (!Session.fixedServer &&
                                        system == null) ...[
                                      _CenteredField(
                                        controller: _server,
                                        label: l.serverAddress,
                                        hint: l.serverAddressHint,
                                        keyboardType: TextInputType.url,
                                        validator: required,
                                        onSubmitted: (_) => _submit(system),
                                      ),
                                    ],
                                    if (system != null) ...[
                                      if (setup) ...[
                                        _CenteredField(
                                          controller: _displayName,
                                          label: l.displayName,
                                        ),
                                        const SizedBox(height: 14),
                                      ],
                                      _CenteredField(
                                        controller: _username,
                                        label: l.username,
                                        autofillHints: const [
                                          AutofillHints.username,
                                        ],
                                        validator: required,
                                      ),
                                      const SizedBox(height: 14),
                                      _CenteredField(
                                        controller: _password,
                                        label: l.password,
                                        obscure: true,
                                        autofillHints: [
                                          setup
                                              ? AutofillHints.newPassword
                                              : AutofillHints.password,
                                        ],
                                        validator: required,
                                        onSubmitted: setup
                                            ? null
                                            : (_) => _submit(system),
                                      ),
                                      if (setup) ...[
                                        const SizedBox(height: 14),
                                        _CenteredField(
                                          controller: _password2,
                                          label: l.passwordRepeat,
                                          obscure: true,
                                          validator: (v) => v != _password.text
                                              ? l.passwordsDiffer
                                              : null,
                                        ),
                                      ],
                                    ],
                                    if (_error != null) ...[
                                      const SizedBox(height: 14),
                                      Text(
                                        _error!,
                                        style: const TextStyle(
                                          color: Skin.danger,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                    const SizedBox(height: 20),
                                    FilledButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _submit(system),
                                      child: _busy
                                          ? const SizedBox.square(
                                              dimension: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : Text(
                                              system == null
                                                  ? l.connect
                                                  : (setup
                                                        ? l.setupCreate
                                                        : l.login),
                                            ),
                                    ),
                                    if (accounts.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      TextButton(
                                        onPressed: _busy
                                            ? null
                                            : () => _switchTo(manual: false),
                                        child: Text(l.loginBackToAccounts),
                                      ),
                                    ],
                                    if (!Session.fixedServer &&
                                        system != null) ...[
                                      const SizedBox(height: 8),
                                      _ChangeServer(busy: _busy),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    // Heruntergeladenes läuft auch ohne Server
                    ListenableBuilder(
                      listenable: Downloads.instance,
                      builder: (context, _) {
                        final done = Downloads.instance.items
                            .where((i) => i.state == DownloadState.done)
                            .length;
                        if (done == 0) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Center(
                            child: TextButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const DownloadsPage(offline: true),
                                ),
                              ),
                              icon: const Icon(Icons.download_done_rounded),
                              label: Text('${l.downloads} · $done'),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    // Darstellung und darunter die Sprache, beide mittig
                    const Center(child: AppearanceToggle()),
                    const SizedBox(height: 12),
                    const Center(child: LanguageToggle()),
                    const SizedBox(height: 14),
                    Text(
                      [
                        l.appVersion(appVersion),
                        if (system != null) l.serverVersion(system.version),
                      ].join(' · '),
                      style: TextStyle(color: skin.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Zeichen und Name der App.
class _Brand extends StatelessWidget {
  const _Brand({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    // Das Zeichen ist höher als die Schrift daneben
    return BrandLogo(height: size * 2);
  }
}

/// Nur in der App: zurück zur Eingabe der Server-Adresse.
class _ChangeServer extends StatelessWidget {
  const _ChangeServer({required this.busy, this.onWall = false});

  final bool busy;

  /// Steht frei über der Plakatwand und braucht deshalb einen dunklen Grund
  final bool onWall;

  @override
  Widget build(BuildContext context) {
    final session = context.app.session;
    return TextButton(
      onPressed: busy ? null : session.changeServer,
      style: onWall
          ? TextButton.styleFrom(
              backgroundColor: context.skin.background.withValues(alpha: .86),
              shape: const StadiumBorder(),
            )
          : null,
      child: Text(
        '${context.l.changeServer} · ${session.serverUrl}',
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Eingabefeld wie die ganze Anmeldeseite mittig: Bezeichnung, Eingabe und Fehler.
/// Die eingebaute Fehlerzeile steht immer links, daher zeichnet das Feld sie selbst.
class _CenteredField extends StatelessWidget {
  const _CenteredField({
    required this.controller,
    required this.label,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.autofillHints,
    this.validator,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => FormField<String>(
    validator: (_) => validator?.call(controller.text),
    builder: (field) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          obscureText: obscure,
          autocorrect: false,
          keyboardType: keyboardType,
          autofillHints: autofillHints,
          textAlign: TextAlign.center,
          onChanged: (_) {
            if (field.hasError) field.validate();
          },
          onSubmitted: onSubmitted,
          decoration: InputDecoration(
            // Immer oben mittig: ein breiter Label-Widget würde die Lücke im Rahmen
            // über die ganze Breite ziehen, dann verschwindet der Kasten oben.
            labelText: label,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            floatingLabelAlignment: FloatingLabelAlignment.center,
            hintText: hint,
            // Nur roter Rahmen; der Text steht mittig darunter
            error: field.hasError ? const SizedBox.shrink() : null,
          ),
        ),
        if (field.hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              field.errorText!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Skin.danger, fontSize: 12),
            ),
          ),
      ],
    ),
  );
}
