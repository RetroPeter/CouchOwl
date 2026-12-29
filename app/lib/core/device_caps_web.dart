import 'package:web/web.dart' as web;

/// Im Browser spielt nur, was der Browser selbst kann.
bool get playsEverything => false;

final _probe = web.HTMLVideoElement();

/// Fragt den Browser nach einem Format, z. B. `audio/mp4; codecs="ac-3"`.
bool canPlay(String mime) => _probe.canPlayType(mime).isNotEmpty;

bool get canFullscreen => web.document.fullscreenEnabled;
bool get isFullscreen => web.document.fullscreenElement != null;

void toggleFullscreen() {
  if (isFullscreen) {
    web.document.exitFullscreen();
  } else {
    web.document.documentElement?.requestFullscreen();
  }
}
