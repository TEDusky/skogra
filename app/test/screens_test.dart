// List, Detail and About, and the controls over the scene that open them,
// with shots in build/shots/screen-*.png. Run: flutter test test/screens_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/main.dart';
import 'package:skogsra/receipts/receipt.dart';
import 'package:skogsra/receipts/receipt_store.dart';
import 'package:skogsra/receipts/receipts_cubit.dart';
import 'package:skogsra/scene/scene_touches.dart';
import 'package:skogsra/scene/skogsra_game.dart';
import 'package:skogsra/screens/list_screen.dart';
import 'package:skogsra/session/session_cubit.dart';
import 'package:skogsra/session/session_store.dart';
import 'package:skogsra/ui/dates.dart';
import 'package:skogsra/version.dart';

const w = 390.0, h = 844.0, dpr = 2.0;
final _frame = GlobalKey();
final _now = DateTime(2026, 12, 28, 22);

Receipt _r(
  String id,
  DateTime at,
  String label, {
  String? tag,
  String? note,
  String kind = 'lantern',
}) => Receipt(
  id: id,
  finishedAt: at,
  label: label,
  tag: tag,
  note: note,
  lengthMin: 25,
  lightKind: kind,
);

Ledger _some() => Ledger(
  receipts: [
    _r('a', DateTime(2025, 11, 3, 18), 'Planted the bulbs', tag: 'garden'),
    _r('b', DateTime(2026, 12, 21, 9), 'Sprint planning', tag: 'work'),
    _r(
      'c',
      DateTime(2026, 12, 21, 15),
      'Wrote the API docs for the export endpoint, with examples',
      tag: 'work',
      kind: 'cairn',
    ),
    _r(
      'd',
      DateTime(2026, 12, 27, 20),
      'Fixed the dripping tap',
      tag: 'flat',
      note: 'A new washer. Took ten minutes once the water was off.',
      kind: 'campfire',
    ),
    _r(
      'e',
      DateTime(2026, 12, 28, 10),
      'Reviewed 3 pull requests',
      tag: 'Work',
    ),
    _r('f', DateTime(2026, 12, 28, 16), 'Paid the bills', kind: 'tent'),
  ],
);

Future<void> _size(WidgetTester tester) async {
  tester.view.physicalSize = const Size(w * dpr, h * dpr);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
}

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
    final f = File('build/shots/screen-$name.png');
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

SkogsraGame _game(WidgetTester tester) =>
    tester.widget<SceneTouches>(find.byType(SceneTouches)).game;

Future<void> _app(WidgetTester tester, ReceiptsCubit receipts) async {
  await _size(tester);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: SkogsraApp(
        session: SessionCubit(MemorySessionStore()),
        receipts: receipts,
      ),
    ),
  );
  await _wait(tester, 1);
}

/// Down to the trail view, and let it settle.
Future<void> _toTrail(WidgetTester tester) async {
  await tester.dragFrom(const Offset(w / 2, 600), const Offset(0, -500));
  await _wait(tester, 2.5);
}

