import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/light_kinds.dart';
import 'package:skogsra/trail/light_picker.dart';
import 'package:skogsra/trail/trail_layout.dart';

void main() {
  test('weights add up to 100', () {
    expect(lightKinds.fold<int>(0, (s, k) => s + k.weight), 100);
  });

  test('rare rules hold over many picks', () {
    final p = LightPicker(random: Random(1));
    var sinceRare = 1 << 30;
    String? last;
    var rares = 0;
    for (var i = 0; i < 20000; i++) {
      final k = p.pick();
      if (k.isRare) {
        expect(
          sinceRare,
          greaterThanOrEqualTo(5),
          reason: 'at least 5 between rares',
        );
        if (lightKinds.where((k) => k.isRare).length > 1) {
          expect(k.id, isNot(last), reason: 'no same rare twice in a row');
        }
        last = k.id;
        sinceRare = 0;
        rares++;
      } else {
        sinceRare++;
      }
    }
    expect(rares, greaterThan(500));
  });

  test('positions: spacing, day gaps, cap, stable jitter', () {
    final l = TrailLayout(spacing: 100, startX: 0);
    TrailEntry e(String id, int day) =>
        TrailEntry(id: id, day: day, kindId: 'lamp');
    final xs = l.positions([
      e('a', 0),
      e('b', 0),
      e('c', 1),
      e('d', 3),
      e('e', 40),
    ]);
    final again = l.positions([
      e('a', 0),
      e('b', 0),
      e('c', 1),
      e('d', 3),
      e('e', 40),
    ]);
    expect(xs, again);
    double gap(int i) => xs[i] - xs[i - 1];
    // Same day and next day: 1 × spacing (± 2 × 20 % jitter).
    expect(gap(1), closeTo(100, 40));
    expect(gap(2), closeTo(100, 40));
    // One empty day: 1.5 × spacing.
    expect(gap(3), closeTo(150, 40));
    // A month away: capped at 3 × spacing.
    expect(gap(4), closeTo(300, 40));
  });
}
