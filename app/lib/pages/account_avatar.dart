import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/api_image.dart';
import '../widgets/avatar.dart';
import '../widgets/setting_parts.dart';
import 'settings_home.dart' show pickImage, uploadImage;
import 'settings_panels.dart' show say;

/// Kontobild eines angemeldeten Kontos als Kreis
class UserAvatar extends StatelessWidget {
  const UserAvatar(this.user, {super.key, required this.size});

  final User user;
  final double size;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final dark = skin.brightness == Brightness.dark;
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: AvatarFace(
          avatar: user.avatar,
          size: size,
          photoPath: '/users/${user.id}/avatar',
          // Initialen: im Dunkeln grau wie im Entwurf „Graphit“, im Hellen Rotbraun
          initials: ColoredBox(
            color: dark ? const Color(0xFF3A3D44) : const Color(0xFF7A3B2A),
            child: Center(
              child: Text(
                user.displayName.characters.first.toUpperCase(),
                style: TextStyle(
                  fontSize: size * .36,
                  fontWeight: FontWeight.w800,
                  color: dark
                      ? const Color(0xFFF3F4F6)
                      : const Color(0xFFFFF4EC),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Karte „Kontobild“ in den Konto-Einstellungen: Foto mit Zuschnitt, Auswahl, Initialen
class AvatarCard extends StatefulWidget {
  const AvatarCard({super.key});

  @override
  State<AvatarCard> createState() => _AvatarCardState();
}

class _AvatarCardState extends State<AvatarCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(Api api) work) async {
    final session = context.app.session;
    setState(() => _busy = true);
    try {
      await work(session.api);
      ApiImage.clear();
      await session.refreshAccount();
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _photo() async {
    final bytes = await pickImage();
    if (bytes == null || !mounted) return;
    final cropped = await showDialog<Uint8List>(
      context: context,
      builder: (_) => _CropDialog(bytes),
    );
    if (cropped == null || !mounted) return;
    await _run((api) => uploadImage(api, '/me/avatar', cropped));
  }

  Future<void> _preset(String? name) =>
      _run((api) => api.put<void>('/me/avatar/preset', {'preset': name}));

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final user = context.app.session.user!;
    Widget pick(String? name, Widget face) => Semantics(
      button: true,
      selected: user.avatar == name,
      label: name ?? l.avatarInitials,
      child: GestureDetector(
        onTap: _busy ? null : () => _preset(name),
        child: Container(
          width: 64,
          height: 64,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              width: 3,
              color: user.avatar == name ? skin.accent : Colors.transparent,
            ),
          ),
          child: ClipOval(child: face),
        ),
      ),
    );
    return SettingCard(
      title: l.avatarHeading,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              UserAvatar(user, size: 96),
              const SizedBox(width: 22),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.avatarHint,
                      style: TextStyle(fontSize: 13, color: skin.muted),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton(
                          onPressed: _busy ? null : _photo,
                          child: Text(l.avatarPhoto),
                        ),
                        OutlinedButton(
                          onPressed: _busy || user.avatar == null
                              ? null
                              : () => _preset(null),
                          child: Text(l.remove),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.avatarChoose,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final name in avatarPresets.keys)
                    pick(
                      name,
                      AvatarFace(
                        avatar: name,
                        size: 58,
                        initials: const SizedBox.shrink(),
                      ),
                    ),
                  pick(
                    null,
                    UserAvatar(
                      User.fromJson({
                        'id': user.id,
                        'username': user.username,
                        'display_name': user.displayName,
                        'is_admin': user.isAdmin,
                      }),
                      size: 58,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l.avatarInitialsHint,
                style: TextStyle(fontSize: 12, color: skin.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// „Bild zuschneiden“: verschieben und zoomen, der Kreis zeigt, was bleibt. Ergebnis ist
/// ein quadratisches PNG; der Server verkleinert es auf 512 × 512.
class _CropDialog extends StatefulWidget {
  const _CropDialog(this.bytes);

  final Uint8List bytes;

  @override
  State<_CropDialog> createState() => _CropDialogState();
}

class _CropDialogState extends State<_CropDialog> {
  static const _side = 320.0;
  final _boundary = GlobalKey();
  final _view = TransformationController();
  double _zoom = 1;

  void _setZoom(double zoom) {
    // Um die Mitte zoomen
    const c = _side / 2;
    final m = _view.value.clone();
    final factor = zoom / _zoom;
    m
      ..translateByDouble(c, c, 0, 1)
      ..scaleByDouble(factor, factor, 1, 1)
      ..translateByDouble(-c, -c, 0, 1);
    _view.value = m;
    setState(() => _zoom = zoom);
  }

  Future<void> _done() async {
    final render =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // Doppelte Auflösung: aus 320 Punkten werden 640 Bildpunkte
    final image = await render.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (mounted) Navigator.of(context).pop(data?.buffer.asUint8List());
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return AlertDialog(
      backgroundColor: skin.panel,
      title: Text(l.avatarCrop),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: _side,
            child: Stack(
              children: [
                RepaintBoundary(
                  key: _boundary,
                  child: ClipRect(
                    child: InteractiveViewer(
                      transformationController: _view,
                      minScale: 1,
                      maxScale: 5,
                      onInteractionEnd: (_) => setState(
                        () => _zoom = _view.value.getMaxScaleOnAxis(),
                      ),
                      child: SizedBox.square(
                        dimension: _side,
                        child: Image.memory(widget.bytes, fit: BoxFit.cover),
                      ),
                    ),
                  ),
                ),
                // Abgedunkelt außerhalb des Kreises; nur Anzeige, nicht im Bild
                IgnorePointer(
                  child: CustomPaint(
                    size: const Size.square(_side),
                    painter: _CircleMask(skin.text),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l.avatarCropHint,
            style: TextStyle(fontSize: 13, color: skin.muted),
          ),
          SizedBox(
            width: _side,
            child: Slider(
              value: _zoom.clamp(1, 5),
              min: 1,
              max: 5,
              label: l.avatarZoom,
              onChanged: _setZoom,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(onPressed: _done, child: Text(l.avatarApply)),
      ],
    );
  }
}

class _CircleMask extends CustomPainter {
  const _CircleMask(this.ring);

  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final circle = Rect.fromCircle(
      center: rect.center,
      radius: size.shortestSide / 2 - 12,
    );
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(rect),
        Path()..addOval(circle),
      ),
      Paint()..color = const Color(0x99000000),
    );
    canvas.drawOval(
      circle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ring,
    );
  }

  @override
  bool shouldRepaint(_CircleMask old) => old.ring != ring;
}
