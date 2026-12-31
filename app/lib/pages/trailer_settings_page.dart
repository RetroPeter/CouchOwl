import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';

/// Verwalter: welche Trailer der Knopf „Trailer“ anbietet. Gilt für den ganzen Server,
/// beides ist von Haus aus aus. Jede Änderung wird sofort gespeichert.
class TrailersPanel extends StatefulWidget {
  const TrailersPanel({super.key});

  @override
  State<TrailersPanel> createState() => _TrailersPanelState();
}

class _TrailersPanelState extends State<TrailersPanel> {
  static const _path = '/settings/trailers';

  Json? _settings;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final json = await context.app.session.api.get<Json>(_path);
      if (mounted) setState(() => _settings = json);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    }
  }

  /// Zeigt die Änderung gleich; lehnt der Server sie ab, gilt wieder der alte Stand.
  Future<void> _set(String key, bool value) async {
    final before = _settings!;
    final next = {...before, key: value};
    setState(() {
      _settings = next;
      _saving = true;
      _error = null;
    });
    try {
      final json = await context.app.session.api.put<Json>(_path, next);
      if (mounted) setState(() => _settings = json);
    } catch (e) {
      if (mounted) {
        setState(() {
          _settings = before;
          _error = errorText(context, e);
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final settings = _settings;
    Widget line(String key, String title, String hint, {bool last = false}) {
      final on = settings?[key] == true;
      return SettingLine(
        title,
        hint,
        last: last,
        control: SettingSwitch(
          label: title,
          on: on,
          onTap: () {
            if (!_saving) _set(key, !on);
          },
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelTitle(l.trailersTitle, l.trailersIntro),
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(error, style: const TextStyle(color: Skin.danger)),
          ),
        if (settings == null && _error == null)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (settings != null)
          SettingCard(
            children: [
              line('local', l.trailersLocal, l.trailersLocalHint),
              line(
                'youtube',
                l.trailersYoutube,
                l.trailersYoutubeHint,
                last: true,
              ),
            ],
          ),
      ],
    );
  }
}
