import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../core/api.dart';
import '../core/device_caps.dart' as device;
import '../core/media.dart';
import '../core/models.dart';
import '../core/playback.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../core/transcode.dart';
import '../theme/skin.dart';
import '../core/music.dart' show MusicPlayer;
import '../widgets/ambient.dart';
import 'music_page.dart';
import 'player_tracks.dart';

/// Baut die Seite, die einen Auftrag abspielt. Tests setzen hier eine Attrappe ein: Der
/// echte Player braucht den Abspielkern des Geräts.
Widget Function(PlayRequest) playerBuilder = PlayerPage.new;

/// Öffnet den Player und kehrt zurück, wenn er geschlossen ist. Der Stand ist dann gespeichert.
Future<void> openPlayer(BuildContext context, PlayRequest request) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            Tinted(color: request.color, child: playerBuilder(request)),
      ),
    );

/// „S1 · F2 „Nachtschicht““ oder nur die Nummern, wenn die Folge keinen Namen hat.
String episodeLine(BuildContext context, PlayItem item) {
  final l = context.l;
  final episode = item.episode;
  if (episode == null) return '';
  final numbers = l.episodeLabel(item.season ?? 0, episode.number);
  return episode.name == null ? numbers : '$numbers „${episode.name}“';
}

/// Der Player nach dem Entwurf: Bild über die ganze Fläche, darüber Kopfzeile, Leiste zum
/// Spulen und die Knöpfe. Spielt die Datei unverändert ab, wenn das Gerät sie kann; sonst
/// wandelt der Server um, was nötig ist.
class PlayerPage extends StatefulWidget {
  const PlayerPage(this.request, {super.key});

  final PlayRequest request;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  static const _skip = Duration(seconds: 10);

  /// Erst ab hier lohnt Fortsetzen; davor beginnt die Datei von vorn
  static const _resumeFrom = 5.0;

  final _player = Player();
  late final _video = VideoController(_player);
  late final Api _api = context.app.session.api;
  final _subscriptions = <StreamSubscription<Object?>>[];
  late int _index = widget.request.index;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _buffer = Duration.zero;
  bool _playing = false;
  bool _buffering = true;
  Tracks _tracks = const Tracks();
  String? _error;

  /// Stelle unter dem Finger, solange an der Leiste gezogen wird
  double? _dragging;
  bool _controls = true;

  /// Die Vorgaben für Ton und Untertitel sind für diese Datei schon angewendet
  bool _preferred = false;
  bool _leaving = false;

  static final _caps = DeviceCaps(
    everything: device.playsEverything,
    canPlay: device.canPlay,
  );

  /// Weg der laufenden Datei: unverändert oder umgewandelt
  StreamPlan _plan = const StreamPlan.direct();

  /// Bei Umwandlung beginnt der Datenstrom an dieser Stelle der Datei; der Abspielkern
  /// zählt von dort ab null
  Duration _offset = Duration.zero;

  /// Im Browser gewählte Tonspur und eingebrannter Untertitel (Nummer in der Datei)
  int? _audio;
  int? _burn;

  /// Die Datei läuft wirklich; davor gilt eine Meldung des Abspielkerns als Fehlstart
  bool _started = false;
  bool? _serverConverts;

  /// Ziel eines Sprungs, solange der neue Datenstrom noch nicht läuft
  Duration? _pending;
  Timer? _seeking;

  /// In den Apps gewählte Spuren, die einen neuen Datenstrom überdauern sollen
  Track? _keep;
  Timer? _hide;
  Timer? _saver;

  PlayItem get _item => widget.request.items[_index];
  PlayItem? get _next => _index + 1 < widget.request.items.length
      ? widget.request.items[_index + 1]
      : null;

