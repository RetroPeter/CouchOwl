import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';
import 'music_page.dart';
import 'title_page.dart';
import 'title_tabs.dart';

/// Klappt unter der Besetzung auf: wo dieser Mensch in der eigenen Bibliothek sonst noch
/// vorkommt, als Filme, Serien und Alben.
class PersonPanel extends StatefulWidget {
  const PersonPanel(
    this.person, {
    super.key,
    required this.titleId,
    required this.library,
    required this.onClose,
  });

  final Person person;

  /// Der Titel, auf dessen Seite die Fläche steht; er selbst wird nicht aufgezählt
  final int titleId;
  final List<TitleSummary> library;
  final VoidCallback onClose;

  @override
  State<PersonPanel> createState() => _PersonPanelState();
}

class _PersonPanelState extends State<PersonPanel> {
  late Future<Json> _found = _load();

  Future<Json> _load() => context.app.session.api.get<Json>('/people', {
    'name': widget.person.name,
  });

  @override
  void didUpdateWidget(PersonPanel old) {
    super.didUpdateWidget(old);
    if (old.person.name != widget.person.name) _found = _load();
  }

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Widget _tile({
    required String image,
    required bool hasImage,
    required String title,
    required String line,
    required double height,
    required VoidCallback onTap,
  }) {
    final skin = context.skin;
    return SizedBox(
      width: 120,
      child: Semantics(
        button: true,
        label: title,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 120,
                  height: height,
                  child: hasImage
                      ? ApiImage(image)
                      : ColoredBox(color: skin.text.withValues(alpha: .08)),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (line.isNotEmpty)
                Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: skin.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _group(String name, List<Widget> tiles) {
    final skin = context.skin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${name.toUpperCase()}  ${tiles.length}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
            color: skin.muted,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 14, runSpacing: 14, children: tiles),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final person = widget.person;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      decoration: BoxDecoration(
        color: skin.text.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: skin.text.withValues(alpha: .08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PersonAvatar(person, size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (person.role case final role?)
                      Text(
                        l.personPlaysHere(role),
                        style: TextStyle(fontSize: 13, color: skin.body),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l.close,
                onPressed: widget.onClose,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 18),
          FutureBuilder(
            future: _found,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  errorText(context, snapshot.error!),
                  style: TextStyle(color: skin.muted),
                );
              }
              final found = snapshot.data;
              if (found == null) {
                return const SizedBox(
                  height: 60,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final titles = [
                for (final t in (found['titles'] as List).cast<Json>())
                  if (t['id'] != widget.titleId) t,
              ];
              Widget title(Json t) => _tile(
                image: '/titles/${t['id']}/poster',
                hasImage: t['has_poster'] == true,
                title: t['title'] as String,
                line: [
                  if (t['role'] case final String role) l.personAs(role),
                  ?(t['year'] as int?)?.toString(),
                ].join(' · '),
                height: 180,
                onTap: () =>
                    _open(TitlePage(t['id'] as int, library: widget.library)),
              );
              final groups = [
                for (final (kind, name) in [
                  ('movie', l.kindMovies),
                  ('show', l.kindShows),
                ])
                  if (titles.where((t) => t['kind'] == kind).toList()
                      case final some when some.isNotEmpty)
                    _group(name, some.map(title).toList()),
                if ((found['albums'] as List).cast<Json>() case final albums
                    when albums.isNotEmpty)
                  _group(l.navMusic, [
                    for (final a in albums)
                      _tile(
                        image: '/music/albums/${a['id']}/cover',
                        hasImage: a['has_cover'] == true,
                        title: a['name'] as String,
                        line: (a['year'] as int?)?.toString() ?? '',
                        height: 120,
                        onTap: () => _open(AlbumPage(albumId: a['id'] as int)),
                      ),
                  ]),
              ];
              if (groups.isEmpty) {
                return Text(
                  l.personNothingElse,
                  style: TextStyle(color: skin.muted),
                );
              }
              return Wrap(spacing: 36, runSpacing: 22, children: groups);
            },
          ),
        ],
      ),
    );
  }
}
