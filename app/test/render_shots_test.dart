// Renders the scene to PNGs in build/shots/, for looking at the art without a
// device. Run: flutter test test/render_shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/skogsra_game.dart';
import 'package:skogsra/trail/demo.dart';
import 'package:skogsra/trail/trail_layout.dart';

const w = 390.0, h = 844.0, dpr = 2.0;

Future<void> shot(WidgetTester tester, String name, SkogsraGame g) async {
  await tester.runAsync(() async {
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    c.scale(dpr);
    g.render(c);
    final img = await rec.endRecording().toImage(
      (w * dpr).round(),
      (h * dpr).round(),
    );
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('build/shots/$name.png');
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<SkogsraGame> make(int n) async {
  final g = SkogsraGame(entries: Demo.make(n).entries);
  await g.onLoad();
  g.onGameResize(Vector2(w, h));
  return g;
}

void step(SkogsraGame g, double seconds) {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    g.update(1 / 60);
  }
}

void main() {
  testWidgets('render shots', (tester) async {
    await tester.runAsync(() async {
      final font = FontLoader('Karla')
        ..addFont(rootBundle.load('assets/fonts/Karla.ttf'));
      await font.load();
    });

    var g = await make(10);
    step(g, 1);
    await shot(tester, '1-timer-idle', g);

    g
      ..running = true
      ..remaining = .62
      ..sessionIntention =
          'Sort the winter clothes and take two bags to the charity shop'
      ..sessionTag = 'flat'
      ..timeLeftLabel = '15:31';
    step(g, 3);
    await shot(tester, '2-timer-running', g);

    // On the way down: a third and two thirds of the descent.
    g = await make(10);
    for (final y in const [.33, .66]) {
      g.camY = g.camYTarget = y;
      step(g, .05);
      await shot(tester, '2b-descent-${(y * 100).round()}', g);
    }

    g = await make(10);
    g.camY = g.camYTarget = 1;
    step(g, 1);
    await shot(tester, '3-trail', g);
    g.debugGlow = false;
    await shot(tester, '3b-trail-surface-only', g);
    g.debugGlow = true;

    g.camX -= 260;
    step(g, .05);
    await shot(tester, '4-trail-back', g);

    g.filterTag = 'work';
    step(g, .05);
    await shot(tester, '5-trail-filter', g);

    g = await make(10);
    g.place(
      const TrailEntry(
        id: 'new-1',
        day: 20,
        kindId: 'tent',
        tag: 'flat',
        label: 'Sorted the winter clothes',
      ),
    );
    step(g, 1.2);
    await shot(tester, '6-placing-walk', g);
    step(g, 4.5);
    await shot(tester, '6b-placing-flare', g);
    step(g, 3);
    await shot(tester, '7-placing-lit', g);

    g = await make(300);
    g.camY = g.camYTarget = 1;
    step(g, 1);
    await shot(tester, '8-trail-300', g);

    g = await make(0);
    g.camY = g.camYTarget = 1;
    step(g, 1);
    await shot(tester, '9-trail-empty', g);
  });
}
