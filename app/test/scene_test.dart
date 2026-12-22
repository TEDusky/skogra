import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
