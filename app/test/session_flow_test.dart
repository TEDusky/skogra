// The session loop on Main, end to end, with a shot of each moment in
// build/shots/moment-*.png. Run: flutter test test/session_flow_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/main.dart';
import 'package:skogsra/session/moments.dart';
import 'package:skogsra/session/session.dart';
import 'package:skogsra/session/session_cubit.dart';
import 'package:skogsra/session/session_store.dart';
import 'package:skogsra/ui/kit.dart';

const w = 390.0, h = 844.0, dpr = 2.0;
final _frame = GlobalKey();

Future<void> _app(WidgetTester tester, SessionCubit session) async {
  tester.view.physicalSize = const Size(w * dpr, h * dpr);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: SkogsraApp(session: session),
    ),
  );
  await _wait(tester, 1);
}

/// Lets [seconds] pass in steps the scene can follow.
Future<void> _wait(WidgetTester tester, double seconds) async {
  for (var t = 0.0; t < seconds; t += .05) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (Platform.environment['SHOTS'] == '0') return;
  await tester.runAsync(() async {
    final b =
        _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: dpr);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('build/shots/moment-$name.png');
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Karla')
      ..addFont(rootBundle.load('assets/fonts/Karla.ttf'));
    await font.load();
  });

  test('the length steps', () {
    expect(stepMinutes(25, up: true), 30);
    expect(stepMinutes(25, up: false), 20);
    expect(stepMinutes(23, up: true), 25);
    expect(stepMinutes(9, up: true), 10);
    expect(stepMinutes(10, up: true), 15);
    expect(stepMinutes(11, up: false), 10);
    expect(stepMinutes(60, up: true), 75);
    expect(stepMinutes(61, up: false), 60);
    expect(stepMinutes(1, up: false), 1);
    expect(stepMinutes(180, up: true), 180);
  });

  testWidgets('earned: arm, start, stop, yes, note, light', (tester) async {
    final session = SessionCubit(MemorySessionStore());
    await _app(tester, session);
    await _shot(tester, '0-idle');

    // Tap play: the clock rises, the question comes in under it.
    await tester.tapAt(const Offset(w / 2, h * .47));
    await _wait(tester, 1.2);
    expect(session.state.phase, Phase.arming);
    expect(find.text('What would you like to get done?'), findsOneWidget);
    await _shot(tester, '1-arming');

    // A fresh app offers no tags of its own, only one to write.
    expect(find.text('FLAT'), findsNothing);
    expect(find.text('+ TAG'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Fix the boiler');
    // + tag takes the keyboard from the line: what is typed is the tag.
    await tester.tap(find.text('+ TAG'));
    await _wait(tester, .3);
    tester.testTextInput.enterText('flta');
    await tester.pump();
    // × gives it up: no tag, as before.
    await tester.tap(find.byKey(const ValueKey('cancel-tag')));
    await _wait(tester, .3);
    expect(find.text('+ TAG'), findsOneWidget);
    expect(find.text('FLTA'), findsNothing);
    // Again, done on the keyboard: picked.
    await tester.tap(find.text('+ TAG'));
    await _wait(tester, .3);
    tester.testTextInput.enterText('flat');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _wait(tester, .3);
    expect(find.text('FLAT'), findsOneWidget);
    final line = tester.widget<TextField>(find.byType(TextField));
    expect(line.controller!.text, 'Fix the boiler');
    // + twice: 25 → 30 → 35.
    final plus = find.byWidgetPredicate((w) => w is StepButton && w.up);
    await tester.tap(plus);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(plus);
    await _wait(tester, .3);
    // The keyboard up: the moment stays above it, the scene stays as it is.
    tester.view.viewInsets = const FakeViewPadding(bottom: 336 * dpr);
    await _wait(tester, .3);
    await _shot(tester, '2-arming-keyboard');
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await _wait(tester, .2);

    await tester.tap(find.text('Start'));
    await _wait(tester, 1.5);
    expect(session.state.phase, Phase.running);
    expect(session.state.minutes, 35);
    expect(session.state.intention, 'Fix the boiler');
    expect(session.state.tag, 'flat');
    await _shot(tester, '3-running');

    // Held to stop (the hold itself is timed by the wall clock).
    session.stop();
    await _wait(tester, 1.2);
    expect(find.text('Did you finish it?'), findsOneWidget);
    await _shot(tester, '4-confirm');

    await tester.tap(find.text('Yes'));
    await _wait(tester, 1);
    expect(session.state.phase, Phase.note);
    await _shot(tester, '5-note');

    await tester.enterText(find.byType(TextField), 'The valve was stuck.');
    await tester.pump();
    await tester.tap(find.text('Save and light it'));
    await _wait(tester, 2.5);
    expect(session.state.phase, Phase.idle);
    expect(session.state.minutes, 35, reason: 'the length sticks');
    await _shot(tester, '6-placing');
    await _wait(tester, 8);
    await _shot(tester, '7-lit');
    expect(tester.takeException(), isNull);
  });

  testWidgets('not yet, and something else', (tester) async {
    final session = SessionCubit(
      MemorySessionStore(
        Session(
          phase: Phase.running,
          intention: 'Hang the shelf',
          tag: 'flat',
          startedAt: DateTime.now().subtract(const Duration(minutes: 30)),
        ),
      ),
    );
    // Reopened after its time ran out: straight to confirm.
    expect(session.state.phase, Phase.confirm);
    await _app(tester, session);
    expect(find.text('Did you finish it?'), findsOneWidget);

    await tester.tap(find.text('Not yet'));
    await _wait(tester, 1);
    expect(session.state.phase, Phase.idle);
    expect(session.state.intention, 'Hang the shelf');

    // Next time it starts from what was meant.
    await tester.tapAt(const Offset(w / 2, h * .47));
    await _wait(tester, 1.2);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'Hang the shelf');
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.text('Just start'), findsOneWidget);
    await tester.tap(find.text('Just start'));
    await _wait(tester, .5);
    expect(session.state.intention, isNull);

    session.stop();
    await _wait(tester, 1.2);
    expect(find.text('Did you finish something?'), findsOneWidget);
    expect(find.text('Yes'), findsNothing);
    await _shot(tester, '8-confirm-no-intention');
    await tester.tap(find.text('I finished something'));
    await _wait(tester, .5);
    await tester.enterText(find.byType(TextField), 'Paid the bills');
    // Writing a new tag, the others step aside.
    expect(find.text('FLAT'), findsOneWidget);
    await tester.tap(find.text('+ TAG'));
    await _wait(tester, .3);
    expect(find.text('FLAT'), findsNothing);
    tester.testTextInput.enterText('garden');
    await _wait(tester, .3);
    await _shot(tester, '9-something-else');
    // Done straight away, without done on the keyboard: the tag counts.
    await tester.tap(find.text('Done'));
    await _wait(tester, 1);
    expect(session.state.phase, Phase.note);
    expect(session.state.label, 'Paid the bills');
    expect(session.state.tag, 'garden');
    expect(session.tags, ['garden', 'flat']);
    await tester.tap(find.text('Light it'));
    await _wait(tester, 1);
    expect(session.state.phase, Phase.idle);
    expect(tester.takeException(), isNull);
  });
}
