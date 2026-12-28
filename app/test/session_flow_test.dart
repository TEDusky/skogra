// The session loop on Main, end to end, with a shot of each moment in
// build/shots/moment-*.png. Run: flutter test test/session_flow_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/main.dart';
import 'package:skogsra/platform/session_alarm.dart';
import 'package:skogsra/receipts/receipt.dart';
import 'package:skogsra/receipts/receipt_store.dart';
import 'package:skogsra/receipts/receipts_cubit.dart';
import 'package:skogsra/scene/scene_touches.dart';
import 'package:skogsra/session/moments.dart';
import 'package:skogsra/session/session.dart';
import 'package:skogsra/session/session_cubit.dart';
import 'package:skogsra/session/session_store.dart';
import 'package:skogsra/ui/kit.dart';

const w = 390.0, h = 844.0, dpr = 2.0;
final _frame = GlobalKey();

Future<void> _app(
  WidgetTester tester,
  SessionCubit session, {
  ReceiptsCubit? receipts,
  SessionAlarm? alarm,
}) async {
  tester.view.physicalSize = const Size(w * dpr, h * dpr);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: SkogsraApp(session: session, receipts: receipts, alarm: alarm),
    ),
  );
  await _wait(tester, 1);
}

/// What is on the trail now.
List<String> _lights(WidgetTester tester) => [
  for (final e
      in tester.widget<SceneTouches>(find.byType(SceneTouches)).game.entries)
    e.label,
];

/// The app goes to the background, or comes back, the way Android tells it.
Future<void> _life(WidgetTester tester, List<AppLifecycleState> steps) async {
  for (final s in steps) {
    tester.binding.handleAppLifecycleStateChanged(s);
    await tester.pump();
  }
}

const _away = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];
const _back = [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

/// Writes down what the app asks of the notifications.
class _Alarm implements SessionAlarm {
  final calls = <String>[];
  DateTime? at;

  @override
  Future<void> askOnce() async => calls.add('ask');

  @override
  Future<void> set(DateTime at, {String? intention}) async {
    this.at = at;
    calls.add('set ${intention ?? '-'}');
  }

  @override
  Future<void> clear() async => calls.add('clear');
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
    // First launch: no receipts, dark woods.
    final session = SessionCubit(MemorySessionStore());
    final store = MemoryReceiptStore();
    final receipts = ReceiptsCubit(store);
    final alarm = _Alarm();
    await _app(tester, session, receipts: receipts, alarm: alarm);
    expect(_lights(tester), isEmpty);
    // The app is open: no notification left from before.
    expect(alarm.calls, ['clear']);
    await _shot(tester, '0-idle');

    // Tap play: the clock rises, the question comes in under it. The first
    // time, the app asks whether it may notify.
    await tester.tapAt(const Offset(w / 2, h * .47));
    await _wait(tester, 1.2);
    expect(session.state.phase, Phase.arming);
    expect(alarm.calls.last, 'ask');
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

    // Away from the app: its end comes as a notification, set once. Back:
    // none.
    alarm.calls.clear();
    await _life(tester, _away);
    expect(alarm.calls, ['set Fix the boiler']);
    expect(alarm.at, session.state.startedAt!.add(const Duration(minutes: 35)));
    await _life(tester, _back);
    expect(alarm.calls, ['set Fix the boiler', 'clear']);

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
    // Kept as a receipt, its light on the trail.
    final r = receipts.state.all.single;
    expect(r.label, 'Fix the boiler');
    expect(r.tag, 'flat');
    expect(r.note, 'The valve was stuck.');
    expect(r.lengthMin, 35);
    expect(_lights(tester), ['Fix the boiler']);
    await _shot(tester, '6-placing');
    await _wait(tester, 8);
    await _shot(tester, '7-lit');
    expect(tester.takeException(), isNull);

    // Idle in the background: nothing to notify.
    alarm.calls.clear();
    await _life(tester, _away);
    expect(alarm.calls, isEmpty);
    await _life(tester, _back);

    // Opened again: the same trail, from what was saved.
    await receipts.saved;
    expect(store.ledger.receipts.single.id, r.id);
    await tester.pumpWidget(const SizedBox());
    await _app(
      tester,
      SessionCubit(MemorySessionStore()),
      receipts: await tester.runAsync(() => ReceiptsCubit.open(store)),
    );
    expect(_lights(tester), ['Fix the boiler']);
  });

  testWidgets('the trail is the receipts; fake trails leave them be', (
    tester,
  ) async {
    final store = MemoryReceiptStore(
      Ledger(
        receipts: [
          for (final (i, day) in const [(0, 1), (1, 1), (2, 4)])
            Receipt(
              id: 'r$i',
              finishedAt: DateTime(2026, 12, day, 9 + i),
              label: 'Thing $i',
              tag: 'work',
              lengthMin: 25,
              lightKind: 'cairn',
            ),
        ],
      ),
    );
    final receipts = ReceiptsCubit(store, store.ledger);
    final session = SessionCubit(MemorySessionStore());
    await _app(tester, session, receipts: receipts);
    expect(_lights(tester), ['Thing 0', 'Thing 1', 'Thing 2']);
    final game = tester.widget<SceneTouches>(find.byType(SceneTouches)).game;
    expect(game.entries.last.day - game.entries.first.day, 3);

    // A fake trail from the dev panel: shown, not kept.
    await tester.tap(find.text('dev'));
    await tester.pump();
    await tester.tap(find.text('50'));
    await tester.pump();
    expect(_lights(tester), hasLength(50));
    await tester.tap(find.text('light the next one'));
    await _wait(tester, .2);
    expect(_lights(tester), hasLength(51));
    expect(store.saves, 0);
    expect(receipts.state.all, hasLength(3));

    // A session is about the user's own trail. (Once lit, the view is down
    // on the trail: pulled back up to the clock.)
    for (var t = 0; t < 40 && game.locked; t++) {
      await _wait(tester, .5);
    }
    expect(game.locked, isFalse);
    await tester.dragFrom(const Offset(w / 2, 300), const Offset(0, 500));
    await _wait(tester, 2);
    expect(game.camY, lessThan(.3));
    await tester.tapAt(const Offset(w / 2, h * .47));
    await _wait(tester, 1.2);
    expect(session.state.phase, Phase.arming);
    expect(_lights(tester), ['Thing 0', 'Thing 1', 'Thing 2']);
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
