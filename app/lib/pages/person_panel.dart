import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';
import 'album_page.dart';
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

  /// Die Biografie ganz zeigen statt der ersten drei Zeilen
  bool _bioOpen = false;

  Future<Json> _load() => context.app.session.api.get<Json>('/people', {
    'name': widget.person.name,
  });

  @override
  void didUpdateWidget(PersonPanel old) {
    super.didUpdateWidget(old);
    if (old.person.name != widget.person.name) {
      _found = _load();
      _bioOpen = false;
    }
  }

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  /// Grundbreite einer Kachel; breiter wird sie, wenn die Reihe sonst nicht füllt
  static const _tileWidth = 120.0;

  Widget _tile({
    required String image,
    required bool hasImage,
    required String title,
    required String line,
    required double height,
    required VoidCallback onTap,
  }) {
    final skin = context.skin;
    // Die Breite setzt _group; height gilt für die Grundbreite (Seitenverhältnis)
    return Semantics(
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
              child: AspectRatio(
                aspectRatio: _tileWidth / height,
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
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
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
    );
  }

  /// Die anderen Titel dieses Menschen, ohne den, auf dessen Seite die Fläche steht
  List<Json> _others(Json found) => [
    for (final t in (found['titles'] as List).cast<Json>())
      if (t['id'] != widget.titleId) t,
  ];

  /// „bei dir in 3 Filmen, 1 Serie und 1 Album“; `null`, wenn es sonst nichts gibt
  String? _counts(Json found) {
    final l = context.l;
    final others = _others(found);
    final movies = others.where((t) => t['kind'] == 'movie').length;
    final shows = others.where((t) => t['kind'] == 'show').length;
    final albums = (found['albums'] as List).length;
    final parts = [
      if (movies > 0) l.personMovies(movies),
      if (shows > 0) l.personShows(shows),
      if (albums > 0) l.personAlbums(albums),
    ];
    if (parts.isEmpty) return null;
    final text = parts.length == 1
        ? parts.single
        : '${parts.sublist(0, parts.length - 1).join(', ')} ${l.listAnd} ${parts.last}';
    return l.personWithYou(text);
  }

  /// „2. September 1964“; auf Englisch bleibt das Datum, wie der Server es schreibt.
  /// Weitere Sprachen bekommen ihre eigene Schreibweise.
  String _date(DateTime day, String raw) {
    final language = Localizations.localeOf(context).languageCode;
    return switch (language) {
      'en' => raw,
      _ => DateFormat.yMMMMd(language).format(day),
    };
  }

  /// Volle Jahre von [from] bis [to]
  static int _years(DateTime from, DateTime to) =>
      to.year -
      from.year -
      (to.month < from.month || (to.month == from.month && to.day < from.day)
          ? 1
          : 0);

  /// Geburt, Tod und Geburtsort als Schildchen
  List<String> _life(Json info) {
    final l = context.l;
    final born = DateTime.tryParse(info['birthday'] as String? ?? '');
    final died = DateTime.tryParse(info['deathday'] as String? ?? '');
    return [
      if (born != null)
        died == null
            ? '${l.personBorn(_date(born, info['birthday'] as String))} · '
                  '${l.personAge(_years(born, DateTime.now()))}'
            : l.personBorn(_date(born, info['birthday'] as String)),
      if (died != null)
        [
          l.personDied(_date(died, info['deathday'] as String)),
          if (born != null) l.personDiedAge(_years(born, died)),
        ].join(' · '),
      if (info['place'] case final String place) place,
    ];
  }

  /// Lebensdaten, Rolle und Biografie unter dem Namen
  Widget _about(Json? found) {
    final l = context.l;
    final skin = context.skin;
    final person = widget.person;
    final info = found?['info'] as Json?;
    final line = [
      if (person.role case final role?) l.personPlaysHere(role),
      if (found != null) ?_counts(found),
    ].join(' · ');
    final bio = info?['bio'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (info == null ? const <String>[] : _life(info) case final chips
            when chips.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final chip in chips)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: ShapeDecoration(
                    color: skin.text.withValues(alpha: .08),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    chip,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        if (line.isNotEmpty)
          Text(line, style: TextStyle(fontSize: 13, color: skin.body)),
        if (found != null)
          if (bio == null)
            Text(
              l.personNoBio,
              style: TextStyle(fontSize: 13, color: skin.muted),
            )
          else ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Text(
                bio,
                maxLines: _bioOpen ? null : 3,
                overflow: _bioOpen ? null : TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, height: 1.6, color: skin.body),
              ),
            ),
            // Umbricht statt überzulaufen, wenn es auf dem Handy eng wird
            Wrap(
              spacing: 14,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  onPressed: () => setState(() => _bioOpen = !_bioOpen),
                  style: TextButton.styleFrom(
                    foregroundColor: skin.accent,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(_bioOpen ? l.personLess : l.personMore),
                ),
                Text(
                  l.personSource,
                  style: TextStyle(fontSize: 12, color: skin.muted),
                ),
              ],
            ),
          ],
      ],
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
        // So viele Kacheln je Reihe, wie mit Grundbreite passen; dann gleichmäßig
        // verbreitert, damit die Reihe am rechten Rand abschließt
        LayoutBuilder(
          builder: (context, box) {
            const gap = 14.0;
            final count = math.max(
              1,
              ((box.maxWidth + gap) / (_tileWidth + gap)).floor(),
            );
            final width = (box.maxWidth - gap * (count - 1)) / count;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final tile in tiles) SizedBox(width: width, child: tile),
              ],
            );
          },
        ),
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
          LayoutBuilder(
            builder: (context, box) {
              // Auf dem Handy ein kleineres Bild, damit der Text Platz hat
              final phone = box.maxWidth < 520;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PersonAvatar(person, size: phone ? 72 : 112),
                  SizedBox(width: phone ? 14 : 22),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                person.name,
                                style: TextStyle(
                                  fontSize: phone ? 20 : 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -.4,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l.close,
                              onPressed: widget.onClose,
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        FutureBuilder(
                          future: _found,
                          builder: (context, snapshot) => _about(snapshot.data),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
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
              final titles = _others(found);
              Widget title(Json t) => _tile(
                image: '/titles/${t['id']}/poster',
                hasImage: t['has_poster'] == true,
                title: t['title'] as String,
                line: [
                  if (t['role'] case final String role) l.personAs(role),
                  if (t['episodes'] case final int count)
                    l.seasonEpisodes(count)
                  else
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
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 22,
                children: groups,
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Besetzung auf dem Handy: die Reihe der Köpfe, und unter ihr klappt der gewählte auf.
class PhoneCast extends StatefulWidget {
  const PhoneCast(this.title, {super.key, required this.library});

  final TitleDetail title;
  final List<TitleSummary> library;

  @override
  State<PhoneCast> createState() => _PhoneCastState();
}

class _PhoneCastState extends State<PhoneCast> {
  Person? _person;

  @override
  Widget build(BuildContext context) {
    final cast = widget.title.cast;
    const side = EdgeInsets.symmetric(horizontal: 20);
    if (cast.isEmpty) {
      return const Padding(padding: side, child: NoCast());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 104,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: side,
            itemCount: cast.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final selected = cast[i] == _person;
              return SizedBox(
                width: 64,
                child: Semantics(
                  button: true,
                  selected: selected,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () =>
                        setState(() => _person = selected ? null : cast[i]),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              width: 2,
                              color: selected
                                  ? context.skin.accent
                                  : Colors.transparent,
                            ),
                          ),
                          child: PersonAvatar(cast[i], size: 52),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          cast[i].name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (_person case final person? when cast.contains(person))
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: PersonPanel(
              person,
              titleId: widget.title.id,
              library: widget.library,
              onClose: () => setState(() => _person = null),
            ),
          ),
      ],
    );
  }
}
