import 'package:couchowl/l10n/app_localizations.dart';
import 'package:couchowl/pages/task_list.dart';
import 'package:couchowl/theme/skin.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Aufgaben: Zustand, Ring und Zeilen aus dem Stand des Servers', (
    tester,
  ) async {
    final seen = <String, TaskView>{};
    final tasks = {
      'läuft': {
        'running': true,
        'done': 30,
        'total': 120,
        'skipped': 2,
        'current': 'CatDog, S02',
      },
      'wartet': {
        'running': true,
        'done': 5,
        'total': 10,
        'waiting': 1767348000,
        'waiting_for': 'musicbrainz',
      },
      'limit': {
        'running': false,
        'done': 543,
        'total': 2648,
        'error': 'omdb_limit',
        'finished': 1767340000,
      },
      'kaputt': {
        'running': false,
        'error': 'rate_limited:musicbrainz',
        'finished': 1767340000,
      },
      'fertig': {
        'running': false,
        'done': 3,
        'total': 3,
        'finished': 1767340000,
      },
      'nie': {'running': false},
    };
    await tester.pumpWidget(
      MaterialApp(
        theme: Skin.dark.toTheme(),
        locale: const Locale('de'),
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        home: Builder(
          builder: (context) {
            tasks.forEach((k, t) => seen[k] = taskView(context, t));
            return const SizedBox();
          },
        ),
      ),
    );
    expect(seen['läuft']!.state, TaskState.running);
    expect(seen['läuft']!.share, .25);
    expect(seen['läuft']!.line, 'Läuft: 30 von 120');
    expect(seen['läuft']!.sub, 'gerade: CatDog, S02 · 2 ausgelassen');
    // Die Quelle weist ab: läuft, zählt aber als pausiert und nennt die Uhrzeit
    expect(seen['wartet']!.state, TaskState.paused);
    expect(
      seen['wartet']!.line,
      startsWith('Wartet auf MusicBrainz, geht um '),
    );
    expect(seen['limit']!.state, TaskState.paused);
    expect(seen['kaputt']!.state, TaskState.failed);
    expect(seen['kaputt']!.line, startsWith('MusicBrainz nimmt gerade keine'));
    expect((seen['fertig']!.state, seen['fertig']!.share), (TaskState.done, 1));
    expect(seen['nie']!.state, TaskState.never);
  });

  testWidgets(
    'Aufgabe läuft: „Abbrechen“ links vom Schild, auch auf dem Handy',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var cancelled = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: Skin.dark.toTheme(),
          locale: const Locale('de'),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          home: Scaffold(
            body: TaskRow(
              name: 'Intro und Abspann suchen',
              info: 'Erklärung',
              view: (
                state: TaskState.running,
                share: .38,
                line: 'Läuft: 112 von 294',
                sub: 'gerade: CatDog, S02',
              ),
              onRun: () {},
              onCancel: () => cancelled = true,
            ),
          ),
        ),
      );
      final cancel = find.text('Abbrechen');
      expect(
        tester.getTopLeft(cancel).dx,
        lessThan(tester.getTopLeft(find.text('Läuft')).dx),
      );
      expect(find.text('38\u202f%'), findsOneWidget);
      await tester.tap(cancel);
      expect(cancelled, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
