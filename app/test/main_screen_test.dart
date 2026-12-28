import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/main.dart';

void main() {
  testWidgets('main screen builds, dev panel places a light', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    // Lighting one without a session: on a fake trail only.
    expect(find.text('light the next one'), findsNothing);
    // The dev panel, folded away at first.
    await tester.tap(find.text('dev'));
    await tester.pump();
    await tester.tap(find.text('10'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('light the next one'), findsOneWidget);

    await tester.tap(find.text('light the next one'));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('300'));
    await tester.pump(const Duration(milliseconds: 100));

    // Drag down to the trail and sideways, no exceptions.
    await tester.dragFrom(const Offset(195, 600), const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.dragFrom(const Offset(195, 600), const Offset(200, 0));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  });
}