  @override
  void initState() {
    super.initState();
    // Auf dem Handy quer und ohne Systemleisten; auf Geräten ohne Drehung ohne Wirkung
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // Über dem Film schwebt keine Musikleiste, und Musik läuft nicht mit
    MusicBarHost.hidden.value++;
    MusicPlayer.instance.silence();
    void on<T>(Stream<T> stream, void Function(T) apply) => _subscriptions.add(
      stream.listen((value) {
        if (mounted) setState(() => apply(value));
      }),
    );
    final stream = _player.stream;
    on(stream.position, (v) {
      if (v > Duration.zero) _started = true;
      // Während eines Sprungs zählt noch der alte Datenstrom
      if (_pending == null) _position = _offset + v;
    });
    on(stream.duration, (v) {
      // Ein umgewandelter Datenstrom kennt seine Länge nicht; die steht in der Datei
      if (_plan.direct) _duration = v;
      if (v > Duration.zero) {
        _started = true;
        _error = null;
      }
    });
    on(stream.buffer, (v) => _buffer = _offset + v);
    on(stream.buffering, (v) => _buffering = v);
    on(stream.tracks, (v) {
      _tracks = v;
      _applyPreferred();
      _restoreTracks();
    });
    // Der Abspielkern meldet auch Kleinigkeiten (ein Untertitel, den er nicht lesen kann).
    // Als gescheitert gilt nur, was gar nicht erst anläuft.
    on(stream.error, (v) {
      if (!_started) _error = v;
    });
    on(stream.playing, (v) {
      _playing = v;
      _armHide();
      // Beim Anhalten sofort merken, nicht erst beim nächsten Takt
      if (!v) _save();
    });
    on(stream.completed, (done) {
      if (done) _finished();
    });
    _saver = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_playing) _save();
    });
    _open();
  }

  @override
  void dispose() {
    _hide?.cancel();
    _saver?.cancel();
    _seeking?.cancel();
    MusicBarHost.hidden.value--;
    if (device.isFullscreen) device.toggleFullscreen();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _player.dispose();
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// Kann der Server umwandeln? Nach einem Neustart der App ist das noch nicht bekannt.
  Future<bool> _converts() async {
    final session = context.app.session;
    try {
      return session.system?.transcode ??
          (await _api.identify())['transcode'] == true;
    } on Object {
      return false;
    }
  }

  /// Öffnet die Datei. [at] setzt an dieser Stelle neu an (Sprung in einem umgewandelten
  /// Datenstrom, andere Tonspur oder Qualität); ohne [at] beginnt eine neue Datei.
  Future<void> _open({Duration? at}) async {
    final file = _item.file;
    final resume = at != null;
    final play = !resume || _playing;
    setState(() {
      _error = null;
      _buffering = true;
      _started = false;
      if (!resume) {
        _position = _duration = _buffer = Duration.zero;
        _audio = _burn = _keep = null;
      }
    });
    try {
      // Eine Karte nur für diese Datei: Das Zugriffstoken liefe mitten im Film ab
      final ticket =
          (await _api.post<Json>('${file.apiPath}/ticket'))['ticket'] as String;
      _serverConverts ??= await _converts();
      if (!mounted) return;
      // Ein Sprung zu einem Kapitel gilt nur für die erste Datei des Auftrags
      final jump = _index == widget.request.index
          ? widget.request.startAt
          : null;
      final start =
          at ??
          jump ??
          (file.positionS > _resumeFrom
              ? Duration(milliseconds: (file.positionS * 1000).round())
              : Duration.zero);
      // Trailer und Zusatzmaterial laufen immer unverändert
      final plan = file.isExtra
          ? const StreamPlan.direct()
          : planFor(
              file.media,
              caps: _caps,
              serverConverts: _serverConverts!,
              maxHeight: context.app.settings.maxHeight,
              audio: _audio,
              burn: _burn,
            );
      final base = '${_api.baseUrl}${file.apiPath}';
      final url = plan.direct
          ? '$base/stream'
          : '$base/transcode?${plan.query(start.inMilliseconds / 1000)}';
      if (!resume) _preferred = false;
      setState(() {
        _plan = plan;
        _pending = null;
        _offset = plan.direct ? Duration.zero : start;
        if (!plan.direct) {
          _position = start;
          _duration = Duration(
            milliseconds: ((file.media?.durationS ?? 0) * 1000).round(),
          );
        }
      });
      await _player.open(
        Media(
          // Im Browser kann ein Video keine Kopfzeilen schicken
          kIsWeb ? '$url${plan.direct ? '?' : '&'}ticket=$ticket' : url,
          httpHeaders: kIsWeb ? null : {'x-stream-ticket': ticket},
          // Ein umgewandelter Datenstrom beginnt schon an der richtigen Stelle
          start: plan.direct && start > Duration.zero ? start : null,
        ),
        play: play,
      );
      if (plan.silent && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l.playerNoAudio)));
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    }
  }

  /// Dieselbe Datei an derselben Stelle neu holen: andere Tonspur, Untertitel oder Qualität.
  Future<void> _reopen() {
    if (_caps.everything) _keep = _player.state.track;
    return _open(at: _position);
  }

  /// In den Apps trägt ein umgewandelter Datenstrom alle Spuren; die gewählten gelten weiter.
  void _restoreTracks() {
    final keep = _keep;
    if (keep == null) return;
    final audio = _tracks.audio.where((t) => t.id == keep.audio.id).firstOrNull;
    final subtitle = _tracks.subtitle
        .where((t) => t.id == keep.subtitle.id)
        .firstOrNull;
    if (audio == null && subtitle == null) return;
    _keep = null;
    if (audio != null) _player.setAudioTrack(audio);
    if (subtitle != null) _player.setSubtitleTrack(subtitle);
  }

  /// Springt an eine Stelle. Unverändert spult der Abspielkern selbst; umgewandelt
  /// beginnt der Server dort einen neuen Datenstrom.
  void _seekTo(Duration target) {
    final to = target < Duration.zero
        ? Duration.zero
        : target > _duration
        ? _duration
        : target;
    if (_plan.direct) {
      _player.seek(to);
      return;
    }
    setState(() => _position = _pending = to);
    // Mehrere Sprünge kurz hintereinander ergeben einen Aufruf, nicht fünf
    _seeking?.cancel();
    _seeking = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        if (_caps.everything) _keep = _player.state.track;
        _open(at: to);
      }
    });
  }

  /// Wählt einmal je Datei die Spuren nach „Einstellungen › Wiedergabe“: die bevorzugte
  /// Tonspur, falls die Datei sie hat, und Untertitel in der gewünschten Sprache.
  void _applyPreferred() {
    // Bis die Datei gelesen ist, kennt der Kern nur „automatisch“ und „keine“
    if (_preferred ||
        !_tracks.audio.any((t) => t.id != 'auto' && t.id != 'no')) {
      return;
    }
    _preferred = true;
    final settings = context.app.settings;
    bool speaks(String? language, String wanted) =>
        wanted.isNotEmpty &&
        language != null &&
        MediaInfo.languageName(language) == MediaInfo.languageName(wanted);
    final audio = _tracks.audio
        .where((t) => speaks(t.language, settings.audioLanguage))
        .firstOrNull;
    final subtitle = _tracks.subtitle
        .where((t) => speaks(t.language, settings.subtitleLanguage))
        .firstOrNull;
    if (audio != null) _player.setAudioTrack(audio);
    if (subtitle != null) _player.setSubtitleTrack(subtitle);
  }

  /// Meldet die Stelle an den Server. Fehler stören das Abspielen nicht.
  Future<void> _save() async {
    // Trailer und Zusatzmaterial merken sich keine Stelle
    if (_duration <= Duration.zero || _item.file.isExtra) return;
    try {
      await _api.put<void>('/files/${_item.file.id}/progress', {
        'position_s': _position.inMilliseconds / 1000,
        'duration_s': _duration.inMilliseconds / 1000,
      });
    } on ApiException {
      // Beim nächsten Takt wieder
    }
  }

  Future<void> _finished() async {
    await _save();
    if (!mounted) return;
    if (_next == null || !context.app.settings.autoplayNext) return _leave();
    setState(() => _index++);
    await _open();
  }

  /// Erst speichern, dann schließen: Die Seite davor lädt den Stand sofort neu.
  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    await _player.pause();
    await _save();
    if (mounted) Navigator.of(context).pop();
  }

  void _armHide() {
    _hide?.cancel();
    if (_playing) {
      _hide = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _controls = false);
      });
    }
  }

  void _show() {
    setState(() => _controls = true);
    _armHide();
  }

  void _seekBy(Duration step) {
    _seekTo(_position + step);
    _show();
  }

  void _fullscreen() {
    device.toggleFullscreen();
    // Der Browser schaltet einen Augenblick später um; dann stimmt das Symbol
    Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() {});
    });
  }

  static String _clock(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final minutes = two(d.inMinutes.remainder(60));
    final seconds = two(d.inSeconds.remainder(60));
    return d.inHours > 0
        ? '${d.inHours}:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  Future<void> _pickTracks() async {
    _hide?.cancel();
    final file = _item.file;
    await showTrackSheet(
      context,
      player: _player,
      tracks: _tracks,
      media: file.media,
      // Im Browser kennt der Abspielkern die Spuren nicht; sie stehen in den Daten der
      // Datei, und der Server sucht die gewählte heraus
      fromFile: !_caps.everything && file.media != null,
      converts: _serverConverts == true && !file.isExtra,
      audio: _audio,
      burn: _burn,
      onAudio: (index) {
        _audio = index;
        _reopen();
      },
      onBurn: (index) {
        _burn = index;
        _reopen();
      },
      onQuality: _reopen,
    );
    _armHide();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.space):
                _player.playOrPause,
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                _seekBy(-_skip),
            const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                _seekBy(_skip),
            const SingleActivator(LogicalKeyboardKey.keyF): _fullscreen,
          },
          child: Focus(
            autofocus: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Video(controller: _video, controls: NoVideoControls),
                // Tippen auf das Bild blendet die Bedienung ein und aus
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () =>
                      _controls ? setState(() => _controls = false) : _show(),
                  // Nur im Browser: Dort gibt es Vollbild, und der einfache Klick wartet
                  // sonst unnötig auf einen zweiten
                  onDoubleTap: device.canFullscreen ? _fullscreen : null,
                ),
                if (_error == null && _buffering)
                  const IgnorePointer(
                    child: Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ),
                if (_error case final error?)
                  _Failed(
                    // Die Meldung des Abspielkerns hilft nur bei der Fehlersuche
                    detail: error,
                    onBack: _leave,
                  )
                else
                  AnimatedOpacity(
                    opacity: _controls ? 1 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: IgnorePointer(
                      ignoring: !_controls,
                      child: _overlay(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _overlay() {
    final l = context.l;
    final skin = context.skin;
    final request = widget.request;
    final item = _item;
    final media = item.file.media;
    final quality = [?media?.resolution, ?media?.hdr].join(' ');
    final line = episodeLine(context, item);
    final length = _duration.inMilliseconds.toDouble();
    final at = (_dragging ?? _position.inMilliseconds.toDouble()).clamp(
      0.0,
      length,
    );
    final narrow = MediaQuery.sizeOf(context).width < 620;
    const white = Colors.white;
    const soft = Color(0xFFD9D9E0);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Abdunklung oben und unten, damit die Schrift auf jedem Bild lesbar ist; im
        // Stand zusätzlich von links für den Text
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, .25, .6, 1],
                colors: [
                  Colors.black.withValues(alpha: .6),
                  Colors.black.withValues(alpha: 0),
                  Colors.black.withValues(alpha: 0),
                  Colors.black.withValues(alpha: .9),
                ],
              ),
            ),
          ),
        ),
        if (!_playing)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  stops: const [0, .45, .75],
                  colors: [
                    Colors.black.withValues(alpha: .85),
                    Colors.black.withValues(alpha: .5),
                    Colors.black.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              narrow ? 16 : 40,
              narrow ? 12 : 22,
              narrow ? 16 : 40,
              narrow ? 16 : 30,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Circle(
                      icon: Icons.arrow_back,
                      label: l.back,
                      onTap: _leave,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            request.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: white,
                            ),
                          ),
                          if (line.isNotEmpty)
                            Text(
                              line,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: soft),
                            ),
                        ],
                      ),
                    ),
                    if (!narrow) ...[
                      PlanChip(
                        _plan,
                        quality: quality,
                        sourceHeight: media?.videoHeight,
                      ),
                      const SizedBox(width: 12),
                    ],
                    // Sperre und Fernseher kommen später
                    NotYet(
                      child: _Circle(
                        icon: Icons.lock_outline,
                        label: l.lockScreen,
                      ),
                    ),
                    const SizedBox(width: 12),
                    NotYet(
                      child: _Circle(icon: Icons.cast, label: l.castToTv),
                    ),
                  ],
                ),
                Expanded(
                  child: _playing
                      ? const SizedBox.shrink()
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    l.playerPaused.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.3,
                                      color: skin.accent,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    item.episode?.name ?? request.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -.6,
                                      height: 1,
                                      color: white,
                                    ),
                                  ),
                                  if (item.episode?.plot ?? request.plot
                                      case final plot?) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      plot,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.5,
                                        color: soft,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
                SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 5,
                    activeTrackColor: skin.accent,
                    inactiveTrackColor: white.withValues(alpha: .25),
                    secondaryActiveTrackColor: white.withValues(alpha: .35),
                    thumbColor: white,
                    overlayColor: skin.accent.withValues(alpha: .35),
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 8,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 14,
                    ),
                    trackShape: const RoundedRectSliderTrackShape(),
                  ),
                  child: Slider(
                    value: at,
                    max: length > 0 ? length : 1,
                    secondaryTrackValue: _buffer.inMilliseconds
                        .toDouble()
                        .clamp(0, length > 0 ? length : 1),
                    semanticFormatterCallback: (v) =>
                        _clock(Duration(milliseconds: v.round())),
                    onChanged: length > 0
                        ? (v) {
                            setState(() => _dragging = v);
                            _hide?.cancel();
                          }
                        : null,
                    onChangeEnd: (v) {
                      _seekTo(Duration(milliseconds: v.round()));
                      setState(() => _dragging = null);
                      _armHide();
                    },
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            text:
                                '${_clock(Duration(milliseconds: at.round()))} ',
                            children: [
                              TextSpan(
                                text: '/ ${_clock(_duration)}',
                                style: const TextStyle(
                                  color: soft,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (_item.file.media?.chapterAt(at / 1000)
                                  case (final number, final chapter)?)
                                TextSpan(
                                  text: chapter.title == null
                                      ? '  ·  ${l.chapterNumber(number)}'
                                      : '  ·  ${l.chapterNamed(number, chapter.title!)}',
                                  style: const TextStyle(
                                    color: soft,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: white,
                          ),
                        ),
                      ),
                    ),
                    _Circle(
                      icon: Icons.replay_10,
                      label: l.back10,
                      clear: true,
                      size: 44,
                      onTap: () => _seekBy(-_skip),
                    ),
                    SizedBox(width: narrow ? 12 : 26),
                    Semantics(
                      button: true,
                      label: _playing ? l.pause : l.play,
                      child: Material(
                        color: white,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            _player.playOrPause();
                            _show();
                          },
                          child: SizedBox.square(
                            dimension: 58,
                            child: Icon(
                              _playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 30,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: narrow ? 12 : 26),
                    _Circle(
                      icon: Icons.forward_10,
                      label: l.forward10,
                      clear: true,
                      size: 44,
                      onTap: () => _seekBy(_skip),
                    ),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          _Circle(
                            icon: Icons.subtitles_outlined,
                            label: l.audioAndSubs,
                            onTap: _pickTracks,
                          ),
                          if (device.canFullscreen) ...[
                            const SizedBox(width: 8),
                            _Circle(
                              icon: device.isFullscreen
                                  ? Icons.fullscreen_exit
                                  : Icons.fullscreen,
                              label: l.fullscreen,
                              onTap: _fullscreen,
                            ),
                          ],
                          if (_next case final next? when !narrow) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Material(
                                color: white.withValues(alpha: .12),
                                shape: const StadiumBorder(),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: _finishedEarly,
                                  child: Container(
                                    height: 40,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            switch (next.episode) {
                                              final e? when e.name != null =>
                                                l.episodeQuoted(
                                                  e.number,
                                                  e.name!,
                                                ),
                                              final e? => l.episodeShort(
                                                e.number,
                                              ),
                                              null => '',
                                            },
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: white,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(
                                          Icons.skip_next_rounded,
                                          size: 20,
                                          color: white,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Zur nächsten Folge springen: Die laufende behält ihre Stelle.
  Future<void> _finishedEarly() async {
    await _save();
    if (!mounted || _next == null) return;
    setState(() => _index++);
    await _open();
  }
}

/// Runder Knopf über dem Bild.
class _Circle extends StatelessWidget {
  const _Circle({
    required this.icon,
    required this.label,
    this.onTap,
    this.clear = false,
    this.size = 40,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Ohne Fläche dahinter
  final bool clear;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Material(
      color: clear ? Colors.transparent : Colors.black.withValues(alpha: .35),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Icon(icon, size: clear ? 28 : 20, color: Colors.white),
        ),
      ),
    ),
  );
}

/// Die Datei lässt sich nicht abspielen: Meldung mit Weg zurück.
class _Failed extends StatelessWidget {
  const _Failed({required this.detail, required this.onBack});

  final String detail;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return ColoredBox(
      color: Colors.black,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l.playerError,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    kIsWeb ? l.playerErrorWeb : detail,
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Color(0xFFD9D9E0),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(onPressed: onBack, child: Text(l.back)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
