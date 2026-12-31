import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Cover links neben einem Kasten, genau so hoch wie der Kasten; die Breite folgt dem
/// Seitenverhältnis 2:3. Ein breiteres Cover macht den Kasten schmaler und damit höher,
/// darum wird ein paar Mal nachgemessen, bis sich die Höhe kaum noch ändert.
class PosterBeside extends MultiChildRenderObjectWidget {
  PosterBeside({
    super.key,
    required Widget poster,
    required Widget box,
    this.gap = 36,
  }) : super(children: [poster, box]);

  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPosterBeside(gap);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderPosterBeside).gap = gap;
}

class _Slot extends ContainerBoxParentData<RenderBox> {}

class _RenderPosterBeside extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Slot>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Slot> {
  _RenderPosterBeside(this._gap);

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  static const _ratio = 2 / 3;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  @override
  void performLayout() {
    final poster = firstChild!;
    final box = childAfter(poster)!;
    final width = constraints.maxWidth;
    // Der Kasten liegt zuletzt immer mit der Breite, die das Cover übrig lässt; das Cover
    // weicht danach höchstens knapp vom Seitenverhältnis ab
    var posterWidth = 0.0;
    var height = 0.0;
    for (var i = 0; i < 6; i++) {
      final boxWidth = (width - posterWidth - _gap).clamp(0.0, width);
      box.layout(BoxConstraints(maxWidth: boxWidth), parentUsesSize: true);
      height = box.size.height;
      // Höchstens die halbe Breite, damit dem Kasten immer Platz bleibt
      final next = (height * _ratio).clamp(0.0, width / 2);
      if ((next - posterWidth).abs() < 1 || i == 5) break;
      posterWidth = next;
    }
    poster.layout(
      BoxConstraints.tight(Size(posterWidth, height)),
      parentUsesSize: true,
    );
    (poster.parentData! as _Slot).offset = Offset.zero;
    (box.parentData! as _Slot).offset = Offset(posterWidth + _gap, 0);
    size = constraints.constrain(Size(width, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
