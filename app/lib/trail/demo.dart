import 'dart:math';

import 'light_picker.dart';
import 'trail_layout.dart';

/// Fake receipts for the art test: a few lights a day, sometimes a gap.
class Demo {
  Demo._(this.entries, this.picker, this.lastDay);

  final List<TrailEntry> entries;
  final LightPicker picker;
  final int lastDay;

  static const tags = ['flat', 'work', 'garden'];

  static Demo make(int n, {int seed = 7}) {
    final r = Random(seed);
    final picker = LightPicker(random: Random(seed + 1));
    var day = 0;
    final out = <TrailEntry>[];
    for (var i = 0; i < n; i++) {
      if (i > 0 && r.nextDouble() < .45) {
        day += r.nextDouble() < .15 ? 2 + r.nextInt(10) : 1;
      }
      out.add(
        TrailEntry(
          id: 'demo-$seed-$i',
          day: day,
          kindId: picker.pick().id,
          tag: tags[r.nextInt(tags.length)],
        ),
      );
    }
    return Demo._(out, picker, day);
  }
}
