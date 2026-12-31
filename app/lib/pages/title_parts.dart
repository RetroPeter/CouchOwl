import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/media.dart';
import '../core/playback.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import '../widgets/api_image.dart';
import '../core/scope.dart';
import 'play_actions.dart';
import 'player_quality.dart';
import 'download_parts.dart';
import 'episode_info.dart';
import 'season_row.dart';
import 'title_page.dart' show mainFile;
import 'title_tabs.dart';

/// Runder Zurück-Knopf über dem Hintergrundbild.
class BackCircle extends StatelessWidget {
  const BackCircle({super.key});

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Material(
      color: skin.background.withValues(alpha: .5),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: context.l.back,
        constraints: const BoxConstraints.tightFor(width: 46, height: 46),
        onPressed: () => Navigator.of(context).maybePop(),
        icon: Icon(Icons.arrow_back, size: 20, color: skin.text),
      ),
    );
  }
}

/// Knopf mit Rand und Text, z. B. „Trailer“.
class GhostPill extends StatelessWidget {
  const GhostPill(this.label, {super.key, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Material(
      color: skin.background.withValues(alpha: .35),
      shape: StadiumBorder(
        side: BorderSide(color: skin.text.withValues(alpha: .25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bewertung einer Quelle: große Zahl, kleiner Name.
class Rating extends StatelessWidget {
  const Rating(this.value, this.source, {super.key});

  /// Ohne Wert steht ein Strich
  final String? value;
  final String source;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value ?? context.l.unknownValue,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: skin.text,
            ),
          ),
          TextSpan(text: ' $source'),
        ],
      ),
      style: TextStyle(fontSize: 14, color: skin.body),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.heading, required this.children});

  final String heading;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      decoration: BoxDecoration(
        color: skin.text.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            heading.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: skin.muted,
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// „4K HDR10 · 38,2 GB“: Bild und Größe einer Fassung
String versionLabel(MediaFile file) {
  final media = file.media;
  final gb = file.size / (1024 * 1024 * 1024);
  final size = gb >= 1
      ? '${gb.toStringAsFixed(1).replaceAll('.', ',')} GB'
      : '${(file.size / (1024 * 1024)).round()} MB';
  return [
    [?media?.resolution, ?media?.hdr].join(' '),
    size,
  ].where((part) => part.isNotEmpty).join(' · ');
}

/// Die Datei, deren Spuren die Karte zeigt: die gewählte Fassung, sonst die erste.
MediaFile? chosenFile(TitleDetail title, PlaybackChoice choice) =>
    title.files.where((f) => f.id == choice.fileId).firstOrNull ??
    mainFile(title);

/// Karte „Wiedergabe“: Fassung, Ton und Untertitel lassen sich vor dem Abspielen wählen;
/// der Player übernimmt die Wahl. Die Qualität lässt sich hier wählen, wenn der Server
/// umwandeln kann.
class PlaybackCard extends StatelessWidget {
  const PlaybackCard(this.title, {super.key, required this.choice});

  final TitleDetail title;
  final ValueNotifier<PlaybackChoice> choice;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return ValueListenableBuilder(
      valueListenable: choice,
      builder: (context, picked, _) {
        final file = chosenFile(title, picked);
        final media = file?.media;
        final audio = media?.audioLines ?? const <String>[];
        final subtitles = media?.subtitles ?? const <String>[];
        final audioIndex = picked.audio ?? media?.mainAudioIndex;
        final subtitleIndex = picked.subtitle ?? PlaybackChoice.noSubtitle;
        return _Card(
          heading: l.playback,
          children: [
            _ChoiceField<int>(
              l.playbackVersion,
              value: file?.id,
              options: [
                // Nur Filme haben mehrere Fassungen; bei Serien zählt die Folge
                for (final f in title.isShow ? [?file] : title.files)
                  (f.id, versionLabel(f)),
              ],
              onPick: (id) => choice.value = PlaybackChoice(fileId: id),
            ),
            _ChoiceField<int>(
              l.mediaAudio,
              value: audioIndex,
              options: [for (final (i, name) in audio.indexed) (i, name)],
              onPick: (i) => choice.value = picked.copyWith(audio: i),
            ),
            _ChoiceField<int>(
              l.mediaSubtitles,
              value: subtitleIndex,
              options: [
                (PlaybackChoice.noSubtitle, l.subtitlesOff),
                for (final (i, name) in subtitles.indexed)
                  // Bilduntertitel als eigene Datei zeigt nur die App
                  if (!kIsWeb ||
                      !(media!.imageSubtitles[i] && media.externalSubtitles[i]))
                    (i, name),
              ],
              onPick: (i) => choice.value = picked.copyWith(subtitle: i),
            ),
            if (media != null &&
                context.app.session.system?.transcode == true &&
                qualitiesFor(media).length > 1)
              _QualityField(media),
          ],
        );
      },
    );
  }
}

/// Feld „Qualität“ der Wiedergabe-Karte: wählt die Bildhöhe für dieses Gerät. Unter einer
/// kleineren als der Datei steht, dass der Server dann umwandelt.
class _QualityField extends StatelessWidget {
  const _QualityField(this.media);

  final MediaInfo media;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final settings = context.app.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final chosen = settings.maxHeight ?? 0;
        final converts = chosen > 0 && chosen < media.videoHeight;
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.l.playerQuality,
                style: TextStyle(fontSize: 12, color: skin.muted),
              ),
              const SizedBox(height: 6),
              PopupMenuButton<int>(
                tooltip: context.l.playerQuality,
                position: PopupMenuPosition.under,
                onSelected: (height) =>
                    settings.setMaxHeight(height == 0 ? null : height),
                itemBuilder: (context) => [
                  for (final height in qualitiesFor(media))
                    CheckedPopupMenuItem(
                      value: height,
                      checked: height == (converts ? chosen : 0),
                      child: Text(qualityName(context, height)),
                    ),
                ],
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: skin.text.withValues(alpha: .07),
                    borderRadius: BorderRadius.circular(12),
                    border: converts ? Border.all(color: skin.accent) : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          qualityName(context, converts ? chosen : 0),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(Icons.arrow_drop_down, size: 20, color: skin.text),
                    ],
                  ),
                ),
              ),
              if (converts)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 4, right: 8),
                        child: CircleAvatar(
                          radius: 4,
                          backgroundColor: skin.accent,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          context.l.playbackQualityHint,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.45,
                            color: skin.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Auswahlfeld der Wiedergabe-Karte. Mit nur einer Möglichkeit zeigt es sie ohne Pfeil.
class _ChoiceField<T> extends StatelessWidget {
  const _ChoiceField(
    this.label, {
    required this.value,
    required this.options,
    required this.onPick,
  });

  final String label;
  final T? value;
  final List<(T, String)> options;
  final ValueChanged<T> onPick;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final shown = options.where((o) => o.$1 == value).firstOrNull?.$2 ?? '';
    final box = Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: skin.text.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              shown.isEmpty ? context.l.unknownValue : shown,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
          if (options.length > 1)
            Icon(Icons.arrow_drop_down, size: 20, color: skin.text),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: skin.muted)),
          const SizedBox(height: 6),
          if (options.length > 1)
            PopupMenuButton<T>(
              tooltip: label,
              position: PopupMenuPosition.under,
              onSelected: onPick,
              itemBuilder: (context) => [
                for (final (option, name) in options)
                  CheckedPopupMenuItem(
                    value: option,
                    checked: option == value,
                    child: Text(name),
                  ),
              ],
              child: box,
            )
          else
            box,
        ],
      ),
    );
  }
}

