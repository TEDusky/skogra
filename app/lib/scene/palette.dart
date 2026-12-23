import 'dart:ui';

/// Every colour of the scene lives here. Nothing else names a colour.
///
/// Direction (see art/reference): Alto's Adventure at night. A dark indigo
/// world with a dusky violet horizon (not teal: that read cold, not dark); layers lighter and closer to the sky the further back they are.
/// Lights are warm against it. Light is added to surfaces in its reach,
/// tinted by what the surface is made of (albedo).
class Pal {
  Pal._();

  // Sky: top, middle, horizon. Idle is twilight; running falls to night.
  static const skyIdle = [
    Color(0xFF0E1528),
    Color(0xFF1B2642),
    Color(0xFF4F4A68),
  ];
  static const skyRun = [
    Color(0xFF060912),
    Color(0xFF0C1222),
    Color(0xFF221F3C),
  ];

  /// What the woods darken towards, nearest layer first.
  static const deep = Color(0xFF07090F);

  static const char = Color(0xFF030509);
  static const eyes = Color(0xFFFFF1C4);

  static const ui = Color(0xFFF4F1E8);
  static const uiDim = Color(0xFFBDBBCB);
  static const hold = Color(0xFFFFC46B);
  static const star = Color(0xFFFFF8EA);
  static const snow = Color(0xFFE9E6EE);

  /// Glow around the clock, the moon of this sky.
  static const halo = Color(0xFFD6D0E6);

  /// Moonlight: cold, a little blue, against the warm lights on the trail.
  static const moon = Color(0xFF9FB6E6);

  /// Ink of the light objects themselves (post, lantern frame, cabin walls).
  static const objectInk = Color(0xFF06080E);
}

Color mixColor(Color a, Color b, double t) => Color.lerp(a, b, t)!;

List<Color> skyAt(double runT) => [
  for (var i = 0; i < 3; i++) mixColor(Pal.skyIdle[i], Pal.skyRun[i], runT),
];
