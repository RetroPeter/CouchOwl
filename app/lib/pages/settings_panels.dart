import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/app_info.dart';
import '../core/app_settings.dart';
import '../core/media.dart';
import '../core/music.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';
import '../widgets/setting_parts.dart';

/// Meldet einen Fehler oder Erfolg kurz am unteren Rand.
void say(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Konto: Anzeigename, Passwort, Abmelden.
class AccountPanel extends StatefulWidget {
  const AccountPanel({super.key});

  @override
  State<AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends State<AccountPanel> {
  late final _name = TextEditingController(
    text: context.app.session.user?.displayName,
  );
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _current, _next, _repeat]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work, String done) async {
    setState(() => _busy = true);
    try {
      await work();
      if (mounted) say(context, done);
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final session = context.app.session;
    final user = session.user!;
    final mayChange = user.isAdmin || user.canChangePassword;
    InputDecoration field(String label) =>
        InputDecoration(labelText: label, border: const OutlineInputBorder());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.navAccount, l.accountIntro(user.username)),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(controller: _name, decoration: field(l.displayName)),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          await session.api.patch<void>('/me', {
                            'display_name': _name.text.trim(),
                          });
                          await session.refreshAccount();
                        }, l.saved),
                  child: Text(l.save),
                ),
              ),
              const SizedBox(height: 32),
              Text(
                l.changePassword,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              if (!mayChange)
                Text(
                  l.passwordChangeDisabled,
                  style: TextStyle(color: skin.muted),
                )
              else ...[
                TextField(
                  controller: _current,
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  decoration: field(l.currentPassword),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _next,
                  obscureText: true,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: field(l.newPassword),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _repeat,
                  obscureText: true,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: field(l.passwordRepeat),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed: _busy
                        ? null
                        : () {
                            if (_next.text != _repeat.text) {
                              return say(context, l.passwordsDiffer);
                            }
                            _run(() async {
                              await session.api.put<void>('/me/password', {
                                'current_password': _current.text,
                                'new_password': _next.text,
                              });
                              _current.clear();
                              _next.clear();
                              _repeat.clear();
                            }, l.passwordChanged);
                          },
                    child: Text(l.changePassword),
                  ),
                ),
              ],
              const SizedBox(height: 32),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    ApiImage.clear();
                    context.app.settings.detach();
                    await MusicPlayer.instance.stop();
                    navigator.popUntil((route) => route.isFirst);
                    await session.logout();
                  },
                  icon: const Icon(Icons.logout, size: 18),
                  label: Text(l.logout),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Wiedergabe: nächste Folge, Sprache von Ton und Untertiteln.
class PlaybackPanel extends StatelessWidget {
  const PlaybackPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final settings = context.app.settings;
    String name(String code) =>
        code.isEmpty ? l.languageOfFile : MediaInfo.languageName(code) ?? code;
    Widget languages(
      String value,
      ValueChanged<String> onChanged, {
      required String none,
    }) => DropdownButton<String>(
      value: value,
      underline: const SizedBox.shrink(),
      items: [
        for (final code in AppSettings.trackLanguages)
          DropdownMenuItem(
            value: code,
            child: Text(code.isEmpty ? none : name(code)),
          ),
      ],
      onChanged: (v) => onChanged(v ?? ''),
    );
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PanelTitle(l.playback, l.playbackIntro),
          SettingCard(
            children: [
              SettingLine(
                l.autoplayNext,
                l.autoplayNextHint,
                control: SettingSwitch(
                  label: l.autoplayNext,
                  on: settings.autoplayNext,
                  onTap: () => settings.setAutoplayNext(!settings.autoplayNext),
                ),
              ),
              SettingLine(
                l.preferredAudio,
                l.preferredAudioHint,
                control: languages(
                  settings.audioLanguage,
                  settings.setAudioLanguage,
                  none: l.languageOfFile,
                ),
              ),
              SettingLine(
                l.preferredSubtitles,
                l.preferredSubtitlesHint,
                control: languages(
                  settings.subtitleLanguage,
                  settings.setSubtitleLanguage,
                  none: l.subtitlesOff,
                ),
              ),
              SettingLine(
                l.serverWait,
                l.serverWaitHint,
                control: DropdownButton<int>(
                  value: settings.serverWaitMin,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final min in AppSettings.waits)
                      DropdownMenuItem(value: min, child: Text(l.minutes(min))),
                  ],
                  onChanged: (min) {
                    if (min != null) settings.setServerWaitMin(min);
                  },
                ),
              ),
              SettingLine(
                l.playbackBuffer,
                l.playbackBufferHint,
                last: true,
                control: DropdownButton<int>(
                  value: settings.bufferMb,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final mb in AppSettings.buffers)
                      DropdownMenuItem(value: mb, child: Text('$mb MB')),
                    // Im Browser puffert der Browser selbst
                    if (!kIsWeb)
                      for (final mb in AppSettings.diskBuffers)
                        DropdownMenuItem(
                          value: mb,
                          child: Text(l.bufferOnDevice(mb ~/ 1024)),
                        ),
                  ],
                  onChanged: (mb) {
                    if (mb != null) settings.setBufferMb(mb);
                  },
                ),
              ),
            ],
          ),
          if (context.app.session.system case final system?
              when system.transcode && !system.transcodeHardware) ...[
            const SizedBox(height: 16),
            Text(
              l.transcodeSoftwareHint,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: context.skin.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Startseite anpassen: welche Reihen „Für dich“ zeigt.
class HomePanel extends StatelessWidget {
  const HomePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final settings = context.app.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PanelTitle(l.navCustomizeHome, l.homeIntro),
          SettingCard(
            children: [
              SettingLine(
                l.continueWatching,
                l.homeContinueHint,
                control: SettingSwitch(
                  label: l.continueWatching,
                  on: settings.homeContinue,
                  onTap: () => settings.setHomeContinue(!settings.homeContinue),
                ),
              ),
              SettingLine(
                l.navMusic,
                l.homeMusicHint,
                last: true,
                control: SettingSwitch(
                  label: l.navMusic,
                  on: settings.homeMusic,
                  onTap: () => settings.setHomeMusic(!settings.homeMusic),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Über: Versionen, Lizenz, Quellen der Metadaten.
class AboutPanel extends StatelessWidget {
  const AboutPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final session = context.app.session;
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: TextStyle(color: skin.muted)),
          ),
          Expanded(child: SelectableText(value)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.navAbout, l.aboutIntro(appName)),
        SettingCard(
          children: [
            row(l.aboutApp, appVersion),
            row(l.aboutServer, session.system?.version ?? l.unknownValue),
            row(l.serverAddress, session.origin),
            row(l.aboutLicense, 'AGPL-3.0'),
            row(l.aboutSource, 'github.com/RetroPeter/CouchOwl'),
          ],
        ),
        const SizedBox(height: 20),
        // Die Quellen verlangen, dass man sie nennt
        Text(
          l.aboutAttribution,
          style: TextStyle(fontSize: 13, height: 1.5, color: skin.muted),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => showLicensePage(
            context: context,
            applicationName: appName,
            applicationVersion: appVersion,
          ),
          child: Text(l.aboutLicenses),
        ),
      ],
    );
  }
}
