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

const lightKinds = <LightKind>[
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
    id: 'lantern',
    name: 'Hanging lantern',
    rarity: Rarity.common,
    weight: 15,
    color: Color(0xFFFFA64D),
    reach: .95,
    emitterY: -77,
    rays: 5,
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
    id: 'campfire',
    name: 'Campfire',
    rarity: Rarity.uncommon,
    weight: 5,
    color: Color(0xFFFF8A3D),
    reach: 1.25,
    emitterY: -8,
    flicker: 1,
  ),
  LightKind(
    id: 'candle',
    name: 'Candle in a jar',
    rarity: Rarity.uncommon,
    weight: 5,
    color: Color(0xFFFFD58A),
    reach: .7,
    emitterY: -21,
    flicker: .5,
  ),
  LightKind(
    id: 'fireflies',
    name: 'Swarm of fireflies',
    rarity: Rarity.uncommon,
    weight: 5,
    color: Color(0xFFD6F07A),
    reach: .85,
    emitterY: -26,
  ),
  LightKind(
    id: 'mushrooms',
    name: 'Glowing mushrooms',
    rarity: Rarity.uncommon,
    weight: 5,
    color: Color(0xFF56E6C8),
    reach: .8,
    emitterY: -14,
  ),
  LightKind(
    id: 'moss',
    name: 'Luminous moss',
    rarity: Rarity.uncommon,
    weight: 5,
    color: Color(0xFF86E3A6),
    reach: .75,
    emitterY: -11,
  ),
  LightKind(
    id: 'tent',
    name: 'Glowing tent',
    rarity: Rarity.rare,
    weight: 4,
    color: Color(0xFFFFB070),
    reach: 1.2,
    emitterY: -10,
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
    id: 'cabin',
    name: 'Cabin window',
    rarity: Rarity.extremelyRare,
    weight: 3,
    color: Color(0xFFFFD27A),
    reach: 1.35,
    emitterY: -16,
    rays: 7,
  ),
];

final lightKindById = {for (final k in lightKinds) k.id: k};