/// The list, as opened from the trail but with a fixed today.
Future<void> _list(WidgetTester tester, ReceiptsCubit receipts) async {
  await _size(tester);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Karla'),
        home: Scaffold(
          body: BlocProvider.value(
            value: receipts,
            child: ListScreen(
              tags: () => receipts.tags,
              onShowOnTrail: (_) {},
              now: () => _now,
            ),
          ),
        ),
      ),
    ),
  );
  await _wait(tester, .5);
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Karla')
      ..addFont(rootBundle.load('assets/fonts/Karla.ttf'));
    await font.load();
  });

  test('dates are written as people say them', () {
    expect(Dates.heading(DateTime(2026, 12, 28, 1), _now), 'Today');
    expect(Dates.heading(DateTime(2026, 12, 27, 23), _now), 'Yesterday');
    expect(Dates.heading(DateTime(2026, 12, 21), _now), 'Monday 21 December');
    expect(
      Dates.heading(DateTime(2025, 11, 3), _now),
      'Monday 3 November 2025',
    );
    // Yesterday across a month and a year.
    expect(
      Dates.heading(DateTime(2026, 12, 31), DateTime(2027, 1, 1, 8)),
      'Yesterday',
    );
    expect(
      Dates.full(DateTime(2026, 12, 28, 9, 5)),
      'Monday 28 December 2026 · 09:05',
    );
  });

  test('the version shown is the one in pubspec.yaml', () {
    final line = File(
      'pubspec.yaml',
    ).readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(line, 'version: $appVersion+$appBuild');
  });

  testWidgets('list: newest first, by day, filtered', (tester) async {
    final receipts = ReceiptsCubit(MemoryReceiptStore(), _some());
    await _list(tester, receipts);
    expect(find.text('6 LIGHTS'), findsOneWidget);
    final order = [
      'TODAY',
      'Paid the bills',
      'Reviewed 3 pull requests',
      'YESTERDAY',
      'Fixed the dripping tap',
      'MONDAY 21 DECEMBER',
      'MONDAY 3 NOVEMBER 2025',
    ];
    final ys = [for (final t in order) tester.getTopLeft(find.text(t)).dy];
    expect(ys, [...ys]..sort(), reason: 'in this order down the page');
    await _shot(tester, '1-list');

    // A tag in any case is the same tag.
    await tester.tap(find.text('WORK').first);
    await _wait(tester, .3);
    expect(receipts.state.filterTag, isNotNull);
    expect(find.text('3 LIGHTS'), findsOneWidget);
    expect(find.text('Paid the bills'), findsNothing);
    expect(find.text('Sprint planning'), findsOneWidget);
    await _shot(tester, '2-list-filtered');
    await tester.tap(find.text('ALL'));
    await _wait(tester, .3);
    expect(receipts.state.filterTag, isNull);
  });

  testWidgets('list: nothing yet', (tester) async {
    await _list(tester, ReceiptsCubit(MemoryReceiptStore()));
    expect(
      find.text('Nothing finished yet.\nThe woods are dark.'),
      findsOneWidget,
    );
    await _shot(tester, '3-list-empty');
  });

  testWidgets('a light opens its receipt; edit, then delete', (tester) async {
    final store = MemoryReceiptStore(_some());
    final receipts = ReceiptsCubit(store, store.ledger);
    await _app(tester, receipts);
    final game = _game(tester);
    await _toTrail(tester);
    expect(game.camY, greaterThan(.95));
    await _shot(tester, '4-trail-chrome');

    // The last light, in the middle at rest. Tapped: what got finished
    // there, written over it.
    final i = game.indexOf('f');
    final at = game.lightScreen(i)!;
    await tester.tapAt(at);
    await _wait(tester, .6);
    expect(game.reading, i);
    expect(find.text('Show on trail'), findsNothing, reason: 'still the trail');
    await _shot(tester, '4b-light-read');
    // Somewhere else: the words go. Tapped again, then again: its receipt.
    await tester.tapAt(const Offset(60, 300));
    await _wait(tester, .3);
    expect(game.reading, isNull);
    await tester.tapAt(at);
    await _wait(tester, .3);
    await tester.tapAt(at);
    await _wait(tester, .6);
    expect(find.text('Paid the bills'), findsOneWidget);
    expect(find.text('Show on trail'), findsNothing, reason: 'back does that');
    await _shot(tester, '5-detail');

    // Edited as typed; the light stays as it was.
    await tester.enterText(find.byType(TextField).first, 'Paid the bills, all');
    await _wait(tester, .7);
    expect(receipts.byId('f')!.label, 'Paid the bills, all');
    expect(receipts.byId('f')!.lightKind, 'tent');
    expect(game.entries[i].label, 'Paid the bills, all');
    // An empty label is not taken.
    await tester.enterText(find.byType(TextField).first, '  ');
    await _wait(tester, .7);
    expect(find.text('A receipt needs a line.'), findsOneWidget);
    expect(receipts.byId('f')!.label, 'Paid the bills, all');
    await tester.enterText(find.byType(TextField).first, 'Paid the bills');
    // A tag, and a note.
    await tester.tap(find.text('FLAT'));
    await tester.enterText(find.byType(TextField).last, 'Water and power.');
    await _wait(tester, .7);
    expect(receipts.byId('f')!.tag, 'flat');
    expect(receipts.byId('f')!.note, 'Water and power.');

    // Delete asks first.
    await tester.tap(find.text('Delete'));
    await _wait(tester, .4);
    expect(
      find.text('Delete this receipt?\nIts light goes out.'),
      findsOneWidget,
    );
    await _shot(tester, '6-delete');
    await tester.tap(find.text('Keep it'));
    await _wait(tester, .4);
    expect(receipts.byId('f'), isNotNull);
    await tester.tap(find.text('Delete'));
    await _wait(tester, .4);
    await tester.tap(find.text('Delete').last);
    await _wait(tester, 1);
    // Gone, and back on the trail where it was.
    expect(receipts.byId('f'), isNull);
    expect(game.entries.map((e) => e.id), ['a', 'b', 'c', 'd', 'e']);
    expect(find.text('Paid the bills'), findsNothing);
    await receipts.saved;
    expect(store.ledger.receipts, hasLength(5));
    await _shot(tester, '7-after-delete');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the list from the trail; show on trail', (tester) async {
    final receipts = ReceiptsCubit(MemoryReceiptStore(), _some());
    await _app(tester, receipts);
    final game = _game(tester);
    // Not on the timer view: there, ? is.
    expect(find.bySemanticsLabel('About'), findsOneWidget);
    await _toTrail(tester);

    // The filter on the trail: one chip, opened to pick.
    await tester.tap(find.text('ALL'));
    await _wait(tester, .3);
    await tester.tap(find.text('FLAT'));
    await _wait(tester, .3);
    expect(receipts.state.filterTag, 'flat');
    expect(game.filterTag, 'flat');
    await _shot(tester, '8-trail-filtered');

    await tester.tap(find.bySemanticsLabel('List'));
    await _wait(tester, .6);
    expect(find.text('1 LIGHT'), findsOneWidget, reason: 'the same filter');
    await tester.tap(find.text('ALL'));
    await _wait(tester, .3);
    await tester.tap(find.text('Sprint planning'));
    await _wait(tester, .6);
    await tester.tap(find.text('Show on trail'));
    await _wait(tester, 2.5);
    expect(find.text('Show on trail'), findsNothing);
    // The camera has eased to that light, its words over it.
    final x = game.lightScreen(game.indexOf('b'))!.dx;
    expect(x, closeTo(w / 2, w * .3));
    expect(game.reading, game.indexOf('b'));
    await _shot(tester, '9-shown-on-trail');
    expect(tester.takeException(), isNull);
  });

  testWidgets('about, from the timer view', (tester) async {
    await _app(tester, ReceiptsCubit(MemoryReceiptStore()));
    // A fresh trail has no tags: no filter.
    await tester.tap(find.bySemanticsLabel('About'));
    await _wait(tester, .6);
    expect(find.text('WHAT IT IS NOT'), findsOneWidget);
    expect(find.text('VERSION $appVersion ($appBuild)'), findsOneWidget);
    await _shot(tester, '10-about');
    await tester.tap(find.bySemanticsLabel('Back'));
    await _wait(tester, .6);
    expect(find.text('WHAT IT IS NOT'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