/// Karte „Details“. Regie und Studio kommen mit TMDB.
class DetailsCard extends StatelessWidget {
  const DetailsCard(this.media, {super.key, required this.title});

  final MediaInfo? media;
  final TitleDetail title;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final dash = l.unknownValue;
    final rows = [
      (title.isShow ? l.creator : l.director, title.directors),
      (l.studio, title.studios.join(', ')),
      (l.detailFile, [?media?.videoCodec, ?media?.resolution].join(' · ')),
      (l.sources, title.sourceNames),
      if (title.folder case final folder?) (l.detailFolder, folder),
    ];
    return _Card(
      heading: l.details,
      children: [
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 108,
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 13, color: skin.muted),
                  ),
                ),
                Expanded(
                  child: Text(
                    value.isEmpty ? dash : value,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Staffeln einer Serie nach dem Entwurf: eine Reihe mit den Covern der Staffeln, darunter
/// die Folgen als Bildkacheln. Auf dem Handy Reiter je Staffel.
class Seasons extends StatefulWidget {
  const Seasons(this.title, {super.key, required this.actions});

  final TitleDetail title;
  final TitleActions actions;

  List<Season> get seasons => title.seasons;

  @override
  State<Seasons> createState() => SeasonsState();
}

class SeasonsState extends State<Seasons> {
  // Specials stehen vorn in der Liste; angezeigt wird zuerst die erste richtige Staffel
  late int _selected = widget.seasons
      .indexWhere((s) => s.number > 0)
      .clamp(0, widget.seasons.length - 1);

  /// Statt der Folgen stehen die Extras da (Kachel hinter den Staffeln)
  bool _extras = false;

  /// Statt der Folgen die Extras zeigen, wie ein Tipp auf die Kachel
  void showExtras() => setState(() => _extras = true);

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final season = widget.seasons[_selected];
    final actions = widget.actions;
    final seen = season.episodes.where((e) => e.seen).length;
    final allSeen = seen > 0 && seen == season.episodes.length;
    void toggleSeason() => actions.setSeen(!allSeen, season: season.number);
    // „Als Nächstes“ gibt es erst, wenn die Serie angefangen ist
    final order = episodesOf(widget.title);
    final nextFile = order.any((i) => i.file.seen || i.file.positionS > 0)
        ? order[nextIndex(order)].file.id
        : null;
    final phone = Layout.of(context) == Layout.phone;
    void info(Episode episode) => showEpisodeInfo(
      context,
      episode: episode,
      season: season.number,
      actions: actions,
    );
    final covers = SeasonCovers(
      widget.title,
      compact: phone,
      selected: _extras ? null : _selected,
      onSelect: (i) => setState(() {
        _selected = i;
        _extras = false;
      }),
      onExtras: () => setState(() => _extras = true),
    );
    if (phone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.seasonsHeading,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          covers,
          if (_extras) ...[
            const SizedBox(height: 12),
            ExtrasList(widget.title, actions: actions),
          ] else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l.episodesSeen(seen, season.episodes.length),
                    style: TextStyle(fontSize: 12, color: skin.muted),
                  ),
                  InkWell(
                    onTap: toggleSeason,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        allSeen ? l.allUnseen : l.allSeen,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: skin.accent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (canDownload(context))
              Align(
                alignment: Alignment.centerLeft,
                child: DownloadSeasonButton(
                  title: widget.title,
                  season: season,
                ),
              ),
            for (final episode in season.episodes)
              _EpisodeRow(
                episode,
                download: canDownload(context)
                    ? (widget.title, season.number)
                    : null,
                next: episode.file?.id == nextFile && nextFile != null,
                onPlay: actions.play,
                onInfo: () => info(episode),
              ),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 14,
          runSpacing: 12,
          children: [
            Text(
              l.seasonsHeading,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            if (!_extras)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 14,
                runSpacing: 8,
                children: [
                  // Mit Namen der Staffel: Die gewählte Kachel kann aus dem Bild gescrollt sein
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: season.number == 0
                              ? l.specials
                              : l.seasonNumber(season.number),
                          style: TextStyle(
                            color: skin.text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text:
                              ' · ${l.episodesSeen(seen, season.episodes.length)}',
                        ),
                      ],
                    ),
                    style: TextStyle(fontSize: 14, color: skin.body),
                  ),
                  Material(
                    color: Colors.transparent,
                    shape: StadiumBorder(
                      side: BorderSide(color: skin.text.withValues(alpha: .2)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: toggleSeason,
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            allSeen ? l.markSeasonUnseen : l.markSeasonSeen,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (canDownload(context))
                    DownloadSeasonButton(title: widget.title, season: season),
                ],
              ),
          ],
        ),
        const SizedBox(height: 20),
        covers,
        const SizedBox(height: 20),
        if (_extras)
          ExtrasList(widget.title, actions: actions)
        else
          LayoutBuilder(
            builder: (context, box) {
              const gap = 18.0;
              // Vier Spalten wie im Entwurf, auch auf dem iPad hochkant
              final columns = box.maxWidth >= 700 ? 4 : 3;
              final width = (box.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final episode in season.episodes)
                    SizedBox(
                      width: width,
                      child: _EpisodeCard(
                        episode,
                        download: canDownload(context)
                            ? (widget.title, season.number)
                            : null,
                        next: episode.file?.id == nextFile && nextFile != null,
                        onPlay: actions.play,
                        onInfo: () => info(episode),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// Eine Folge auf dem Handy: kleines Bild links, daneben Nummer, Name und Angaben.
class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow(
    this.episode, {
    required this.next,
    this.download,
    required this.onPlay,
    required this.onInfo,
  });

  final Episode episode;

  /// Titel und Staffel für den Download-Knopf; `null`: kein Herunterladen
  final (TitleSummary, int)? download;

  /// Mit dieser Folge geht es weiter
  final bool next;
  final Future<void> Function({int? fileId, bool random, bool fromStart})
  onPlay;

  /// Tipp auf Name oder Text: das Fenster mit der Beschreibung
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final file = episode.file;
    final seconds = file?.media?.durationS;
    final aired = DateTime.tryParse(episode.aired ?? '');
    // Das Bild spielt ab; Name und Text öffnen die Beschreibung
    return InkWell(
      onTap: onInfo,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(8),
        // Die nächste Folge ist wie im Entwurf hervorgehoben
        decoration: next
            ? BoxDecoration(
                color: skin.accent.withValues(alpha: .09),
                border: Border.all(color: skin.accent.withValues(alpha: .35)),
                borderRadius: BorderRadius.circular(18),
              )
            : null,
        child: Row(
          children: [
            GestureDetector(
              onTap: file == null ? null : () => onPlay(fileId: file.id),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 124,
                  height: 70,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      episode.hasThumb
                          ? ApiImage(episode.thumbPath)
                          : const Blank(radius: 0),
                      _Progress(file, height: 3),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${l.episodeShort(episode.number)}  ',
                          style: TextStyle(color: skin.accent),
                        ),
                        TextSpan(
                          text: episode.name ?? l.episodeNumber(episode.number),
                        ),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  // Stand der Folge; ohne Stand Länge und Sendetag
                  Text(
                    [
                      if (episode.seen)
                        l.statusSeen
                      else if (next)
                        l.statusNext,
                      if (seconds != null) l.minutes((seconds / 60).round()),
                      if (aired != null && !episode.seen && !next)
                        MaterialLocalizations.of(
                          context,
                        ).formatShortDate(aired),
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: next ? skin.accent : skin.muted,
                    ),
                  ),
                ],
              ),
            ),
            if ((download, episode.file) case (
              (final title, final number)?,
              final f?,
            )) ...[
              const SizedBox(width: 8),
              DownloadBadge(
                title: title,
                file: f,
                season: number,
                episode: episode,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EpisodeCard extends StatelessWidget {
  const _EpisodeCard(
    this.episode, {
    required this.next,
    this.download,
    required this.onPlay,
    required this.onInfo,
  });

  final Episode episode;

  /// Titel und Staffel für den Download-Knopf; `null`: kein Herunterladen
  final (TitleSummary, int)? download;

  /// Mit dieser Folge geht es weiter
  final bool next;
  final Future<void> Function({int? fileId, bool random, bool fromStart})
  onPlay;

  /// Tipp auf Name oder Text: das Fenster mit der Beschreibung
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final file = episode.file;
    final seconds = file?.media?.durationS;
    final aired = DateTime.tryParse(episode.aired ?? '');
    // Das Bild spielt ab; Name und Text öffnen die Beschreibung
    return InkWell(
      onTap: onInfo,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              onTap: file == null ? null : () => onPlay(fileId: file.id),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (episode.hasThumb)
                        ApiImage(episode.thumbPath)
                      else
                        const Blank(radius: 0),
                      Positioned(
                        left: 10,
                        top: 10,
                        child: Container(
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: ShapeDecoration(
                            color: skin.background.withValues(alpha: .72),
                            shape: const StadiumBorder(),
                          ),
                          child: Center(
                            widthFactor: 1,
                            child: Text(
                              l.episodeShort(episode.number),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if ((download, file) case (
                        (final title, final number)?,
                        final f?,
                      ))
                        Positioned(
                          // Neben dem Haken „gesehen“
                          right: episode.seen ? 42 : 10,
                          top: 10,
                          child: DownloadBadge(
                            title: title,
                            file: f,
                            season: number,
                            episode: episode,
                          ),
                        ),
                      if (episode.seen)
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: skin.background.withValues(alpha: .75),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.check,
                              size: 16,
                              color: skin.accent,
                            ),
                          ),
                        ),
                      _Progress(file, height: 4),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          episode.name ?? l.episodeNumber(episode.number),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (seconds != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          l.minutes((seconds / 60).round()),
                          style: TextStyle(fontSize: 12, color: skin.muted),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Stand der Folge; ohne Stand der Sendetag
                  Text(
                    episode.seen
                        ? l.statusSeen
                        : next
                        ? l.statusNext
                        : aired == null
                        ? ''
                        : MaterialLocalizations.of(
                            context,
                          ).formatShortDate(aired),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: next ? skin.accent : skin.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fortschritt einer Folge am unteren Bildrand: voll, wenn sie gesehen ist; ohne Stand nichts.
class _Progress extends StatelessWidget {
  const _Progress(this.file, {required this.height});

  final MediaFile? file;
  final double height;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final value = file == null
        ? 0.0
        : file!.seen
        ? 1.0
        : file!.progress;
    if (value <= 0) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.bottomCenter,
      child: LinearProgressIndicator(
        value: value,
        minHeight: height,
        color: skin.accent,
        backgroundColor: skin.text.withValues(alpha: .2),
      ),
    );
  }
}
