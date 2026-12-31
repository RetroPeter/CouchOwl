import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// Der eingebettete Player von YouTube (youtube-nocookie.com) in einer WebView.
/// [onError] bekommt den Fehlercode der IFrame-API, z. B. 150 für gesperrtes Einbetten.
class YoutubeFrame extends StatefulWidget {
  const YoutubeFrame(this.id, {super.key, required this.onError});

  final String id;
  final ValueChanged<int> onError;

  @override
  State<YoutubeFrame> createState() => _YoutubeFrameState();
}

class _YoutubeFrameState extends State<YoutubeFrame> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    final params = WebViewPlatform.instance is WebKitWebViewPlatform
        // iOS: im Blatt abspielen statt sofort im Vollbild, ohne zweiten Tipp
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const {},
          )
        : const PlatformWebViewControllerCreationParams();
    _controller = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel(
        'CouchOwl',
        onMessageReceived: (m) => widget.onError(int.tryParse(m.message) ?? 0),
      );
    if (_controller.platform case final AndroidWebViewController android) {
      android.setMediaPlaybackRequiresUserGesture(false);
    }
    // YouTube verlangt eine Herkunft; ohne sie verweigert der Player das Abspielen
    _controller.loadHtmlString(
      _page(widget.id),
      baseUrl: 'https://de.retropeter.couchowl',
    );
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _controller);
}

/// Die id kommt nur als geprüfte YouTube-id ([youtubeId]) hierher.
String _page(String id) =>
    '''
<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body,#p{margin:0;width:100%;height:100%;background:#000;overflow:hidden}</style></head>
<body><div id="p"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
function onYouTubeIframeAPIReady(){
  new YT.Player('p',{host:'https://www.youtube-nocookie.com',videoId:'$id',
    playerVars:{autoplay:1,playsinline:1,rel:0},
    events:{onError:function(e){CouchOwl.postMessage(String(e.data));}}});
}
</script></body></html>''';
