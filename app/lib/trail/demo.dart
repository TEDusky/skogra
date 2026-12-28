import 'dart:math';

import '../scene/light_kinds.dart';
import 'light_picker.dart';
import 'trail_layout.dart';

/// Fake receipts for the art test: a few lights a day, sometimes a gap.
class Demo {
  Demo._(this.entries, this.picker, this.lastDay);

  final List<TrailEntry> entries;
  final LightPicker picker;
  final int lastDay;

  static const tags = ['flat', 'work', 'garden'];

  /// Sample labels per tag, short and long, to test how the board fits text.
  static const labels = {
    'flat': [
      'Cleaned the kitchen',
      'Paid the bills',
      'Fixed the dripping tap',
      'Sorted the winter clothes and took two bags to the charity shop',
      'Hung the shelf',
    ],
    'work': [
      'Sprint planning',
      'Fixed the login bug',
      'Wrote the API docs for the export endpoint',
      'Reviewed 3 pull requests',
      'Drafted the pitch deck',
    ],
    'garden': [
      'Planted tomatoes',
      'Pruned the apple tree',
      'Built a compost bin',
      'Raked leaves',
      'Fixed the fence by the shed',
    ],
  };

  static String label(Random r, String tag) {
    final l = labels[tag]!;
    return l[r.nextInt(l.length)];
  }

  /// A short trail with one light of each kind, in the order of the light
  /// set, a day apart.
  static Demo eachKind() {
    final r = Random(3);
    final out = <TrailEntry>[
      for (var i = 0; i < lightKinds.length; i++)
        TrailEntry(
          id: 'kind-$i',
          day: i,
          kindId: lightKinds[i].id,
          tag: tags[i % tags.length],
          label: label(r, tags[i % tags.length]),
        ),
    ];
    return Demo._(out, LightPicker(random: Random(4)), lightKinds.length - 1);
  }

  static Demo make(int n, {int seed = 7}) {
    final r = Random(seed);
    final picker = LightPicker(random: Random(seed + 1));
    var day = 0;
    final out = <TrailEntry>[];
    for (var i = 0; i < n; i++) {
      if (i > 0 && r.nextDouble() < .45) {
        day += r.nextDouble() < .15 ? 2 + r.nextInt(10) : 1;
      }
      final tag = tags[r.nextInt(tags.length)];
      out.add(
        TrailEntry(
          id: 'demo-$seed-$i',
          day: day,
          kindId: picker.pick().id,
          tag: tag,
          label: label(r, tag),
        ),
      );
    }
    return Demo._(out, picker, day);
  }
}
