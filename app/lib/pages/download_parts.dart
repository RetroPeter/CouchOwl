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
        final (icon, text, color) = switch (item?.state) {
          null => (Icons.download_rounded, null, skin.text),
          DownloadState.done => (Icons.check, l.downloaded, skin.accent),
          DownloadState.failed => (
            Icons.error_outline,
            l.downloadFailed,
            Skin.danger,
          ),
          _ => (
            Icons.downloading_rounded,
            '${((item?.progress ?? 0) * 100).round()} %',
            skin.text,
          ),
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
                  Icon(icon, size: 16, color: color),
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

/// Runder Knopf im Kopf der Filmseite
class DownloadCircle extends StatelessWidget {
  const DownloadCircle({super.key, required this.title, required this.file});

  final TitleSummary title;
  final MediaFile file;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return ListenableBuilder(
      listenable: Downloads.instance,
      builder: (context, _) {
        final item = Downloads.instance.of(file.id);
        return GhostCircle(
          icon: switch (item?.state) {
            null || DownloadState.failed => Icons.download_rounded,
            DownloadState.done => Icons.download_done_rounded,
            _ => Icons.downloading_rounded,
          },
          label: switch (item?.state) {
            null || DownloadState.failed => l.download,
            DownloadState.done => l.downloaded,
            _ => '${((item?.progress ?? 0) * 100).round()} %',
          },
          size: 52,
          active: item?.state == DownloadState.done,
          onTap: item == null || item.state == DownloadState.failed
              ? () async {
                  if (item != null) await Downloads.instance.remove(file.id);
                  if (context.mounted) {
                    await startDownload(context, title: title, file: file);
                  }
                }
              : null,
        );
      },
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
