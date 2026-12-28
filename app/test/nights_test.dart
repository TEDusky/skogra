// The nights: which comes when, and how each looks, in
// build/shots/night-*.png. Run: flutter test test/nights_test.dart
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skogsra/main.dart';
import 'package:skogsra/scene/night_choice.dart';
import 'package:skogsra/scene/palette.dart';
import 'package:skogsra/scene/scene_touches.dart';

import 'render_shots_test.dart' show make, shot, step;

void main() {
  tearDown(() => Pal.night = nights.first);

  test(
    'a night at random each time the app opens, never the last one',
    () async {
      SharedPreferences.setMockInitialValues({});
      final random = Random(7);
      final seen = <String>{};
      String? last;
      for (var i = 0; i < 40; i++) {
        final c = await NightChoice.open(random: random);
        expect(c.tonight.id, isNot(last));
        last = c.tonight.id;
        seen.add(last);
      }
      expect(seen, hasLength(nights.length));
    },
  );

  test(
    'the moon moves on to the next night, and the app opens on another',
    () async {
      SharedPreferences.setMockInitialValues({});
      final a = await NightChoice.open(random: Random(1));
      final i = nights.indexOf(a.tonight);
      expect(a.next(), nights[(i + 1) % nights.length]);
      expect(a.next(), nights[(i + 2) % nights.length]);
      final b = await NightChoice.open(random: Random(1));
      expect(b.tonight, isNot(a.tonight));
    },
  );

  test('back after a while is opening the app again', () {
    var now = DateTime(2027, 3, 1, 9);
    final c = NightChoice.memory(random: Random(3), clock: () => now);
    final first = c.tonight;
    c.left();
    now = now.add(const Duration(minutes: 5));
    expect(c.back(), first);
    c.left();
    now = now.add(NightChoice.awhile);
    final second = c.back();
    expect(second, isNot(first));
    // Back without having been away (only a dialog over it): the same.
    expect(c.back(), second);
  });

  test('between two nights, a mix of both', () {
    final a = nights[0], b = nights[1];
    final m = Night.lerp(a, b, .5);
    expect(m.skyIdle[2], Color.lerp(a.skyIdle[2], b.skyIdle[2], .5));
    expect(m.moonAt, Offset.lerp(a.moonAt, b.moonAt, .5));
    expect(Night.lerp(a, b, 1), b);
  });

  testWidgets('a tap on the moon brings the next night over', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    final game = tester.widget<SceneTouches>(find.byType(SceneTouches)).game;
    expect(game.night, nights[0]);

    // Not from the timer view: the moon is not there.
    await tester.tapAt(game.moonScreen());
    await tester.pump(const Duration(milliseconds: 100));
    expect(game.night, nights[0]);

    await tester.dragFrom(const Offset(195, 600), const Offset(0, -500));
    for (var i = 0; i < 30 && game.camY < .99; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tapAt(game.moonScreen());
    await tester.pump(const Duration(milliseconds: 100));
    expect(game.night, nights[1]);
    // Going over: a mix at first, then the night itself (a frame here is
    // 1/20 s to the scene: it takes no bigger steps).
    expect(Pal.night, isNot(nights[1]));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(identical(Pal.night, nights[1]), isTrue);

    // Away from the moon: nothing.
    await tester.tapAt(const Offset(40, 120));
    await tester.pump(const Duration(milliseconds: 100));
    expect(game.night, nights[1]);
  });

  testWidgets('night shots', (tester) async {
    for (final n in nights) {
      Pal.night = n;
      var g = await make(0);
      g.camY = g.camYTarget = 1;
      step(g, 1);
      await shot(tester, 'night-${n.id}-1-trail', g);

      g = await make(300);
      g.camY = g.camYTarget = 1;
      step(g, 1);
      await shot(tester, 'night-${n.id}-2-lights', g);

      g.camY = g.camYTarget = .66;
      step(g, 1 / 60);
      await shot(tester, 'night-${n.id}-3-descent', g);

      g.camY = g.camYTarget = 0;
      step(g, 1 / 60);
      await shot(tester, 'night-${n.id}-4-timer', g);
    }
  });
}
