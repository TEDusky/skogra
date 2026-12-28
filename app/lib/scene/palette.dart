import 'dart:ui';

/// Every colour of the scene lives here. Nothing else names a colour.
///
/// Direction (see art/reference): Alto's Adventure at night. A dark world
/// under a dusky horizon; layers lighter and closer to the sky the further
/// back they are. Lights are warm against it. Light is added to surfaces in
/// its reach, tinted by what the surface is made of (albedo).
///
/// The night changes ([Night], [nights]); what does not change with it (the
/// wanderer, the lights, the text) is fixed here.
class Pal {
  Pal._();

  /// The night as drawn now. While one night turns into another, a mix of
  /// the two.
  static Night night = nights.first;

  // Sky: top, middle, horizon. Idle is twilight; running falls to night.
  static List<Color> get skyIdle => night.skyIdle;
  static List<Color> get skyRun => night.skyRun;

  /// What the woods darken towards, nearest layer first.
  static Color get deep => night.deep;

  static const char = Color(0xFF030509);
  static const eyes = Color(0xFFFFF1C4);

  static const ui = Color(0xFFF4F1E8);
  static const uiDim = Color(0xFFBDBBCB);
  static const hold = Color(0xFFFFC46B);
  static Color get star => night.star;
  static Color get snow => night.snow;

  /// Glow around the clock, the moon of this sky.
  static Color get halo => night.halo;

  /// Moonlight: cold, against the warm lights on the trail.
  static Color get moon => night.moon;

  /// The moon itself: the brightest thing in the sky, with darker seas.
  static Color get moonDisc => night.moonDisc;
  static Color get moonSea => night.moonSea;

  /// A window far off on a hill: warm, but small and low beside the lights.
  static const window = Color(0xFFFFB45E);

  /// Ink of the light objects themselves (post, lantern frame, cabin walls).
  static const objectInk = Color(0xFF06080E);
}

/// One night: the sky, the moon and its light, where the moon hangs. The
/// woods, the fog and the clouds are mixed from the sky's horizon, so the
/// sky decides most of how a night looks. Always night: the lights stay
/// the warmest thing there is, the moon the coldest.
class Night {
  const Night({
    required this.id,
    required this.name,
    required this.skyIdle,
    required this.skyRun,
    required this.deep,
    required this.halo,
    required this.moon,
    required this.moonDisc,
    required this.moonSea,
    required this.snow,
    required this.star,
    required this.moonAt,
    required this.moonR,
  });

  final String id, name;
  final List<Color> skyIdle, skyRun;
  final Color deep, halo, moon, moonDisc, moonSea, snow, star;

  /// Where the moon hangs over the trail, in fractions of the screen. Always
  /// on the right: the mountains' lit flanks face it.
  final Offset moonAt;

  /// Its radius, in fractions of the screen width.
  final double moonR;

  static Night lerp(Night a, Night b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    List<Color> list(List<Color> x, List<Color> y) => [
      for (var i = 0; i < x.length; i++) mixColor(x[i], y[i], t),
    ];
    return Night(
      id: b.id,
      name: b.name,
      skyIdle: list(a.skyIdle, b.skyIdle),
      skyRun: list(a.skyRun, b.skyRun),
      deep: mixColor(a.deep, b.deep, t),
      halo: mixColor(a.halo, b.halo, t),
      moon: mixColor(a.moon, b.moon, t),
      moonDisc: mixColor(a.moonDisc, b.moonDisc, t),
      moonSea: mixColor(a.moonSea, b.moonSea, t),
      snow: mixColor(a.snow, b.snow, t),
      star: mixColor(a.star, b.star, t),
      moonAt: Offset.lerp(a.moonAt, b.moonAt, t)!,
      moonR: a.moonR + (b.moonR - a.moonR) * t,
    );
  }
}

