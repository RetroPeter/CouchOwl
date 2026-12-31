import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../core/api.dart';
import '../core/app_settings.dart' show AppSettings;
import '../core/device_caps.dart' as device;
import '../core/downloads.dart';
import '../core/media.dart';
import '../core/models.dart';
import '../core/pending_progress.dart';
import '../core/playback.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../core/transcode.dart';
import '../theme/skin.dart';
import '../core/music_controls.dart' show MusicControls, VideoRemote;
import '../core/player_tuning.dart';
import '../widgets/ambient.dart';
import 'now_playing.dart';
import 'player_parts.dart';
import 'player_quality.dart';
import 'player_settings.dart';
import 'player_skip.dart';
import 'player_text_subtitles.dart';
import 'player_tracks.dart';
import 'settings_panels.dart' show say;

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

/// „Staffel 1 · Folge 2 „Nachtschicht““ oder nur die Nummern, wenn die Folge keinen
/// Namen hat. [short] (schmaler Bildschirm): „S1 · F2“.
String episodeLine(BuildContext context, PlayItem item, {bool short = false}) {
  final l = context.l;
  final episode = item.episode;
  if (episode == null) return '';
  final season = item.season ?? 0;
  final numbers = short
      ? l.episodeLabel(season, episode.number)
      : l.episodeLong(season, episode.number);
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

  // Puffer voraus wie eingestellt; mit 256 MB übersteht ein 4K-Film mit 60 Mbit/s eine
  // halbe Minute ohne Netz. Liegt er auf dem Gerät, gilt im Arbeitsspeicher das Größte,
  // falls dort der Platz nicht reicht (tunePlayer).
  late final _player = Player(
    configuration: PlayerConfiguration(
      bufferSize:
          (context.app.settings.bufferOnDisk
              ? AppSettings.buffers.last
              : context.app.settings.bufferMb) *
          1024 *
          1024,
    ),
  );
  late final _video = VideoController(_player);
  late final Api _api = context.app.session.api;
  late final _texts = TextSubtitles(_api);

  /// Kopfhörertasten, Kontrollzentrum und Sperrbildschirm steuern den Film
  late final _remote = VideoRemote(
    play: _player.play,
    pause: _player.pause,
    seek: _seekTo,
  );
  final _subscriptions = <StreamSubscription<Object?>>[];
  late int _index = widget.request.index;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _buffer = Duration.zero;
  bool _playing = false;
  bool _buffering = true;
  Tracks _tracks = const Tracks();
  String? _error;

  /// Die Meldung stammt von uns, nicht vom Abspielkern, und ist für Menschen geschrieben
  bool _ours = false;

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

  /// In den Apps: VobSub-Datei (Nummer unter den Untertiteln), die der Abspielkern geladen hat
  int? _image;

  /// Karte der laufenden Datei; die VobSub-Datei holt der Abspielkern damit selbst
  String _ticket = '';

  /// Die Datei läuft wirklich; davor gilt eine Meldung des Abspielkerns als Fehlstart
  bool _started = false;
  bool? _serverConverts;

  /// Ziel eines Sprungs, solange der neue Datenstrom noch nicht läuft
  Duration? _pending;
  Timer? _seeking;

  /// In den Apps gewählte Spuren, die einen neuen Datenstrom überdauern sollen
  Track? _keep;

  /// Menü „Einstellungen“: Seitenverhältnis, Geschwindigkeit, Wiederholen
  PlayerFit _fit = PlayerFit.auto;
  double _rate = 1;
  bool _repeat = false;

  /// Bildschirmsperre: Berührungen tun nichts außer dem Knopf zum Entsperren
  bool _locked = false;

  /// „Abbrechen“ auf der Karte „Nächste Folge“: Diese Folge läuft zu Ende, dann ist Schluss
  bool _nextCancelled = false;

  /// Schon von selbst übersprungen (false: Intro, true: Abspann); einmal je Datei
  final _autoSkipped = <bool>{};

  SkipOffer? get _offer => skipOfferAt(
    position: _position,
    duration: _duration,
    file: _item.file,
    hasNext: _next != null,
    nextCancelled: _nextCancelled,
    settings: context.app.settings,
  );

  /// Bei jedem Takt: von selbst springen bzw. nach dem Countdown weiter
  void _skipTick() {
    if (!_started || _pending != null) return;
    switch (_offer) {
      case SkipTo(:final target, :final credits, auto: true)
          when _autoSkipped.add(credits):
        Future.microtask(() => _seekTo(target));
      case NextUp(left: Duration.zero):
        // Gegen doppeltes Weiterschalten, bis die nächste Folge öffnet
        _nextCancelled = true;
        Future.microtask(_finishedEarly);
      default:
    }
  }

  /// Herz: Der Titel steht in den Favoriten
  late bool _favorite = widget.request.favorite;

  /// Das Herz wechselt sofort; lehnt der Server ab, springt es zurück.
  Future<void> _toggleFavorite(int titleId) async {
    final on = !_favorite;
    setState(() => _favorite = on);
    try {
      await _api.put<void>('/titles/$titleId/favorite', {'on': on});
    } on ApiException {
      if (mounted) setState(() => _favorite = !on);
    }
  }

  Timer? _hide;
  Timer? _saver;

  PlayItem get _item => widget.request.items[_index];
  PlayItem? get _next => _index + 1 < widget.request.items.length
      ? widget.request.items[_index + 1]
      : null;

  late final AppLifecycleListener _lifecycle;

  /// iOS nimmt dem Player im Hintergrund den Decoder samt Bildausgabe, und ein neues Öffnen
  /// im selben Player bringt sie nicht zurück. Fehlt der Decoder nach der Rückkehr, startet
  /// die Seite einen ganz neuen Player an derselben Stelle, mit denselben Spuren: wie
  /// Schließen und neu Abspielen von Hand.
  Future<void> _afterBackground() async {
    // Den Verlust bemerkt mpv erst beim nächsten Bild
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted || !_started || !await decoderLost(_player) || !mounted) {
      return;
    }
    await _save();
    if (!mounted) return;
    // mpv zählt die Spuren ab 1; die Vorwahl zählt ab 0
    int? number(String id) => switch (int.tryParse(id)) {
      final n? => n - 1,
      null => null,
    };
    final tracks = _player.state.track;
    final request = widget.request;
    final again = PlayRequest(
      title: request.title,
      plot: request.plot,
      color: request.color,
      items: request.items,
      index: _index,
      startAt: _position,
      audio: number(tracks.audio.id),
      subtitle: tracks.subtitle.id == 'no'
          ? PlaybackChoice.noSubtitle
          : number(tracks.subtitle.id),
      titleId: request.titleId,
      favorite: _favorite,
    );
    await Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        pageBuilder: (_, _, _) =>
            Tinted(color: again.color, child: playerBuilder(again)),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: _afterBackground);
    // Auf dem Handy quer und ohne Systemleisten; auf Geräten ohne Drehung ohne Wirkung
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // Über dem Film schwebt keine Musikleiste; die Musik endet, die Tasten gehören dem Film
    MusicBarHost.hidden.value++;
    unawaited(MusicControls.showVideo(_remote));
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
      _skipTick();
      _report();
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
      _report();
      _armHide();
      // Beim Anhalten sofort merken, nicht erst beim nächsten Takt
      if (!v) _save();
    });
    on(stream.completed, (done) {
      if (done) _finished();
    });
    // 64 MB fürs Zurückspulen reichen und schonen den Arbeitsspeicher. Die Datei öffnet
    // erst danach, damit die Einstellungen schon für sie gelten.
    unawaited(
      tunePlayer(
        _player,
        backBytes: 64 * 1024 * 1024,
        wait: Duration(minutes: context.app.settings.serverWaitMin),
        resumeAfter: const Duration(seconds: 30),
        diskBytes: context.app.settings.bufferOnDisk
            ? context.app.settings.bufferMb * 1024 * 1024
            : null,
      ).catchError((Object _) {}).whenComplete(() {
        if (mounted) _open();
      }),
    );
    _saver = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_playing) _save();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _hide?.cancel();
    _saver?.cancel();
    _texts.dispose();
    _seeking?.cancel();
    MusicBarHost.hidden.value--;
    MusicControls.hideVideo(_remote);
    if (device.isFullscreen) device.toggleFullscreen();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _player.dispose();
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// Stand des Films für Kontrollzentrum und Sperrbildschirm
  void _report() => MusicControls.updateVideo(
    _remote,
    title: widget.request.title,
    subtitle: episodeLine(context, _item),
    playing: _playing,
    position: _position,
    duration: _duration,
  );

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
      _ours = false;
      _buffering = true;
      _started = false;
      if (!resume) {
        _nextCancelled = false;
        _autoSkipped.clear();
        _position = _duration = _buffer = Duration.zero;
        _audio = _burn = _keep = null;
        _image = null;
        unawaited(subtitleDelay(_player, Duration.zero));
        unawaited(_texts.choose(file.apiPath, null));
        // In den Apps zählt die Tonspur nur, falls der Server umwandelt: Dann schickt er
        // nur diese eine mit (vorgewählt, sonst in der bevorzugten Sprache)
        if (_caps.everything) {
          _audio =
              (_chosen ? widget.request.audio : null) ??
              file.media?.audioIn(context.app.settings.audioLanguage);
        }
        // Im Browser bestellt die App die vorgewählten Spuren gleich beim Server
        if (_chosen && !_caps.everything) {
          final request = widget.request;
          _audio = request.audio;
          switch ((request.subtitle, file.media?.imageSubtitles)) {
            case (final n?, final image?) when n >= 0 && n < image.length:
              // Bilduntertitel als eigene Datei gibt es im Browser nicht
              if (image[n] && file.media!.externalSubtitles[n]) break;
              if (image[n]) {
                _burn = n;
              } else {
                _chooseText(n);
              }
            default:
          }
        }
      }
    });
    try {
      // Heruntergeladen: die Datei auf dem Gerät, ohne Server
      final local = file.isExtra
          ? null
          : await Downloads.instance.localPath(file.id);
      // Eine Karte nur für diese Datei: Das Zugriffstoken liefe mitten im Film ab
      final ticket = local != null
          ? ''
          : (await _api.post<Json>('${file.apiPath}/ticket'))['ticket']
                as String;
      _ticket = ticket;
      if (local == null) _serverConverts ??= await _converts();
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
      final plan = file.isExtra || local != null
          ? const StreamPlan.direct()
          : planFor(
              file.media,
              caps: _caps,
              serverConverts: _serverConverts ?? false,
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
          local ??
              (kIsWeb ? '$url${plan.direct ? '?' : '&'}ticket=$ticket' : url),
          httpHeaders: kIsWeb || local != null
              ? null
              : {'x-stream-ticket': ticket},
          // Ein umgewandelter Datenstrom beginnt schon an der richtigen Stelle
          start: plan.direct && start > Duration.zero ? start : null,
        ),
        play: play,
      );
      // Ein neuer Datenstrom kennt die Datei nicht mehr: neu laden, passend verschoben
      if (_image case final n?) unawaited(_loadImage(n));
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

  /// Gilt die Vorwahl der Titelseite? Nur für die Datei, mit der der Auftrag beginnt.
  bool get _chosen =>
      _index == widget.request.index &&
      (widget.request.audio != null || widget.request.subtitle != null);

  /// Wählt einmal je Datei die Spuren: die auf der Titelseite vorgewählten, sonst nach
  /// „Einstellungen › Wiedergabe“ die bevorzugte Tonspur, falls die Datei sie hat, und
  /// Untertitel in der gewünschten Sprache.
  void _applyPreferred() {
    // Bis die Datei gelesen ist, kennt der Kern nur „automatisch“ und „keine“
    if (_preferred ||
        !_tracks.audio.any((t) => t.id != 'auto' && t.id != 'no')) {
      return;
    }
    _preferred = true;
    final settings = context.app.settings;
    final request = _index == widget.request.index ? widget.request : null;
    bool speaks(String? language, String wanted) =>
        wanted.isNotEmpty &&
        language != null &&
        MediaInfo.languageName(language) == MediaInfo.languageName(wanted);
    // mpv zählt die Spuren jeder Art ab 1 in der Reihenfolge der Datei
    T? byNumber<T>(List<T> list, int n, String Function(T) id) =>
        list.where((t) => id(t) == '${n + 1}').firstOrNull;
    final audio = switch (request?.audio) {
      final n? => byNumber(_tracks.audio, n, (t) => t.id),
      null =>
        _tracks.audio
            .where((t) => speaks(t.language, settings.audioLanguage))
            .firstOrNull,
    };
    // Vorgewählt eine eigene Datei: Text legt die App darüber, VobSub lädt der Kern
    final media = _item.file.media;
    if (request?.subtitle case final n?
        when n >= 0 && (media?.externalSubtitles.elementAtOrNull(n) ?? false)) {
      if (audio != null) _player.setAudioTrack(audio);
      if (media!.imageSubtitles[n]) {
        unawaited(_loadImage(n));
      } else {
        _player.setSubtitleTrack(SubtitleTrack.no());
        _chooseText(n);
      }
      return;
    }
    final subtitle = switch (request?.subtitle) {
      PlaybackChoice.noSubtitle => SubtitleTrack.no(),
      final n? => byNumber(_tracks.subtitle, n, (t) => t.id),
      null =>
        _tracks.subtitle
            .where((t) => speaks(t.language, settings.subtitleLanguage))
            .firstOrNull,
    };
    if (audio != null) _player.setAudioTrack(audio);
    if (subtitle != null) _player.setSubtitleTrack(subtitle);
  }

  /// Meldet die Stelle an den Server. Fehler stören das Abspielen nicht.
  Future<void> _save() async {
    // Trailer und Zusatzmaterial merken sich keine Stelle
    if (_duration <= Duration.zero || _item.file.isExtra) return;
    final body = {
      'position_s': _position.inMilliseconds / 1000,
      'duration_s': _duration.inMilliseconds / 1000,
      'seen_at': context.app.settings.seenAt / 100,
    };
    final id = _item.file.id;
    try {
      await _api.put<void>('/files/$id/progress', body);
    } on ApiException catch (e) {
      // Ohne Server: Bei Heruntergeladenem wird der Stand später nachgetragen,
      // sonst beim nächsten Takt wieder versucht
      if (e.status == null && Downloads.instance.of(id) != null) {
        await PendingProgress.remember(id, body);
      }
    }
  }

  Future<void> _finished() async {
    // Bricht die Umwandlung auf dem Server ab, sieht das für den Abspielkern wie das Ende
    // des Films aus. Dann bleibt der Player offen und sagt, was los ist.
    if (endedEarly(_plan, _position, _duration)) {
      if (!mounted) return;
      setState(() {
        _error = context.l.playerConvertStopped;
        _ours = true;
      });
      return;
    }
    await _save();
    if (!mounted) return;
    if (_repeat) return _restart();
    if (_next == null || !context.app.settings.autoplayNext || _nextCancelled) {
      return _leave();
    }
    setState(() => _index++);
    await _open();
  }

  /// „Wiederholen“: dieselbe Datei von vorn.
  Future<void> _restart() async {
    if (_plan.direct) {
      await _player.seek(Duration.zero);
      await _player.play();
      return;
    }
    // Ein umgewandelter Datenstrom beginnt neu; er spielt los, weil `_playing` gilt
    setState(() => _playing = true);
    await _open(at: Duration.zero);
  }

  /// Zum Anfang des nächsten Kapitels, oder zurück: Liegt der Anfang des laufenden mehr als
  /// drei Sekunden zurück, an diesen, sonst zum Kapitel davor.
  void _chapter(int step) {
    final starts = [
      for (final c in _item.file.media?.chapters ?? const <Chapter>[]) c.startS,
    ];
    final now = _position.inMilliseconds / 1000;
    final target = step > 0
        ? starts.where((s) => s > now + 1).firstOrNull
        : starts.where((s) => s < now - 3).lastOrNull ?? 0;
    if (target == null) return;
    _seekTo(Duration(milliseconds: (target * 1000).round()));
    _show();
  }

  /// Was die Wiedergabeinformationen zeigen, zum Zeitpunkt des Öffnens
  Future<List<(String, String)>> _info() async {
    final stats = await playerStats(_player);
    if (!mounted) return const [];
    final l = context.l;
    final media = _item.file.media;
    final quality = [?media?.resolution, ?media?.hdr].join(' ');
    // In den Apps zählt der Abspielkern die Tonspuren ab 1 in der Reihenfolge der Datei
    final chosen = _caps.everything && _plan.direct
        ? (int.tryParse(_player.state.track.audio.id) ?? 0) - 1
        : _audio;
    final sounds = media?.audio ?? const <String>[];
    final sound = chosen != null && chosen >= 0 && chosen < sounds.length
        ? sounds[chosen]
        : media?.mainAudio;
    final ahead = _buffer - _position;
    return [
      (
        l.infoWay,
        planLabel(
          context,
          _plan,
          quality: quality,
          sourceHeight: media?.videoHeight,
        ),
      ),
      if (media?.video case final video?) (l.infoPicture, video),
      if (sound != null) (l.infoSound, sound),
      if (media?.container case final container?) (l.infoContainer, container),
      (l.infoBuffered, l.seconds(ahead.isNegative ? 0 : ahead.inSeconds)),
      if (stats.decoder case final decoder?)
        (
          l.infoDecoder,
          decoder == 'no' ? l.decoderSoftware : l.decoderHardware(decoder),
        ),
      if (stats.dropped case final dropped?) (l.infoDropped, '$dropped'),
      if (stats.speed case final speed?)
        (l.infoSpeed, l.mbits(speed * 8 / 1e6)),
      // Nur bei unveränderter Datei: Größe durch Länge ergibt die mittlere Datenrate
      if ((stats.size, _duration.inSeconds) case (
        final size?,
        final secs,
      ) when _plan.direct && secs > 0)
        (l.infoBitrate, l.mbits(size * 8 / secs / 1e6)),
    ];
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

  /// Im Browser kennt der Abspielkern die Spuren nicht; sie stehen in den Daten der Datei,
  /// und der Server sucht die gewählte heraus
  bool get _fromFile => !_caps.everything && _item.file.media != null;

  /// Tonspuren ebenso in den Apps, solange der Server umwandelt: Er schickt nur die
  /// gewählte mit. Untertitel trägt dort der Datenstrom alle.
  bool get _audioFromFile =>
      _fromFile || (!_plan.direct && _item.file.media != null);
  bool get _canConvert => _serverConverts == true && !_item.file.isExtra;

  /// Öffnet eine Fläche; solange sie offen ist, bleibt die Bedienung stehen.
  Future<void> _panel(Future<void> Function() open) async {
    _hide?.cancel();
    await open();
    _armHide();
  }

  void _pickAudio() => _panel(
    () => showAudioPanel(
      context,
      player: _player,
      tracks: _tracks,
      media: _item.file.media,
      fromFile: _audioFromFile,
      converts: _canConvert,
      audio: _audio,
      onAudio: (index) {
        _audio = index;
        _reopen();
      },
    ),
  );

  void _pickSubtitles() => _panel(
    () => showSubtitlePanel(
      context,
      player: _player,
      tracks: _tracks,
      media: _item.file.media,
      fromFile: _fromFile,
      converts: _canConvert,
      burn: _burn,
      onBurn: (index) {
        _burn = index;
        _reopen();
      },
      text: _texts.index,
      onText: _chooseText,
      image: _image,
      onImage: (n) {
        if (n != null) {
          unawaited(_loadImage(n));
        } else if (_image != null) {
          // Die Verschiebung gälte sonst auch für die Spuren im Datenstrom
          _image = null;
          unawaited(subtitleDelay(_player, Duration.zero));
        }
      },
    ),
  );

  /// VobSub-Datei [n] in den Abspielkern laden. Der Player holt die `.sub` daneben selbst;
  /// die Karte steht deshalb in der Adresse.
  Future<void> _loadImage(int n) async {
    _image = n;
    final file = _item.file;
    await subtitleDelay(_player, -_offset);
    await _player.setSubtitleTrack(
      SubtitleTrack.uri(
        '${_api.baseUrl}${file.apiPath}/subtitles/$n/sub.idx?ticket=$_ticket',
        title: externalTrackTitle,
      ),
    );
  }

  /// Textuntertitel im Browser und eigene Textdateien in den Apps; scheitert das Laden,
  /// sagt der Player es.
  void _chooseText(int? n) {
    _texts.choose(_item.file.apiPath, n).catchError((Object e) {
      if (mounted) say(context, errorText(context, e));
    });
  }

  void _openSettings() {
    final media = _item.file.media;
    final quality = _canConvert && media != null;
    _panel(
      () => showPlayerSettings(
        context,
        fit: _fit,
        rate: _rate,
        repeat: _repeat,
        quality: quality
            ? qualityName(context, context.app.settings.maxHeight ?? 0)
            : null,
        onFit: (fit) => setState(() => _fit = fit),
        onRate: (rate) {
          setState(() => _rate = rate);
          _player.setRate(rate);
        },
        onRepeat: (on) => setState(() => _repeat = on),
        onQuality: quality
            ? () => showQualityPanel(context, media: media, onPick: _reopen)
            : null,
        info: _info,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          // Gesperrt schließt auch die Zurück-Geste den Film nicht
          if (!didPop && !_locked) _leave();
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
                Video(
                  controller: _video,
                  controls: NoVideoControls,
                  fit: _fit.box,
                ),
                ListenableBuilder(
                  listenable: _texts,
                  builder: (_, _) =>
                      TextSubtitleOverlay(cues: _texts.cues, at: _position),
                ),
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
                  IgnorePointer(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(color: Colors.white),
                          // Vor dem ersten Bild einer Umwandlung kann es dauern
                          if (!_plan.direct && _position == Duration.zero) ...[
                            const SizedBox(height: 16),
                            Text(
                              context.l.playerPreparing,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                if (_error case final error?)
                  PlayerFailed(
                    // Die Meldung des Abspielkerns hilft nur bei der Fehlersuche
                    detail: error,
                    readable: _ours,
                    onBack: _leave,
                  )
                else if (_locked)
                  // Gesperrt: Ein Tipp aufs Bild zeigt nur den Knopf zum Entsperren
                  AnimatedOpacity(
                    opacity: _controls ? 1 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: IgnorePointer(
                      ignoring: !_controls,
                      child: SafeArea(
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: Padding(
                            padding: const EdgeInsets.all(22),
                            child: PlayerCircle(
                              icon: Icons.lock_open,
                              label: context.l.unlockScreen,
                              onTap: () {
                                setState(() => _locked = false);
                                _show();
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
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
                if (_error == null && !_locked) ?_skipLayer(),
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
    final line = episodeLine(
      context,
      item,
      short: MediaQuery.sizeOf(context).width < 620,
    );
    final length = _duration.inMilliseconds.toDouble();
    final at = (_dragging ?? _position.inMilliseconds.toDouble()).clamp(
      0.0,
      length,
    );
    final narrow = MediaQuery.sizeOf(context).width < 620;
    const white = Colors.white;
    const soft = Color(0xFFD9D9E0);
    const time = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: white,
      fontFeatures: [FontFeature.tabularFigures()],
    );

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
                    PlayerCircle(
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
                    PlayerCircle(
                      icon: Icons.lock_outline,
                      label: l.lockScreen,
                      onTap: () => setState(() {
                        _locked = true;
                        _controls = false;
                      }),
                    ),
                    // SyncPlay und Fernseher kommen später
                    const SizedBox(width: 12),
                    NotYet(
                      child: PlayerCircle(
                        icon: Icons.groups_outlined,
                        label: l.syncPlay,
                      ),
                    ),
                    const SizedBox(width: 12),
                    NotYet(
                      child: PlayerCircle(icon: Icons.cast, label: l.castToTv),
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
                Row(
                  children: [
                    Text(
                      _clock(Duration(milliseconds: at.round())),
                      style: time,
                    ),
                    Expanded(child: _seekBar(at, length)),
                    Text(
                      '−${_clock(Duration(milliseconds: (length - at).round()))}',
                      style: time.copyWith(color: soft),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _chapterButton(
                      Icons.skip_previous_rounded,
                      l.chapterPrevious,
                      -1,
                    ),
                    PlayerCircle(
                      icon: Icons.replay_10,
                      label: l.back10,
                      clear: true,
                      size: 44,
                      onTap: () => _seekBy(-_skip),
                    ),
                    SizedBox(width: narrow ? 6 : 12),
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
                    SizedBox(width: narrow ? 6 : 12),
                    PlayerCircle(
                      icon: Icons.forward_10,
                      label: l.forward10,
                      clear: true,
                      size: 44,
                      onTap: () => _seekBy(_skip),
                    ),
                    _chapterButton(Icons.skip_next_rounded, l.chapterNext, 1),
                    const SizedBox(width: 14),
                    Expanded(
                      child: narrow
                          ? const SizedBox.shrink()
                          : Text(
                              [
                                if (_duration > Duration.zero)
                                  l.playerEndsAt(
                                    TimeOfDay.fromDateTime(
                                      DateTime.now().add(
                                        (_duration -
                                                Duration(
                                                  milliseconds: at.round(),
                                                )) *
                                            (1 / _rate),
                                      ),
                                    ).format(context),
                                  ),
                                if (media?.chapterAt(at / 1000)
                                    case (final number, final chapter)?)
                                  chapter.title == null
                                      ? l.chapterNumber(number)
                                      : l.chapterNamed(number, chapter.title!),
                              ].join('  ·  '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: soft,
                              ),
                            ),
                    ),
                    // Feste Höchstbreite statt Flexible: Sonst teilte er sich den Platz mit
                    // dem Text davor, und rechts blieb eine Lücke
                    if (_next case final next? when !narrow) ...[
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: _nextButton(next),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (widget.request.titleId case final titleId?)
                      PlayerCircle(
                        icon: _favorite
                            ? Icons.favorite
                            : Icons.favorite_border,
                        label: l.favorite,
                        clear: true,
                        onTap: () => _toggleFavorite(titleId),
                      )
                    else
                      NotYet(
                        child: PlayerCircle(
                          icon: Icons.favorite_border,
                          label: l.favorite,
                          clear: true,
                        ),
                      ),
                    PlayerCircle(
                      icon: Icons.closed_caption_outlined,
                      label: l.mediaSubtitles,
                      clear: true,
                      onTap: _pickSubtitles,
                    ),
                    PlayerCircle(
                      icon: Icons.music_note_outlined,
                      label: l.mediaAudio,
                      clear: true,
                      onTap: _pickAudio,
                    ),
                    PlayerCircle(
                      icon: Icons.settings_outlined,
                      label: l.settings,
                      clear: true,
                      onTap: _openSettings,
                    ),
                    NotYet(
                      child: PlayerCircle(
                        icon: Icons.airplay,
                        label: l.airPlay,
                        clear: true,
                      ),
                    ),
                    if (device.canFullscreen)
                      PlayerCircle(
                        icon: device.isFullscreen
                            ? Icons.fullscreen_exit
                            : Icons.fullscreen,
                        label: l.fullscreen,
                        clear: true,
                        onTap: _fullscreen,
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

  /// Leiste zum Spulen mit Puffer und Marken an den Kapitelanfängen.
  Widget _seekBar(double at, double length) {
    final skin = context.skin;
    const white = Colors.white;
    final chapters = _item.file.media?.chapters ?? const <Chapter>[];
    // So weit rückt die Leiste von den Rändern ein (halbe Fläche um den Griff)
    const inset = 14.0;
    return Stack(
      alignment: Alignment.center,
      children: [
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 4,
            activeTrackColor: skin.accent,
            inactiveTrackColor: white.withValues(alpha: .22),
            secondaryActiveTrackColor: white.withValues(alpha: .45),
            thumbColor: skin.accent,
            overlayColor: skin.accent.withValues(alpha: .3),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: inset),
            trackShape: const RoundedRectSliderTrackShape(),
          ),
          child: Slider(
            value: at,
            max: length > 0 ? length : 1,
            secondaryTrackValue: _buffer.inMilliseconds.toDouble().clamp(
              0,
              length > 0 ? length : 1,
            ),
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
        if (length > 0 && chapters.length > 1)
          Positioned.fill(
            child: IgnorePointer(
              child: LayoutBuilder(
                builder: (context, box) => Stack(
                  children: [
                    for (final c in chapters.skip(1))
                      if (c.startS * 1000 < length)
                        Positioned(
                          left:
                              inset +
                              (box.maxWidth - 2 * inset) *
                                  (c.startS * 1000 / length) -
                              1,
                          top: box.maxHeight / 2 - 6,
                          child: Container(
                            width: 2,
                            height: 12,
                            decoration: BoxDecoration(
                              color: white.withValues(alpha: .55),
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Kapitel zurück oder vor; ohne Kapitel blass und ohne Wirkung.
  Widget _chapterButton(IconData icon, String label, int step) {
    final has = (_item.file.media?.chapters ?? const <Chapter>[]).isNotEmpty;
    return Opacity(
      opacity: has ? 1 : .4,
      child: PlayerCircle(
        icon: icon,
        label: label,
        clear: true,
        size: 44,
        onTap: has ? () => _chapter(step) : null,
      ),
    );
  }

  /// „F2 „Radikale Maßnahmen““ mit Pfeil: zur nächsten Folge.
  Widget _nextButton(PlayItem next) {
    final l = context.l;
    return Material(
      color: Colors.white.withValues(alpha: .12),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _finishedEarly,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  switch (next.episode) {
                    final e? when e.name != null => l.episodeQuoted(
                      e.number,
                      e.name!,
                    ),
                    final e? => l.episodeShort(e.number),
                    null => '',
                  },
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.skip_next_rounded,
                size: 20,
                color: Colors.white,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Knopf „Intro/Abspann überspringen“ oder Karte „Nächste Folge“, über dem Balken
  Widget? _skipLayer() => skipLayer(
    _offer,
    next: _next,
    onSeek: _seekTo,
    onNext: () {
      _nextCancelled = true;
      _finishedEarly();
    },
    onCancel: () => setState(() => _nextCancelled = true),
  );

  /// Zur nächsten Folge springen: Die laufende behält ihre Stelle.
  Future<void> _finishedEarly() async {
    await _save();
    if (!mounted || _next == null) return;
    setState(() => _index++);
    await _open();
  }
}
