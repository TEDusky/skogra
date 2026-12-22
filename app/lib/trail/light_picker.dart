import 'dart:math';

import '../scene/light_kinds.dart';

/// Picks the kind of a new light, by weight, with the rare rules from
/// docs/main/main-trail.md:
/// - after a rare or extremely rare light, the next 5–10 are common or uncommon only;
/// - the next rare after that is not the same kind as the last one.
class LightPicker {
  LightPicker({Random? random, this.cooldown = 0, this.lastRare})
    : random = random ?? Random();

  final Random random;

  /// How many more lights must be common or uncommon.
  int cooldown;
  String? lastRare;

  LightKind pick() {
    // "Not the same rare twice" needs a second rare to choose; with only one
    // (until the deer exists) it would block that one forever.
    final severalRares = lightKinds.where((k) => k.isRare).length > 1;
    final allowed = [
      for (final k in lightKinds)
        if (!k.isRare || (cooldown == 0 && (k.id != lastRare || !severalRares)))
          k,
    ];
    final total = allowed.fold<int>(0, (s, k) => s + k.weight);
    var roll = random.nextInt(total);
    var chosen = allowed.last;
    for (final k in allowed) {
      if (roll < k.weight) {
        chosen = k;
        break;
      }
      roll -= k.weight;
    }
    if (chosen.isRare) {
      lastRare = chosen.id;
      cooldown = 5 + random.nextInt(6);
    } else if (cooldown > 0) {
      cooldown--;
    }
    return chosen;
  }
}
