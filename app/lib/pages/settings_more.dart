import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/app_settings.dart';
import '../core/image_store.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../widgets/api_image.dart';
import '../widgets/setting_parts.dart';
import 'settings_panels.dart' show say;

/// Auswahlfeld ohne Linie, wie in den übrigen Einstellungen
Widget choice<T>(T value, Map<T, String> options, ValueChanged<T>? onChanged) =>
    DropdownButton<T>(
      value: value,
      underline: const SizedBox.shrink(),
      items: [
        for (final e in options.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: onChanged == null
          ? null
          : (v) {
              if (v is T) onChanged(v);
            },
    );

/// Weitere Einstellungen: Gesehen ab, Downloads, App, Musik
class MorePanel extends StatelessWidget {
  const MorePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final settings = context.app.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PanelTitle(l.navMore, l.moreIntro),
          SettingCard(
            title: l.playback,
            children: [
              SettingLine(
                l.seenAt,
                l.seenAtHint,
                last: true,
                control: choice(settings.seenAt, {
                  for (final p in AppSettings.seenAts) p: '$p %',
                }, settings.setSeenAt),
              ),
            ],
          ),
          // Im Browser lädt die App nichts herunter
          if (!kIsWeb) ...[
            const SizedBox(height: 16),
            SettingCard(
              title: l.downloadsAppOnly,
              children: [
                SettingLine(
                  l.downloadsWifiOnly,
                  l.downloadsWifiOnlyHint,
                  control: SettingSwitch(
                    label: l.downloadsWifiOnly,
                    on: settings.downloadsWifiOnly,
                    onTap: () => settings.setDownloadsWifiOnly(
                      !settings.downloadsWifiOnly,
                    ),
                  ),
                ),
                SettingLine(
                  l.downloadsLimit,
                  l.downloadsLimitHint,
                  last: true,
                  control: choice(settings.downloadLimitGb, {
                    for (final gb in AppSettings.downloadLimits)
                      gb: gb == 0 ? l.ageNoLimit : '$gb GB',
                  }, settings.setDownloadLimitGb),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          SettingCard(
            title: l.appHeading,
            children: [
              SettingLine(
                l.language,
                '',
                control: choice(settings.locale?.languageCode ?? '', {
                  '': l.themeSystem,
                  for (final code in AppSettings.supportedLanguages)
                    code: AppSettings.languageNames[code] ?? code,
                }, settings.setLanguage),
              ),
              SettingLine(
                l.textSize,
                '',
                control: SizedBox(
                  width: 260,
                  child: Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: settings.textScale,
                          min: .8,
                          max: 1.4,
                          divisions: 6,
                          label: '${(settings.textScale * 100).round()} %',
                          onChanged: settings.setTextScale,
                        ),
                      ),
                      Text('${(settings.textScale * 100).round()} %'),
                    ],
                  ),
                ),
              ),
              SettingLine(
                l.reduceMotion,
                l.reduceMotionHint,
                last: true,
                control: SettingSwitch(
                  label: l.reduceMotion,
                  on: settings.reduceMotion,
                  onTap: () => settings.setReduceMotion(!settings.reduceMotion),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _ImageCache(),
          const SizedBox(height: 16),
          SettingCard(
            title: l.navMusic,
            children: [
              SettingLine(
                l.normalize,
                l.normalizeHint,
                last: true,
                control: choice(settings.normalize, {
                  Normalize.off: l.skipOff,
                  Normalize.track: l.normalizeTrack,
                  Normalize.album: l.normalizeAlbum,
                }, settings.setNormalize),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Verwalter: Vorgaben für neue Benutzer (`/settings/user-defaults`)
class UserDefaultsPanel extends StatefulWidget {
  const UserDefaultsPanel({super.key});

  @override
  State<UserDefaultsPanel> createState() => _UserDefaultsPanelState();
}

class _UserDefaultsPanelState extends State<UserDefaultsPanel> {
  late final Api _api = context.app.session.api;
  Json? _values;
  List<Library> _libraries = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (values, libraries) = await (
        _api.get<Json>('/settings/user-defaults'),
        _api.get<List<dynamic>>('/libraries'),
      ).wait;
      if (!mounted) return;
      setState(() {
        _values = values;
        _libraries = [for (final j in libraries) Library.fromJson(j as Json)];
      });
    } on Object catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
  }

  /// Ändert einen Wert sofort; lehnt der Server ab, gilt wieder der vorige Stand.
  Future<void> _set(String key, Object? value) async {
    final before = _values!;
    final next = {...before, key: value};
    setState(() => _values = next);
    try {
      await _api.put<void>('/settings/user-defaults', next);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _values = before);
      say(context, errorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final v = _values;
    if (v == null) {
      return PanelTitle(l.navUserDefaults, l.userDefaultsIntro);
    }
    final blocked = {
      for (final id in v['blocked_libraries'] as List) id as int,
    };
    String language(String code) => MediaInfo.languageName(code) ?? code;
    Widget toggle(String title, String key) => SettingLine(
      title,
      '',
      control: SettingSwitch(
        label: title,
        on: v[key] as bool,
        onTap: () => _set(key, !(v[key] as bool)),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.navUserDefaults, l.userDefaultsIntro),
        SettingCard(
          title: l.parentalHeading,
          children: [
            SettingLine(
              l.parentalMaxAge,
              '',
              control: choice<int?>(v['max_age'] as int?, {
                null: l.ageNoLimit,
                for (final age in User.ages) age: l.ageRating(age),
              }, (age) => _set('max_age', age)),
            ),
            SettingLine(
              l.parentalUnrated,
              '',
              last: true,
              control: choice(v['hide_unrated'] as bool, {
                false: l.parentalUnratedShow,
                true: l.parentalUnratedHide,
              }, (hide) => _set('hide_unrated', hide)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SettingCard(
          title: l.menuLibraries,
          children: [
            for (final (i, library) in _libraries.indexed)
              SettingLine(
                library.name,
                '',
                last: i == _libraries.length - 1,
                control: SettingSwitch(
                  label: library.name,
                  on: !blocked.contains(library.id),
                  onTap: () => _set('blocked_libraries', [
                    ...blocked.where((id) => id != library.id),
                    if (!blocked.contains(library.id)) library.id,
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        SettingCard(
          title: l.language,
          children: [
            for (final (key, title, none) in [
              ('audio_language', l.preferredAudio, l.languageOfFile),
              ('subtitle_language', l.preferredSubtitles, l.subtitlesOff),
            ])
              SettingLine(
                title,
                '',
                last: key == 'subtitle_language',
                control: choice(v[key] as String, {
                  for (final code in AppSettings.trackLanguages)
                    code: code.isEmpty ? none : language(code),
                }, (code) => _set(key, code)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        SettingCard(
          title: l.rightsHeading,
          children: [
            toggle(l.userMayChangePassword, 'can_change_password'),
            toggle(l.userMayDownload, 'can_download'),
          ],
        ),
      ],
    );
  }
}

/// Bild-Zwischenspeicher auf dem Gerät: Größe wählen, belegten Platz sehen, leeren
class _ImageCache extends StatefulWidget {
  const _ImageCache();

  @override
  State<_ImageCache> createState() => _ImageCacheState();
}

class _ImageCacheState extends State<_ImageCache> {
  late Future<ImageStore?> _store = ImageStore.open();

  String _size(int mb) => mb == 0
      ? context.l.imageCacheOff
      : mb >= 1024
      ? '${mb ~/ 1024} GB'
      : '$mb MB';

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final settings = context.app.settings;
    return FutureBuilder(
      future: _store,
      builder: (context, snapshot) {
        final store = snapshot.data;
        final used = ((store?.usedBytes ?? 0) / (1024 * 1024)).round();
        return SettingCard(
          title: l.imageCacheHeading,
          children: [
            SettingLine(
              l.imageCache,
              l.imageCacheHint,
              control: choice(
                settings.imageCacheMb,
                {for (final mb in ImageStore.sizes) mb: _size(mb)},
                (mb) async {
                  await settings.setImageCacheMb(mb);
                  if (mounted) setState(() => _store = ImageStore.open());
                },
              ),
            ),
            SettingLine(
              l.imageCacheUsed(used),
              l.imageCacheClearHint,
              last: true,
              control: OutlinedButton(
                onPressed: store == null || used == 0
                    ? null
                    : () async {
                        await store.clear();
                        ApiImage.clear();
                        if (mounted) setState(() {});
                      },
                child: Text(l.imageCacheClear),
              ),
            ),
          ],
        );
      },
    );
  }
}
