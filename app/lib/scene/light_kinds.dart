import 'dart:ui';

enum Rarity { extremelyCommon, common, uncommon, rare, extremelyRare }

/// One kind of light on the trail. See docs/main/main-trail.md.
class LightKind {
  const LightKind({
    required this.id,
    required this.name,
    required this.rarity,
    required this.weight,
    required this.color,
    required this.reach,
    required this.emitterY,
    this.flicker = 0,
    this.rays = 0,
  });

  final String id;
  final String name;
  final Rarity rarity;

  /// Out of 100.
  final int weight;
  final Color color;

  /// How far the light reaches, relative to the base radius.
  final double reach;

  /// Height of the glowing part above the ground, in object units (negative is up).
  final double emitterY;

  /// 0 = steady, 1 = fire.
  final double flicker;

  /// Soft rays around the emitter (0 = none).
  final int rays;

  bool get isRare => rarity == Rarity.rare || rarity == Rarity.extremelyRare;
}

/// The light set (direction A): the pilgrim's marks, things the wanderer made
/// or left on the way. All warm fire; the rarer, the more work.
const lightKinds = <LightKind>[
  LightKind(
    id: 'lantern',
    name: 'Lantern on a stake',
    rarity: Rarity.extremelyCommon,
    weight: 32,
    color: Color(0xFFFFB662),
    reach: 1.0,
    emitterY: -79,
    flicker: .3,
  ),
  LightKind(
    id: 'candle',
    name: 'Candle in a jar',
    rarity: Rarity.uncommon,
    weight: 8,
    color: Color(0xFFFFC877),
    reach: .8,
    emitterY: -34,
    flicker: .5,
  ),
  LightKind(
    id: 'hanging',
    name: 'Lantern on a branch',
    rarity: Rarity.extremelyCommon,
    weight: 29,
    color: Color(0xFFFFAD5A),
    reach: 1.05,
    emitterY: -83,
    flicker: .3,
  ),
  LightKind(
    id: 'tent',
    name: 'Tent lit from inside',
    rarity: Rarity.rare,
    weight: 5,
    color: Color(0xFFFFB070),
    reach: 1.2,
    emitterY: -22,
    flicker: .2,
  ),
  LightKind(
    id: 'cairn',
    name: 'Lantern on a cairn',
    rarity: Rarity.common,
    weight: 12,
    color: Color(0xFFFFB866),
    reach: .95,
    emitterY: -40,
    flicker: .3,
  ),
  LightKind(
    id: 'campfire',
    name: 'Campfire',
    rarity: Rarity.uncommon,
    weight: 8,
    color: Color(0xFFFFA055),
    reach: 1.15,
    emitterY: -14,
    flicker: .8,
  ),
  LightKind(
    id: 'ice',
    name: 'Ice lanterns',
    rarity: Rarity.rare,
    weight: 4,
    color: Color(0xFFFFD49A),
    reach: 1.0,
    emitterY: -15,
    flicker: .25,
  ),
  LightKind(
    id: 'jar',
    name: 'Jar of fireflies',
    rarity: Rarity.extremelyRare,
    weight: 2,
    color: Color(0xFFCFEA78),
    reach: .95,
    emitterY: -14,
    flicker: .1,
  ),
];

/// Earlier sets, no longer picked for new lights: kept so lights placed with
/// them still draw. The rest of the first set, and direction B (the forest
/// wakes up).
const legacyLightKinds = <LightKind>[
  LightKind(
    id: 'lamp',
    name: 'Trail lamp',
    rarity: Rarity.extremelyCommon,
    weight: 30,
    color: Color(0xFFFFC46B),
    reach: 1.0,
    emitterY: -57,
    rays: 6,
  ),
  LightKind(
    id: 'torch',
    name: 'Torch',
    rarity: Rarity.common,
    weight: 15,
    color: Color(0xFFFF8A3A),
    reach: 1.0,
    emitterY: -47,
    flicker: 1,
  ),
  LightKind(
    id: 'shrine',
    name: 'Shrine candles',
    rarity: Rarity.rare,
    weight: 4,
    color: Color(0xFFFFCF6A),
    reach: 1.05,
    emitterY: -22,
    rays: 4,
  ),
  LightKind(
    id: 'stone',
    name: 'Enchanted stone',
    rarity: Rarity.rare,
    weight: 4,
    color: Color(0xFF7FB4FF),
    reach: 1.0,
    emitterY: -26,
    rays: 4,
  ),
  LightKind(
    id: 'fireflies',
    name: 'Fireflies',
    rarity: Rarity.extremelyCommon,
    weight: 30,
    color: Color(0xFFE2F07E),
    reach: 1.05,
    emitterY: -42,
  ),
  LightKind(
    id: 'mushrooms',
    name: 'Glowing mushrooms',
    rarity: Rarity.common,
    weight: 20,
    color: Color(0xFF8CF0AE),
    reach: .9,
    emitterY: -20,
  ),
  LightKind(
    id: 'moss',
    name: 'Luminous moss',
    rarity: Rarity.common,
    weight: 20,
    color: Color(0xFFB4EC7C),
    reach: .85,
    emitterY: -14,
  ),
  LightKind(
    id: 'flowers',
    name: 'Glowing bellflowers',
    rarity: Rarity.uncommon,
    weight: 12,
    color: Color(0xFFEDF2B4),
    reach: .9,
    emitterY: -24,
  ),
  LightKind(
    id: 'wisp',
    name:
        'Will-o'
        '-the-wisp',
    rarity: Rarity.uncommon,
    weight: 10,
    color: Color(0xFFBDF5D8),
    reach: 1.0,
    emitterY: -52,
    flicker: .25,
  ),
  LightKind(
    id: 'hollow',
    name: 'Hollow tree',
    rarity: Rarity.rare,
    weight: 8,
    color: Color(0xFFD6F08C),
    reach: 1.25,
    emitterY: -20,
    rays: 5,
  ),
];

final lightKindById = {
  for (final k in [...lightKinds, ...legacyLightKinds]) k.id: k,
};
