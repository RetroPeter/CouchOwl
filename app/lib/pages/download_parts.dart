import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/downloads.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import 'settings_panels.dart' show say;

/// Darf dieses Gerät mit diesem Konto herunterladen? Nur in den Apps und mit Recht.
bool canDownload(BuildContext context) {
  final user = context.app.session.user;
  return Downloads.instance.supported &&
      user != null &&
      (user.isAdmin || user.canDownload);
}

/// „1,2 GB“ bzw. „512 MB“
String sizeText(int bytes) {
  const gb = 1024 * 1024 * 1024;
  if (bytes >= gb) {
    return '${(bytes / gb).toStringAsFixed(1).replaceAll('.', ',')} GB';
  }
  return '${(bytes / (1024 * 1024)).round()} MB';
}

/// Holt einen signierten Link und gibt den Download an das System.
Future<void> startDownload(
  BuildContext context, {
  required TitleSummary title,
  required MediaFile file,
  int? season,
  Episode? episode,
}) async {
  final session = context.app.session;
  try {
    final link = await session.api.post<Json>('${file.apiPath}/download-link');
    await Downloads.instance.add(
      DownloadItem(
        fileId: file.id,
        titleId: title.id,
        title: title.title,
        isShow: title.isShow,
        size: file.size,
        name: file.name,
        season: season,
        episode: episode?.number,
        episodeName: episode?.name,
      ),
      '${session.origin}${link['url']}',
    );
  } on ApiException catch (e) {
    if (context.mounted) say(context, errorText(context, e));
  }
}

/// Stand eines Downloads als kurze Marke: „✓ Geladen“, „64 %“ oder der Knopf zum Laden
class DownloadBadge extends StatelessWidget {
  const DownloadBadge({
    super.key,
    required this.title,
    required this.file,
    this.season,
    this.episode,
  });

  final TitleSummary title;
  final MediaFile file;
  final int? season;
  final Episode? episode;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return ListenableBuilder(
      listenable: Downloads.instance,
      builder: (context, _) {
        final item = Downloads.instance.of(file.id);
        // Kein Symbol: Es lädt noch, dann steht dort ein kleiner grüner Ring
        final (IconData? icon, text, color) = switch (item?.state) {
          null => (Icons.download_rounded, null, skin.text),
          DownloadState.done => (Icons.check, l.downloaded, Skin.success),
          DownloadState.failed => (
            Icons.error_outline,
            l.downloadFailed,
            Skin.danger,
          ),
          _ => (null, '${((item?.progress ?? 0) * 100).round()} %', skin.text),
        };
        return Semantics(
          button: item == null,
          label: text ?? l.download,
          child: GestureDetector(
            onTap: item == null
                ? () => startDownload(
                    context,
                    title: title,
                    file: file,
                    season: season,
                    episode: episode,
                  )
                : null,
            child: Container(
              height: 26,
              padding: EdgeInsets.symmetric(horizontal: text == null ? 5 : 9),
              decoration: ShapeDecoration(
                color: skin.background.withValues(alpha: .72),
                shape: const StadiumBorder(),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null)
                    Icon(icon, size: 16, color: color)
                  else
                    SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        value: item?.progress,
                        strokeWidth: 2.5,
                        strokeCap: StrokeCap.round,
                        color: Skin.success,
                        backgroundColor: skin.text.withValues(alpha: .25),
                      ),
                    ),
                  if (text != null) ...[
                    const SizedBox(width: 4),
                    Text(
                      text,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Runder Knopf im Kopf der Filmseite: grüner Ring beim Laden, grün gefüllt mit Haken,
/// wenn geladen, rot gefüllt mit Ausrufezeichen nach einem Fehler (ein Tipp lädt neu).
class DownloadCircle extends StatelessWidget {
  const DownloadCircle({super.key, required this.title, required this.file});

  final TitleSummary title;
  final MediaFile file;

  static const _size = 52.0;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return ListenableBuilder(
      listenable: Downloads.instance,
      builder: (context, _) {
        final item = Downloads.instance.of(file.id);
        Future<void> start() async {
          if (item != null) await Downloads.instance.remove(file.id);
          if (context.mounted) {
            await startDownload(context, title: title, file: file);
          }
        }

        return switch (item?.state) {
          null => GhostCircle(
            icon: Icons.download_rounded,
            label: l.download,
            size: _size,
            iconSize: 26,
            onTap: start,
          ),
          DownloadState.done => _FilledCircle(
            color: Skin.success,
            icon: Icons.check_rounded,
            label: l.downloaded,
          ),
          DownloadState.failed => _FilledCircle(
            color: Skin.danger,
            icon: Icons.priority_high_rounded,
            label: l.downloadFailed,
            onTap: start,
          ),
          _ => Semantics(
            label: '${((item?.progress ?? 0) * 100).round()} %',
            child: SizedBox.square(
              dimension: _size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: skin.background.withValues(alpha: .35),
                        border: Border.all(
                          color: skin.text.withValues(alpha: .25),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      value: item!.progress,
                      strokeWidth: 3,
                      strokeCap: StrokeCap.round,
                      color: Skin.success,
                      backgroundColor: Colors.transparent,
                    ),
                  ),
                  // Wartet: noch kein Fortschritt, dann das Symbol statt 0 %
                  if (item.state == DownloadState.waiting)
                    Icon(Icons.download_rounded, size: 26, color: skin.text)
                  else
                    Text(
                      '${(item.progress * 100).round()}\u202f%',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ),
          ),
        };
      },
    );
  }
}

class _FilledCircle extends StatelessWidget {
  const _FilledCircle({
    required this.color,
    required this.icon,
    required this.label,
    this.onTap,
  });

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: label,
      child: Material(
        color: color,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: DownloadCircle._size,
            child: Icon(icon, size: 26, color: const Color(0xFF111214)),
          ),
        ),
      ),
    );
  }
}

/// „⤓ Staffel 1 herunterladen · 2,1 GB“: alle Folgen mit Datei, die noch fehlen
class DownloadSeasonButton extends StatelessWidget {
  const DownloadSeasonButton({
    super.key,
    required this.title,
    required this.season,
  });