/// The nights, in the order they come round: one a day.
const nights = <Night>[
  // Dark indigo under a dusky violet horizon: the first one.
  Night(
    id: 'indigo',
    name: 'Indigo',
    skyIdle: [Color(0xFF0E1528), Color(0xFF1B2642), Color(0xFF4F4A68)],
    skyRun: [Color(0xFF060912), Color(0xFF0C1222), Color(0xFF221F3C)],
    deep: Color(0xFF07090F),
    halo: Color(0xFFD6D0E6),
    moon: Color(0xFF9FB6E6),
    moonDisc: Color(0xFFE7EAF3),
    moonSea: Color(0xFFD3D9E8),
    snow: Color(0xFFE9E6EE),
    star: Color(0xFFFFF8EA),
    moonAt: Offset(.72, .15),
    moonR: .082,
  ),
  // Deep sea-blue, a cold petrol horizon; a small moon high up.
  Night(
    id: 'fjord',
    name: 'Fjord',
    skyIdle: [Color(0xFF07131D), Color(0xFF0F2536), Color(0xFF2F5160)],
    skyRun: [Color(0xFF03090F), Color(0xFF08141F), Color(0xFF173039)],
    deep: Color(0xFF04090C),
    halo: Color(0xFFCFE3E8),
    moon: Color(0xFF94CCDD),
    moonDisc: Color(0xFFE5F0F2),
    moonSea: Color(0xFFCCDDE2),
    snow: Color(0xFFE2EEF0),
    star: Color(0xFFF2FAFF),
    moonAt: Offset(.8, .09),
    moonR: .062,
  ),
  // Plum, a heather-rose horizon; a big moon low over the hills.
  Night(
    id: 'heather',
    name: 'Heather',
    skyIdle: [Color(0xFF140E22), Color(0xFF2A1B3A), Color(0xFF684662)],
    skyRun: [Color(0xFF09060F), Color(0xFF140D1F), Color(0xFF2E1D36)],
    deep: Color(0xFF0A070D),
    halo: Color(0xFFE6D4E4),
    moon: Color(0xFFBFB2E8),
    moonDisc: Color(0xFFF1EAF3),
    moonSea: Color(0xFFE0D3E7),
    snow: Color(0xFFF0E6EF),
    star: Color(0xFFFFF3EE),
    moonAt: Offset(.66, .2),
    moonR: .1,
  ),
  // A clear frost: steel blue, the horizon pale with cold.
  Night(
    id: 'frost',
    name: 'Frost',
    skyIdle: [Color(0xFF0A1426), Color(0xFF162B48), Color(0xFF4A6787)],
    skyRun: [Color(0xFF050A14), Color(0xFF0A1628), Color(0xFF1E3452)],
    deep: Color(0xFF060A12),
    halo: Color(0xFFD8E4F4),
    moon: Color(0xFFA8C8F0),
    moonDisc: Color(0xFFEEF3FA),
    moonSea: Color(0xFFD7E1F0),
    snow: Color(0xFFF0F4FA),
    star: Color(0xFFFFFFFF),
    moonAt: Offset(.78, .13),
    moonR: .074,
  ),
  // The last of the dusk: navy above, a dim ember low along the hills.
  Night(
    id: 'ember',
    name: 'Ember',
    skyIdle: [Color(0xFF0C1226), Color(0xFF222540), Color(0xFF7A5046)],
    skyRun: [Color(0xFF060910), Color(0xFF0F111F), Color(0xFF37242C)],
    deep: Color(0xFF0A0809),
    halo: Color(0xFFE8D9D2),
    moon: Color(0xFFB6C0E2),
    moonDisc: Color(0xFFF2EEEA),
    moonSea: Color(0xFFE1D9D3),
    snow: Color(0xFFEFE7E3),
    star: Color(0xFFFFF4E4),
    moonAt: Offset(.7, .17),
    moonR: .09,
  ),
];

Color mixColor(Color a, Color b, double t) => Color.lerp(a, b, t)!;

List<Color> skyAt(double runT) => [
  for (var i = 0; i < 3; i++) mixColor(Pal.skyIdle[i], Pal.skyRun[i], runT),
];
