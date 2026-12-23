import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/light_kinds.dart';
import 'package:skogsra/scene/skogsra_game.dart';
import 'package:skogsra/trail/demo.dart';
import 'package:skogsra/trail/trail_layout.dart';

void main() {
  test('timer view: no sideways drag or flick', () async {
    final g = SkogsraGame(entries: Demo.make(10).entries);
    await g.onLoad();
    g.onGameResize(Vector2(390, 844));
    final x0 = g.camX;
    g.panX(-200);
    g.endPan(-3000, 0, vertical: false);
    for (var i = 0; i < 120; i++) {
      g.update(1 / 60);
    }
    expect(g.camX, x0);
  });

  // Flame calls onGameResize on every GameWidget rebuild (e.g. setState after
  // tapping a button). That once reset the character to the end of the trail,
  // so placing a light looked like a teleport.
  test('placing walks, even when the widget rebuilds mid-walk', () async {
    final g = SkogsraGame(entries: Demo.make(10).entries);
    await g.onLoad();
    final size = Vector2(390, 844);
    g.onGameResize(size);
    g.camY = g.camYTarget = 1;

    final start = g.charX;
    g.place(const TrailEntry(id: 'x', day: 99, kindId: 'lamp'));
    g.onGameResize(size); // rebuild right after tapping
    expect(g.charX, start, reason: 'must not jump to the new light');

    var last = g.charX;
    var maxStep = 0.0;
    for (var i = 0; i < 60 * 8; i++) {
      g.update(1 / 60);
      if (i % 20 == 0) g.onGameResize(size); // more rebuilds while walking
      maxStep = (g.charX - last).abs() > maxStep
          ? (g.charX - last).abs()
          : maxStep;
      last = g.charX;
    }
    expect(
      g.charX,
      greaterThan(start + 390),
      reason: 'arrived past the new light',
    );
    expect(maxStep, lessThan(10), reason: 'no frame moves more than a few dp');
  });

  // The camera once kept the right edge of the screen just past the wanderer,
  // so it walked along the edge, worse the further out the zoom.
  for (final zoom in [.8, .25, 1.15]) {
    test('the camera keeps the wanderer in the middle (zoom $zoom)', () async {
      final g = SkogsraGame(entries: Demo.make(10).entries);
      await g.onLoad();
      g.onGameResize(Vector2(390, 844));
      g.camY = g.camYTarget = 1;
      g.zoom = zoom;
      double onScreen(double x) => 195 + (x - g.camX - 195) * zoom;

      g.place(const TrailEntry(id: 'x', day: 99, kindId: 'lantern'));
      final seen = <double>[];
      while (g.locked) {
        g.update(1 / 60);
        if (g.charWalking) seen.add(onScreen(g.charX));
      }
      // The middle of the walk: past easing onto the wanderer at the start,
      // before braking into the framing of the new light at the end.
      final mid = seen.sublist(seen.length * 3 ~/ 10, seen.length * 7 ~/ 10);
      expect(
        mid.reduce(min),
        greaterThan(390 * .38),
        reason: 'not at the left',
      );
      expect(mid.reduce(max), lessThan(390 * .52), reason: 'not at the right');
      expect(
        seen.reduce(max),
        lessThan(390 * .85),
        reason: 'never at the edge',
      );

      for (var i = 0; i < 180; i++) {
        g.update(1 / 60);
      }
      // At rest the new light and the wanderer past it share the middle.
      final light = onScreen(g.xs.last), char = onScreen(g.charX);
      expect(light, inExclusiveRange(390 * .1, 195));
      expect(char, inExclusiveRange(195, 390 * .8));
    });
  }

  test('a flick carries on at the speed of the finger, at any zoom', () async {
    final g = SkogsraGame(entries: Demo.make(10).entries);
    await g.onLoad();
    g.onGameResize(Vector2(390, 844));
    g.camY = g.camYTarget = 1;
    g.zoom = .25;
    g.camX = g.xs[4] - 195;
    final x0 = g.camX;
    g.panX(40);
    g.endPan(600, 0, vertical: false);
    final x1 = g.camX;
    g.update(1 / 60);
    // 600 dp/s on screen is 2400 dp/s of trail at a quarter zoom.
    expect((x1 - x0) * .25, closeTo(-40, .01));
    expect((g.camX - x1) * .25 * 60, closeTo(-600, 30));
  });

  // Pulling up at the woods (under the ground) once shook the view: every
  // tremble of the finger back down got through the edge, none up did.
  test('a finger trembling against an edge does not shake the view', () async {
    final g = SkogsraGame(entries: Demo.make(10).entries);
    await g.onLoad();
    g.onGameResize(Vector2(390, 844));
    g.camY = g.camYTarget = 1;
    g.zoom = .25;
    for (var i = 0; i < 40; i++) {
      g.panY(i.isEven ? -6 : 2); // up, with a tremble
      expect(g.camY, 1);
    }
    g.endPan(0, -200, vertical: true);
    for (var i = 0; i < 30; i++) {
      g.update(1 / 60);
      expect(g.camY, 1);
    }

    // Sideways far past the end of the trail: it stretches, a little and
    // ever less, and never jumps back while the finger trembles.
    final x0 = g.camX;
    double? last;
    for (var i = 0; i < 80; i++) {
      g.panX(i.isEven ? -60 : 20);
      if (last != null && i.isEven) expect(g.camX, greaterThan(last));
      if (i.isEven) last = g.camX;
    }
    final stretched = g.camX;
    g.endPan(0, 0, vertical: false);
    for (var i = 0; i < 90; i++) {
      g.update(1 / 60);
    }
    final edge = g.camX;
    for (var i = 0; i < 30; i++) {
      g.update(1 / 60);
    }
    expect(g.camX, edge, reason: 'back at the edge and still');
    expect(edge, greaterThan(x0), reason: 'the edge is past the rest');
    expect(stretched - edge, greaterThan(0));
    expect(stretched - edge, lessThan(390 * .15 / .25), reason: 'stretch');
  });

  test('a hard flick past the end bounces back, not far out', () async {
    final g = SkogsraGame(entries: Demo.make(10).entries);
    await g.onLoad();
    g.onGameResize(Vector2(390, 844));
    g.camY = g.camYTarget = 1;
    g.zoom = .8;
    final x0 = g.camX;
    g.panX(-10);
    g.endPan(-9000, 0, vertical: false);
    var far = 0.0;
    for (var i = 0; i < 120; i++) {
      g.update(1 / 60);
      far = max(far, g.camX);
    }
    // At rest it frames the last light; the end is a little further on.
    expect((far - x0) * .8, lessThan(390 * .45));
    expect(g.camX - x0, lessThan((far - x0) * .7));
  });

  test('lighting: turns to the light, holds the lantern up, turns back; '
      'standing, now and then looks back at it', () async {
    final g = SkogsraGame(entries: Demo.make(10).entries);
    await g.onLoad();
    g.onGameResize(Vector2(390, 844));
    g.camY = g.camYTarget = 1;
    g.place(const TrailEntry(id: 'x', day: 99, kindId: 'campfire'));
    var raisedFacingIt = false;
    while (g.locked) {
      g.update(1 / 60);
      if (g.charRaise > .95 && g.charFace < 0) raisedFacingIt = true;
    }
    expect(raisedFacingIt, isTrue);
    expect(g.charRaise, 0);
    expect(g.charFace, 1, reason: 'back to the way ahead');

    var looked = false;
    for (var i = 0; i < 60 * 30; i++) {
      g.update(1 / 60);
      if (g.charFace < 0) looked = true;
    }
    expect(looked, isTrue, reason: 'looks back within half a minute');
  });

  test('dev: jump to the next rare light and to the one before', () async {
    final g = SkogsraGame(entries: Demo.make(300).entries);
    await g.onLoad();
    g.onGameResize(Vector2(390, 844));
    g.camY = g.camYTarget = 1;
    g.camX = 0;
    void settle() {
      for (var i = 0; i < 240; i++) {
        g.update(1 / 60);
      }
    }

    int centred() {
      final mid = g.camX + 195;
      var best = 0;
      for (var i = 1; i < g.xs.length; i++) {
        if ((g.xs[i] - mid).abs() < (g.xs[best] - mid).abs()) best = i;
      }
      return best;
    }

    g.jumpRare();
    settle();
    final i = centred();
    expect(lightKindById[g.entries[i].kindId]!.isRare, isTrue);
    expect((g.xs[i] - g.camX - 195).abs(), lessThan(2));
    g.jumpLight(-1);
    settle();
    expect(centred(), i - 1);
  });
}
