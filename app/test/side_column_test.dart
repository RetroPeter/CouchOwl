import 'package:couchowl/widgets/side_column.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget page(double sideHeight) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 800,
      child: SideColumn(
        sideWidth: 200,
        gap: 40,
        side: SizedBox(height: sideHeight),
        main: Builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SideRoom.clear(
                context,
                const SizedBox(key: Key('oben'), height: 100),
              ),
              const SideAware(child: SizedBox(key: Key('kasten'), height: 50)),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('Unterhalb der Spalte breit, daneben schmal', (tester) async {
    // Die Spalte endet über dem Kasten: volle Breite
    await tester.pumpWidget(page(80));
    await tester.pump();
    expect(tester.getSize(find.byKey(const Key('oben'))).width, 560);
    expect(tester.getSize(find.byKey(const Key('kasten'))).width, 800);

    // Die Spalte wird höher und reicht neben den Kasten: wieder schmal
    await tester.pumpWidget(page(300));
    await tester.pump();
    expect(tester.getSize(find.byKey(const Key('kasten'))).width, 560);
  });
}
