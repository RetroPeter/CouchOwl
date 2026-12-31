import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Inhalt über die ganze Breite, rechts oben eine Spalte darüber (Wiedergabe, Details).
/// Der Inhalt hält mit [SideRoom.clear] Abstand zur Spalte; was mit [SideAware] umhüllt
/// ist, nimmt die volle Breite, sobald es unterhalb der Spalte beginnt.
class SideColumn extends StatefulWidget {
  const SideColumn({
    super.key,
    required this.main,
    required this.side,
    required this.sideWidth,
    required this.gap,
  });

  final Widget main;
  final Widget side;
  final double sideWidth;
  final double gap;

  @override
  State<SideColumn> createState() => _SideColumnState();
}

class _SideColumnState extends State<SideColumn> {
  final _sideKey = GlobalKey();

  /// Höhe der Spalte; ändert sie sich (Karten laden nach), prüft [SideAware] neu
  final _sideHeight = ValueNotifier<double>(0);

  @override
  void dispose() {
    _sideHeight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SideRoom._(
    room: widget.sideWidth + widget.gap,
    sideKey: _sideKey,
    sideHeight: _sideHeight,
    child: _SideLayout(
      sideWidth: widget.sideWidth,
      sideHeight: _sideHeight,
      children: [
        widget.main,
        KeyedSubtree(key: _sideKey, child: widget.side),
      ],
    ),
  );
}

/// Wie viel Platz rechts die Spalte braucht und wo sie endet
class SideRoom extends InheritedWidget {
  const SideRoom._({
    required this.room,
    required this.sideKey,
    required this.sideHeight,
    required super.child,
  });

  final double room;
  final GlobalKey sideKey;
  final ValueListenable<double> sideHeight;

  static SideRoom? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SideRoom>();

  /// Hält [child] von der rechten Spalte fern; ohne Spalte unverändert
  static Widget clear(BuildContext context, Widget child) =>
      switch (of(context)) {
        final side? => Padding(
          padding: EdgeInsets.only(right: side.room),
          child: child,
        ),
        null => child,
      };

  /// Unterkante der Spalte auf dem Bildschirm
  double? get sideBottom {
    final box = sideKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset(0, box.size.height)).dy;
  }

  @override
  bool updateShouldNotify(SideRoom old) => old.room != room;
}

/// Schmal neben der Spalte, breit darunter. Wo es steht, zeigt erst die fertige Anordnung;
/// im ersten Bild steht es deshalb schmal.
class SideAware extends StatefulWidget {
  const SideAware({super.key, required this.child});

  final Widget child;

  @override
  State<SideAware> createState() => _SideAwareState();
}

class _SideAwareState extends State<SideAware> {
  bool _below = false;
  ValueListenable<double>? _height;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final height = SideRoom.of(context)?.sideHeight;
    if (height == _height) return;
    _height?.removeListener(_measure);
    _height = height?..addListener(_measure);
  }

  @override
  void dispose() {
    _height?.removeListener(_measure);
    super.dispose();
  }

  /// Nach dem Bauen: erst messen, wenn das Bild fertig ist
  void _check() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());

  /// Die Spalte meldet ihre Höhe erst nach dem Bild; dann sofort messen
  void _measure() {
    if (!mounted) return;
    final bottom = SideRoom.of(context)?.sideBottom;
    final box = context.findRenderObject() as RenderBox?;
    if (bottom == null || box == null || !box.hasSize) return;
    final below = box.localToGlobal(Offset.zero).dy >= bottom;
    if (below != _below) setState(() => _below = below);
  }

  @override
  Widget build(BuildContext context) {
    final side = SideRoom.of(context);
    if (side == null) return widget.child;
    _check();
    return Padding(
      padding: EdgeInsets.only(right: _below ? 0 : side.room),
      child: widget.child,
    );
  }
}

class _SideLayout extends MultiChildRenderObjectWidget {
  const _SideLayout({
    required this.sideWidth,
    required this.sideHeight,
    required super.children,
  });

  final double sideWidth;
  final ValueNotifier<double> sideHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSideLayout(sideWidth, sideHeight);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderSideLayout).sideWidth = sideWidth;
}

class _Slot extends ContainerBoxParentData<RenderBox> {}

class _RenderSideLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Slot>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Slot> {
  _RenderSideLayout(this._sideWidth, this._sideHeight);

  final ValueNotifier<double> _sideHeight;

  double _sideWidth;
  set sideWidth(double value) {
    if (value == _sideWidth) return;
    _sideWidth = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  @override
  void performLayout() {
    final main = firstChild!;
    final side = childAfter(main)!;
    final width = constraints.maxWidth;
    main.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    side.layout(
      BoxConstraints.tightFor(width: _sideWidth),
      parentUsesSize: true,
    );
    // Während des Layouts darf nichts neu bauen; gemeldet wird nach dem Bild
    final height = side.size.height;
    if (height != _sideHeight.value) {
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _sideHeight.value = height,
      );
    }
    (main.parentData! as _Slot).offset = Offset.zero;
    (side.parentData! as _Slot).offset = Offset(width - _sideWidth, 0);
    size = constraints.constrain(
      Size(width, math.max(main.size.height, side.size.height)),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  // Die Spalte liegt zuletzt und bekommt Tipps zuerst
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
