// Reading a light: its words over it, and the breath a new light takes.
// Shots in build/shots/read-*.png. Run: flutter test test/reading_test.dart
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flame/game.dart';
import 'package:skogsra/scene/skogsra_game.dart';
import 'package:skogsra/trail/demo.dart';
import 'package:skogsra/trail/trail_layout.dart';

import 'render_shots_test.dart' show make, shot, step;

Future<void> _font(WidgetTester tester) => tester.runAsync(() async {
  final font = FontLoader('Karla')
    ..addFont(rootBundle.load('assets/fonts/Karla.ttf'));
  await font.load();
});

Future<SkogsraGame> _onTrail(SkogsraGame g) async {
  g.camY = g.camYTarget = 1;
  step(g, 1);
  return g;
}

void main() {
  test('a light read: words over it; elsewhere, they go', () async {
    final g = await _onTrail(await make(10));
    final i = g.entries.length - 1;
    expect(g.reading, isNull);
    g.read(i);
    step(g, .6);
    expect(g.reading, i);
    // The words are over the light, and can be tapped.
    final at = g.lightScreen(i)!;
    final words = [
      for (var y = at.dy; y > 0; y -= 4)
        if (g.wordsAt(at.translate(0, y - at.dy)) != null) y,
    ];
    expect(words, isNotEmpty);
    expect(words.first, lessThan(at.dy));
    g.read(null);
    step(g, .6);
    expect(g.reading, isNull);
    expect(g.wordsAt(Offset(at.dx, words.first)), isNull);
  });

  test(
    'the words go up to the timer with the view, and as a light is lit',
    () async {
      final g = await _onTrail(await make(10));
      g.read(3);
      step(g, .3);
      g.camYTarget = 0;
      step(g, .1);
      expect(g.reading, isNull);

      g.camY = g.camYTarget = 1;
      step(g, 1);
      g.read(3);
      g.place(_next(g));
      step(g, .1);
      expect(g.reading, isNull);
    },
  );

  testWidgets('read shots', (tester) async {
    await _font(tester);
    // One of each kind: the words over a high lantern, a low candle, a tent.
    final kinds = Demo.eachKind();
    for (final id in ['lantern', 'candle', 'tent', 'hanging']) {
      final g = SkogsraGame(entries: kinds.entries);
      await g.onLoad();
      g.onGameResize(Vector2(390, 844));
      await _onTrail(g);
      final i = g.entries.indexWhere((e) => e.kindId == id);
      g.showLight(g.entries[i].id);
      step(g, 4);
      await shot(tester, 'read-$id', g);
    }

    // A long label, zoomed out.
    final g = await _onTrail(await make(30));
    final long = g.entries.lastIndexWhere((e) => e.label.length > 40);
    g.showLight(g.entries[long].id);
    g.zoom = .6;
    step(g, 4);
    await shot(tester, 'read-long-zoomed', g);
  });

  testWidgets('breath shots', (tester) async {
    await _font(tester);
    final g = await _onTrail(await make(6));
    g.place(_next(g));
    // Until the placing is done.
    for (var n = 0; n < 60 * 20 && g.locked; n++) {
      step(g, 1 / 60);
    }
    await shot(tester, 'breath-0', g);
    step(g, .3 + .9);
    await shot(tester, 'breath-1-full', g);
    step(g, 1.2);
    await shot(tester, 'breath-2-after', g);
  });
}

/// One more light after the last on [g]'s trail, the same day.
TrailEntry _next(SkogsraGame g) => TrailEntry(
  id: 'new-${g.entries.length}',
  day: g.entries.last.day,
  kindId: 'lantern',
  tag: 'work',
  label: 'Fixed the login bug',
);
