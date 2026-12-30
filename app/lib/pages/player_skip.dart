import 'package:flutter/material.dart';

import '../core/app_settings.dart';
import '../core/media.dart';
import '../core/playback.dart';
import '../core/texts.dart';
import '../widgets/api_image.dart';

/// Was der Player an dieser Stelle anbietet: Intro oder Abspann überspringen oder die
/// nächste Folge mit Countdown.
sealed class SkipOffer {
  const SkipOffer();
}

/// Knopf „Intro überspringen“ bzw. „Abspann überspringen“ bis [target]
class SkipTo extends SkipOffer {
  const SkipTo(this.target, {required this.credits, required this.auto});

  final Duration target;
  final bool credits;

  /// Eingestellt ist „automatisch springen“
  final bool auto;
}

/// Karte „Nächste Folge in …“; bei null Sekunden geht es weiter.
class NextUp extends SkipOffer {
  const NextUp(this.left, this.total);

  final Duration left;
  final Duration total;
}

/// Entscheidet aus Stelle, erkannten Abschnitten und Einstellungen, was zu sehen ist.
/// Ohne erkannten Abspann erscheint die Karte so, dass ihr Countdown mit der Folge endet.
SkipOffer? skipOfferAt({
  required Duration position,
  required Duration duration,
  required MediaFile file,
  required bool hasNext,
  required bool nextCancelled,
  required AppSettings settings,
}) {
  const margin = Duration(seconds: 1);
  if (file.intro case final intro?
      when settings.skipIntro != SkipMode.off &&
          position >= intro.from &&
          position < intro.to - margin) {
    return SkipTo(
      intro.to,
      credits: false,
      auto: settings.skipIntro == SkipMode.auto,
    );
  }
  if (duration <= Duration.zero) return null;
  final countdown = Duration(seconds: settings.nextCountdown);
  if (hasNext && settings.autoplayNext && !nextCancelled) {
    final start = file.credits ?? duration - countdown;
    if (position >= start) {
      final left = countdown - (position - start);
      return NextUp(left < Duration.zero ? Duration.zero : left, countdown);
    }
    return null;
  }
  if (file.credits case final credits?
      when settings.skipCredits != SkipMode.off &&
          position >= credits &&
          position < duration - margin) {
    return SkipTo(
      duration,
      credits: true,
      auto: settings.skipCredits == SkipMode.auto,
    );
  }
  return null;
}

/// „Intro überspringen ⏭“ unten rechts
class SkipButton extends StatelessWidget {
  const SkipButton({super.key, required this.credits, required this.onTap});

  final bool credits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Material(
      color: const Color(0x8C111214),
      shape: const StadiumBorder(side: BorderSide(color: Color(0x4DFFFFFF))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                credits ? l.skipCredits : l.skipIntro,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.skip_next_rounded, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

/// Karte mit Bild der nächsten Folge, Countdown, „Jetzt abspielen“ und „Abbrechen“
class NextUpCard extends StatelessWidget {
  const NextUpCard({
    super.key,
    required this.offer,
    required this.next,
    required this.image,
    required this.onPlay,
    required this.onCancel,
  });

  final NextUp offer;
  final PlayItem next;

  /// Vorschaubild der Folge, falls vorhanden
  final Widget? image;
  final VoidCallback onPlay;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final accent = Theme.of(context).colorScheme.primary;
    final seconds = (offer.left.inMilliseconds / 1000).ceil();
    final episode = next.episode;
    final done = offer.total == Duration.zero
        ? 1.0
        : 1 - offer.left.inMilliseconds / offer.total.inMilliseconds;
    const muted = Color(0xFF9A9EA8);
    return Container(
      width: 360,
      decoration: BoxDecoration(
        color: const Color(0xEB17181C),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x1AFFFFFF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 130,
                    height: 74,
                    child: image ?? const ColoredBox(color: Color(0xFF2C2E33)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.nextEpisodeIn(seconds),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        episode?.name ?? next.file.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      if (episode != null && next.season != null)
                        Text(
                          l.episodeLong(next.season!, episode.number),
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          LinearProgressIndicator(
            value: done.clamp(0, 1),
            minHeight: 3,
            color: accent,
            backgroundColor: const Color(0x1FFFFFFF),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                FilledButton.icon(
                  onPressed: onPlay,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(l.playNow),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Color(0x4DFFFFFF)),
                  ),
                  child: Text(l.cancel),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Knopf oder Karte über dem Balken, unten rechts; `null`, wenn nichts anzubieten ist
Widget? skipLayer(
  SkipOffer? offer, {
  required PlayItem? next,
  required ValueChanged<Duration> onSeek,
  required VoidCallback onNext,
  required VoidCallback onCancel,
}) {
  final child = switch (offer) {
    SkipTo(:final target, :final credits) => SkipButton(
      credits: credits,
      onTap: () => onSeek(target),
    ),
    final NextUp offer when next != null => NextUpCard(
      offer: offer,
      next: next,
      image: switch (next.episode) {
        final e? when e.hasThumb => ApiImage(e.thumbPath),
        _ => null,
      },
      onPlay: onNext,
      onCancel: onCancel,
    ),
    _ => null,
  };
  if (child == null) return null;
  return SafeArea(
    child: Align(
      alignment: Alignment.bottomRight,
      child: Padding(
        padding: const EdgeInsets.only(right: 28, bottom: 130),
        child: child,
      ),
    ),
  );
}