  final TitleSummary title;
  final Season season;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return ListenableBuilder(
      listenable: Downloads.instance,
      builder: (context, _) {
        final missing = [
          for (final e in season.episodes)
            if (e.file case final f? when Downloads.instance.of(f.id) == null)
              (e, f),
        ];
        final loading = [
          for (final e in season.episodes)
            if (e.file case final f?) ?Downloads.instance.of(f.id),
        ];
        // Lädt noch etwas aus der Staffel, füllt sich der Knopf grün
        if (loading.any(
          (i) =>
              i.state != DownloadState.done && i.state != DownloadState.failed,
        )) {
          return _SeasonProgress(season: season.number, items: loading);
        }
        if (missing.isEmpty) return const SizedBox.shrink();
        final bytes = missing.fold<int>(0, (sum, m) => sum + m.$2.size);
        return Material(
          color: Colors.transparent,
          shape: StadiumBorder(
            side: BorderSide(color: skin.text.withValues(alpha: .2)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              for (final (episode, file) in missing) {
                if (!context.mounted) return;
                await startDownload(
                  context,
                  title: title,
                  file: file,
                  season: season.number,
                  episode: episode,
                );
              }
            },
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.download_rounded, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    l.downloadSeason(season.number, sizeText(bytes)),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Staffelknopf beim Laden: grün gefüllt nach dem Anteil der schon geladenen Bytes
class _SeasonProgress extends StatelessWidget {
  const _SeasonProgress({required this.season, required this.items});

  final int season;
  final List<DownloadItem> items;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final total = items.fold<int>(0, (sum, i) => sum + i.size);
    final loaded = items.fold<double>(
      0,
      (sum, i) =>
          sum + (i.state == DownloadState.done ? 1 : i.progress) * i.size,
    );
    final share = total > 0 ? loaded / total : 0.0;
    final done = items.where((i) => i.state == DownloadState.done).length;
    return Container(
      height: 42,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        shape: StadiumBorder(
          side: BorderSide(color: skin.text.withValues(alpha: .2)),
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: share,
              child: ColoredBox(color: Skin.success.withValues(alpha: .22)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.download_rounded, size: 18),
                const SizedBox(width: 6),
                Text(
                  context.l.downloadSeasonLoading(
                    season,
                    done,
                    items.length,
                    (share * 100).round(),
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
