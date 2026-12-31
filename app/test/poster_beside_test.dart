import 'package:couchowl/widgets/poster_beside.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Cover ist so hoch wie der Kasten, Breite 2:3', (tester) async {
    const poster = Key('cover');
    const box = Key('kasten');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 800,
            child: PosterBeside(
              poster: const ColoredBox(key: poster, color: Color(0xFF000000)),
              // Schmaler heißt höher: so muss nachgemessen werden
              box: LayoutBuilder(
                builder: (context, c) => SizedBox(
                  key: box,
                  width: c.maxWidth,
                  height: 200000 / c.maxWidth,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final cover = tester.getSize(find.byKey(poster));
    final frame = tester.getSize(find.byKey(box));
    expect((cover.height - frame.height).abs(), lessThan(1.5));
    expect(cover.width, closeTo(cover.height * 2 / 3, 6));
    expect(cover.width + 36 + frame.width, closeTo(800, 1));
  });
}
