import 'dart:math';
import 'dart:ui';

import 'palette.dart';

/// The pilgrim's marks (direction A): things the wanderer made or left on
/// the way. One family of materials (wood, iron, stone, glass, canvas) and
/// one light: warm fire. Rarer marks took more work.
///
/// Drawn like the rest: ink silhouettes, only the fire glows. Local units are
/// the object units of the scene: ground at y = 0, up is negative, the light
/// itself at x = 0. The character is ~58 of these units tall; every mark is
/// sized against it (a lantern post a head taller, a tent about as tall).
class PilgrimArt {
  PilgrimArt._();

  /// The kinds drawn here.
  static const ids = {
    'lantern',
    'candle',
    'hanging',
    'tent',
    'cairn',
    'campfire',
    'ice',
    'jar',
  };

  /// How much taller the lantern post and the lantern tree are drawn than
  /// their base shapes, and how big their lanterns are.
  static const _postK = 1.3;
  static const _lanternK = 1.3;

  /// The tent, a little taller than wide.
  static const _tentK = (1.08, 1.2);

  static final _ink = Paint()..color = Pal.objectInk;
  static final _line = Paint()
    ..color = Pal.objectInk
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final _emis = Paint();
  static final _emisLine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final _halo = Paint()..blendMode = BlendMode.plus;
  static final _fabric = Paint();

  static Path _poly(List<double> xy) {
    final p = Path()..moveTo(xy[0], xy[1]);
    for (var i = 2; i < xy.length; i += 2) {
      p.lineTo(xy[i], xy[i + 1]);
    }
    return p..close();
  }

  static void _stroke(Canvas c, double w, List<double> xy) {
    _line.strokeWidth = w;
    final p = Path()..moveTo(xy[0], xy[1]);
    for (var i = 2; i < xy.length; i += 2) {
      p.lineTo(xy[i], xy[i + 1]);
    }
    c.drawPath(p, _line);
  }

  /// A tapering branch or stick from [a] to [b], [wa] thick at [a], [wb] at [b].
  static void _limb(Canvas c, Offset a, Offset b, double wa, double wb) {
    final d = b - a;
    final n = Offset(-d.dy, d.dx) / max(d.distance, 1e-6);
    c.drawPath(
      Path()
        ..moveTo(a.dx + n.dx * wa / 2, a.dy + n.dy * wa / 2)
        ..lineTo(b.dx + n.dx * wb / 2, b.dy + n.dy * wb / 2)
        ..lineTo(b.dx - n.dx * wb / 2, b.dy - n.dy * wb / 2)
        ..lineTo(a.dx - n.dx * wa / 2, a.dy - n.dy * wa / 2)
        ..close(),
      _ink,
    );
  }

  /// A soft additive halo, so a small light reads as light, not as paint.
  static void _glow(Canvas c, Offset p, double r, Color col, double a) {
    if (a <= 0) return;
    _halo.shader = Gradient.radial(p, r, [
      col.withValues(alpha: a.clamp(0, 1)),
      col.withValues(alpha: 0),
    ]);
    c.drawCircle(p, r, _halo);
  }

  /// A flame tongue from (x, y) up [h], [w] wide, swaying with [s].
  static Path _flame(double x, double y, double w, double h, double s) => Path()
    ..moveTo(x - w / 2, y)
    ..cubicTo(
      x - w * .7,
      y - h * .35,
      x - w * .2 + s,
      y - h * .65,
      x + s * 1.4,
      y - h,
    )
    ..cubicTo(
      x + w * .25 + s,
      y - h * .6,
      x + w * .75,
      y - h * .35,
      x + w / 2,
      y,
    )
    ..close();

  /// Blades of grass at the foot of a thing, so it stands in the ground.
  static void _tuft(Canvas c, double x, double h, int seed) {
    final r = Random(seed);
    final p = Path();
    for (var i = 0; i < 5; i++) {
      final bx = x + (r.nextDouble() - .5) * 6;
      final lean = (r.nextDouble() - .5) * h * .8;
      final bh = h * (.5 + r.nextDouble() * .5);
      p
        ..moveTo(bx - .8, 1)
        ..quadraticBezierTo(bx + lean * .3, -bh * .6, bx + lean, -bh)
        ..quadraticBezierTo(bx + lean * .3 + .6, -bh * .5, bx + .8, 1)
        ..close();
    }
    c.drawPath(p, _ink);
  }

  /// A hurricane lantern hanging from its ring at (0, 0); about 22 units
  /// tall, the flame ~13 below the ring.
  static void _lantern(Canvas c, Color emis, double a, double f, Color hot) {
    // Ring and wire bail.
    _line.strokeWidth = 1.2;
    c.drawCircle(const Offset(0, 1.6), 1.6, _line);
    c.drawPath(
      Path()
        ..moveTo(-5.6, 9)
        ..quadraticBezierTo(-6, 3, 0, 3)
        ..quadraticBezierTo(6, 3, 5.6, 9),
      _line,
    );
    // Glass globe: wider in the middle.
    final globe = Path()
      ..moveTo(-3.4, 7.4)
      ..cubicTo(-6.4, 10, -6.4, 16.5, -3.8, 19)
      ..lineTo(3.8, 19)
      ..cubicTo(6.4, 16.5, 6.4, 10, 3.4, 7.4)
      ..close();
    _emis.color = emis.withValues(alpha: (.62 * a).clamp(0, 1));
    c.drawPath(globe, _emis);
    _emis.color = hot.withValues(alpha: a.clamp(0, 1));
    c.drawPath(_flame(0, 15.6, 2.4, 5.6 * f, 0), _emis);
    // One band round the middle of the glass.
    _stroke(c, 1.2, [-5.4, 13, 5.4, 13]);
    // Cap with a vent, and the fuel tank under the glass.
    c.drawPath(_poly([-1.6, 4.4, 1.6, 4.4, 2, 5.6, -2, 5.6]), _ink);
    c.drawPath(_poly([-2.4, 5.4, 2.4, 5.4, 4.6, 7.8, -4.6, 7.8]), _ink);
    c.drawPath(
      Path()
        ..moveTo(-4.6, 18.6)
        ..lineTo(4.6, 18.6)
        ..quadraticBezierTo(5.8, 20, 5, 22)
        ..lineTo(-5, 22)
        ..quadraticBezierTo(-5.8, 20, -4.6, 18.6)
        ..close(),
      _ink,
    );
  }

  /// [emis] is the glowing colour, [a] its strength (0 while unlit, 1 lit).
  /// [hot] is the flame core (the emissive colour itself when filtered out).
  static void draw(
    Canvas c,
    String id,
    double t,
    Color emis,
    double a,
    Color Function(Color) hot,
  ) {
    final f = 1 + .12 * sin(t * 13) + .08 * sin(t * 7.3);
    final sway = sin(t * 5.1) * .9 + sin(t * 8.7) * .5;
    final core = hot(const Color(0xFFFFF0C8));

    switch (id) {
      case 'lantern':
        // A split stake driven into the ground, a crossarm lashed on with a
        // brace, the lantern on a hook. Nearly twice the wanderer.
        c.save();
        c.scale(_postK);
        c.drawPath(
          _poly([
            -14, 1, -8.4, 1, -9, -18, -9.4, -46, -9.8, -78, -10.6, -83, //
            -11.6, -80.5, -12.6, -84, -13, -78, -12.9, -46, -13.4, -18,
          ]),
          _ink,
        );
        _limb(c, const Offset(-12, -75.5), const Offset(7, -77.5), 3.2, 2.4);
        _limb(c, const Offset(-10, -63), const Offset(-1.5, -76), 1.8, 1.5);
        // Rope lashing where the arm meets the stake.
        _line.strokeWidth = .8;
        for (var i = 0; i < 3; i++) {
          final y = -78.8 + i * 1.8;
          c.drawLine(Offset(-14, y), Offset(-8.2, y + 1.8), _line);
        }
        _stroke(c, .9, [3.5, -77, 3.5, -74]);
        c.restore();
        _tuft(c, -14, 8, 3);
        c.save();
        c.translate(3.5 * _postK, -74 * _postK);
        c.rotate(sin(t * 1.3) * .05);
        c.translate(-3.5 * _postK, 0);
        c.scale(_lanternK);
        _lantern(c, emis, a, f, core);
        c.restore();
        _glow(c, Offset(0, -74 * _postK + 13 * _lanternK), 24, emis, .3 * a);

      case 'candle':
        // A cut stump with roots, a jar on it with a candle burning inside.
        c.drawPath(
          _poly([
            -21, 1, -15, -.5, -12.5, -5, -12.8, -20, -11, -23.5, -6, -22.5, //
            -1, -23.8, 4, -22.6, 8, -23.6, 11.5, -22.4, 12.6, -18, //
            12.4, -5, 15, -.6, 22, 1,
          ]),
          _ink,
        );
        // A torn sliver of the trunk at the back.
        c.drawPath(
          _poly([7, -23, 8.6, -32, 9.6, -29, 10.6, -31, 12, -22]),
          _ink,
        );
        _tuft(c, 16, 6, 5);
        // Jar: faint glass, rim and lid band, wire handle.
        final jar = RRect.fromRectAndRadius(
          const Rect.fromLTWH(-6.5, -40, 13, 16.5),
          const Radius.circular(3.4),
        );
        _emis.color = emis.withValues(alpha: (.2 * a).clamp(0, 1));
        c.drawRRect(jar, _emis);
        _emisLine
          ..strokeWidth = .9
          ..color = emis.withValues(alpha: (.55 * a).clamp(0, 1));
        c.drawRRect(jar, _emisLine);
        c.drawRect(const Rect.fromLTWH(-5.8, -42.4, 11.6, 2.8), _ink);
        _stroke(c, .8, [-5.4, -41.6, -2, -46.5, 2, -46.5, 5.4, -41.6]);
        // Candle, a drip of wax, the flame.
        _emis.color = emis.withValues(alpha: (.85 * a).clamp(0, 1));
        c.drawRect(const Rect.fromLTWH(-2.2, -32.5, 4.4, 9), _emis);
        c.drawRect(const Rect.fromLTWH(1.4, -31, 1.2, 3.4), _emis);
        _emis.color = core.withValues(alpha: a.clamp(0, 1));
        c.drawPath(_flame(0, -32.8, 2.6, 5.8 * f, sway * .25), _emis);
        _glow(c, const Offset(0, -34), 20, emis, .38 * a);

      case 'hanging':
        // A dead tree, one long arm reaching over the path, the lantern on a
        // rope from its end.
        // Trunk: a slow bend, thick at the root, thin where it broke.
        c.save();
        c.scale(_postK);
        final trunk = <double>[];
        const tn = 14;
        double tx(double y) => -30 + 3 * sin(-y / 45);
        double tw(double y) => 9.5 - 6.6 * (-y / 112);
        for (var i = 0; i <= tn; i++) {
          final y = -i / tn * 112;
          trunk.addAll([tx(y) + tw(y) / 2, y]);
        }
        trunk.addAll([-25.6, -117, -27.4, -113.5, -28.6, -119.5]);
        for (var i = tn; i >= 0; i--) {
          final y = -i / tn * 112;
          trunk.addAll([tx(y) - tw(y) / 2, y]);
        }
        c.drawPath(_poly(trunk), _ink);
        c.drawPath(_poly([-41, 1, -33, -4, -30, 1]), _ink);
        _limb(c, const Offset(-29, -90), const Offset(-12, -100), 3.6, 2.6);
        _limb(c, const Offset(-12.6, -99.8), const Offset(4, -98), 2.7, 1.5);
        _limb(c, const Offset(-20, -95.5), const Offset(-16, -108), 1.6, .8);
        _limb(c, const Offset(-28.8, -62), const Offset(-40, -70), 2.2, 1);
        _limb(c, const Offset(-29, -80), const Offset(-35, -84), 1.4, .7);
        c.restore();
        _tuft(c, -39, 9, 9);
        // The rope from the end of the arm down to about head height and a
        // half, then the lantern.
        const hook = -98 * _postK;
        const rope = 27.0;
        final swing = sin(t * 1.1) * .05;
        c.save();
        c.translate(1.2 * _postK, hook);
        c.rotate(swing);
        _stroke(c, .6, [0, 0, -1.2 * _postK, rope]);
        c.translate(-1.2 * _postK, rope);
        c.scale(_lanternK);
        _lantern(c, emis, a, f, core);
        c.restore();
        _glow(
          c,
          const Offset(0, hook + rope + 13 * _lanternK),
          24,
          emis,
          .3 * a,
        );

      case 'tent':
        // A ridge tent, lit from inside through the canvas, the door tied open.
        c.save();
        c.scale(_tentK.$1, _tentK.$2);
        _line.strokeWidth = .55;
        c.drawLine(const Offset(0, -61), const Offset(-64, 0), _line);
        c.drawLine(const Offset(0, -61), const Offset(64, 0), _line);
        _stroke(c, 1.3, [-64, 1, -65.5, -3]);
        _stroke(c, 1.3, [64, 1, 65.5, -3]);
        final body = Path()
          ..moveTo(0, -60)
          ..quadraticBezierTo(-21, -27, -45, 0)
          ..lineTo(45, 0)
          ..quadraticBezierTo(21, -27, 0, -60)
          ..close();
        c.drawPath(body, _ink);
        _fabric.shader =
            Gradient.linear(const Offset(0, -60), const Offset(0, 0), [
              emis.withValues(alpha: (.1 * a).clamp(0, 1)),
              emis.withValues(alpha: (.42 * a).clamp(0, 1)),
            ]);
        c.drawPath(body, _fabric);
        // Seams where the panels meet.
        _stroke(c, .7, [0, -60, -16, 0]);
        _stroke(c, .7, [0, -60, 16, 0]);
        // The door: bright inside, flaps tied back to either side.
        _emis.color = emis.withValues(alpha: (.95 * a).clamp(0, 1));
        c.drawPath(_poly([0, -47, 11, 0, -11, 0]), _emis);
        _emis.color = core.withValues(alpha: (.85 * a).clamp(0, 1));
        c.drawPath(_poly([0, -30, 6, 0, -6, 0]), _emis);
        c.drawPath(
          Path()
            ..moveTo(0, -47)
            ..quadraticBezierTo(-6, -24, -11, 0)
            ..lineTo(-18, 0)
            ..quadraticBezierTo(-12, -14, -9, -22)
            ..quadraticBezierTo(-4, -38, 0, -47)
            ..close(),
          _ink,
        );
        c.drawPath(
          Path()
            ..moveTo(0, -47)
            ..quadraticBezierTo(6, -24, 11, 0)
            ..lineTo(17, 0)
            ..quadraticBezierTo(11, -14, 8.6, -22)
            ..quadraticBezierTo(4, -38, 0, -47)
            ..close(),
          _ink,
        );
        _stroke(c, 1, [-12.6, -19, -8, -23]);
        _stroke(c, 1, [12.2, -19, 7.8, -23]);
        // Pole tip and the edges, heavier than the canvas.
        _stroke(c, 1.6, [0, -60, 0, -64.5]);
        _line.strokeWidth = 2;
        c.drawPath(
          Path()
            ..moveTo(-45, 0)
            ..quadraticBezierTo(-21, -27, 0, -60)
            ..quadraticBezierTo(21, -27, 45, 0),
          _line,
        );
        _glow(c, const Offset(0, -18), 38, emis, .28 * a);
        c.restore();

      case 'cairn':
        // A cairn, the stack hikers leave to mark the way: flat slabs, not
        // in order of size, each set a little off the one under it; a
        // lantern stood on the top one. About as tall as the wanderer.
        var by = 0.0;
        for (var i = 0; i < _cairn.length; i++) {
          final (cx, w, h, k) = _cairn[i];
          // The lantern lights the top of each stone, the near ones most.
          _litStone(
            c,
            _stone(cx, by, w, h, k),
            emis,
            a * (.22 + .5 * i / (_cairn.length - 1)),
          );
          by -= h - .9;
        }
        // One fallen off at the foot, and a pebble.
        c.drawPath(_stone(-24, 0, 11, 6, .7), _ink);
        c.drawPath(_stone(22.5, 0, 7, 3.6, -.4), _ink);
        _tuft(c, -17, 7, 21);
        _tuft(c, 17, 6, 22);
        c.save();
        c.translate(1.2, _cairnTop - 22 * _cairnLanternK + .6);
        c.scale(_cairnLanternK);
        _lantern(c, emis, a, f, core);
        c.restore();
        // The lantern light lies on the top stones.
        _glow(c, const Offset(1.2, _cairnTop - 6), 28, emis, .3 * a);

      case 'campfire':
        _campfire(c, t, emis, a, core);

      case 'ice':
        _iceLanterns(c, t, emis, a, f, core);

      case 'jar':
        _fireflyJar(c, t, emis, a, core);
    }
  }

  /// The cairn's slabs, bottom up: (centre x, width, height, tilt).
  /// Their cut corners leave a notch at every joint, so even as one
  /// silhouette it reads as a stack.
  static const _cairn = <(double, double, double, double)>[
    (-1, 38, 10, .8),
    (2, 31, 8.5, -1),
    (-1.5, 33, 7.5, .9),
    (2, 26, 8, -.7),
    (-1, 25, 6.5, .6),
    (1, 18, 6, -.4),
    (0, 13.5, 4.5, .3),
  ];

  /// Where the top slab ends: the heights above, less the overlaps.
  static const _cairnTop = -(10 + 8.5 + 7.5 + 8 + 6.5 + 6 + 4.5 - 6 * .9);
  static const _cairnLanternK = 1.02;

  /// A stone in ink, the top of it lit: [a] how much light falls on it.
  static void _litStone(Canvas c, Path stone, Color emis, double a) {
    c.drawPath(stone, _ink);
    if (a <= .01) return;
    _emis.color = emis.withValues(alpha: a.clamp(0, 1));
    c.drawPath(
      Path.combine(
        PathOperation.difference,
        stone,
        stone.shift(const Offset(0, 1.3)),
      ),
      _emis,
    );
  }

  /// A flat stone around [cx], standing on y = [bottom]: [w] wide, [h] tall,
  /// steep sides, corners cut at different angles, its top tilted by [k].
  /// Undercut more than the top: a stone rests on a narrow foot, so stacked
  /// ones show a notch at every joint.
  static Path _stone(double cx, double bottom, double w, double h, double k) {
    final l = cx - w / 2, r = cx + w / 2, by = bottom + .4, t = bottom - h;
    return _poly([
      l + h * .55, by, //
      r - h * .6, by,
      r, bottom - h * .42 + k * .4,
      r, t + h * .32 + k,
      r - h * .5, t + k * .8,
      cx + w * .08, t - h * .06 + k * .2,
      l + h * .55, t - k * .5,
      l, t + h * .36 - k * .5,
      l, bottom - h * .45 - k * .4,
    ]);
  }

  /// A campfire burned down a while: a low bank of stones round it, split
  /// logs fallen in across each other, tongues of flame of different heights
  /// rising from behind the stones, embers drifting up. A log to sit on.
  static void _campfire(Canvas c, double t, Color emis, double a, Color core) {
    // The log to sit on, to the left, lying along the path: a long dark
    // shape, its sawn end towards the fire.
    c.drawPath(
      _poly([
        -52, .5, -52.4, -4.6, -51, -6.4, -47, -7, -36.5, -6.6, //
        -34.6, -5.8, -33.8, -3.2, -34.4, .5,
      ]),
      _ink,
    );
    _tuft(c, -53, 6, 31);

    // Flames, outer to inner: deep orange at the edges, the colour of the
    // light in the middle, nearly white low down. Each tongue its own
    // flicker.
    double fl(int i) =>
        1 + .16 * sin(t * (10 + i * 1.7) + i * 2.1) + .1 * sin(t * 6.1 + i);
    double sw(int i) => sin(t * (3.7 + i * .6) + i * 1.3) * 1.4;
    void tongues(Color col, double al, List<(int, double, double, double)> ts) {
      _emis.color = col.withValues(alpha: (al * a).clamp(0, 1));
      for (final (i, x, wd, ht) in ts) {
        c.drawPath(_flame(x, -4, wd, ht * fl(i), sw(i)), _emis);
      }
    }

    final deep = Color.lerp(emis, const Color(0xFFFF5A1E), .5)!;
    tongues(deep, .8, const [
      (0, -1.0, 17.0, 36.0),
      (1, -10.0, 10.0, 21.0),
      (2, 8.5, 12.0, 27.0),
      (3, 15.0, 6.0, 13.0),
    ]);

    // Split logs fallen in across each other, their ends sticking out of the
    // fire; not a neat teepee.
    _limb(c, const Offset(-23, -5), const Offset(7, -18), 4.4, 2.8);
    _limb(c, const Offset(22, -4), const Offset(-6, -20), 4.2, 2.6);
    _limb(c, const Offset(-13, -7.5), const Offset(15, -11), 3.4, 2.8);

    tongues(emis, .9, const [(4, -3.5, 10.0, 22.0), (5, 5.0, 9.0, 16.0)]);
    tongues(core, .9, const [(6, 0.0, 9.0, 13.0), (7, -6.0, 5.0, 7.0)]);

    // The stones round it, seen from the side: a low uneven bank.
    for (final (cx, w, h, k) in _ring) {
      _litStone(c, _stone(cx, 0, w, h, k), emis, a * .35);
    }
    _tuft(c, 28, 5, 32);

    // Embers: drift up, a little downwind, and go out.
    for (var i = 0; i < 8; i++) {
      final ph = (t * (.3 + .07 * (i % 3)) + i * .125) % 1.0;
      final y = -18 - ph * 64;
      final x = (i - 3.5) * 1.8 + ph * 10 + sin(ph * 6 + i * 2.3) * 3.5;
      final s = .9 * (1 - ph) + .35;
      final al = a * pow(1 - ph, 1.4) * .95;
      if (al <= .01) continue;
      _emis.color = core.withValues(alpha: al.clamp(0, 1));
      c.drawPath(
        _poly([x, y - s, x + s * .7, y, x, y + s, x - s * .7, y]),
        _emis,
      );
    }
    _glow(c, const Offset(0, -12), 46, emis, .36 * a);
  }

  /// The ring of stones: (centre x, width, height, tilt). Wide and flat,
  /// overlapping: one bank, not a row of teeth.
  static const _ring = <(double, double, double, double)>[
    (-22.5, 13, 4.6, .4),
    (-12.5, 15, 6, -.5),
    (-1, 13, 5, .5),
    (10, 15.5, 6.2, -.4),
    (21.5, 12, 4.8, .3),
  ];

  // ------------------------------------------------------------ ice lantern

  /// Ice: grey-blue where the moon finds it, its edges a little brighter.
  static Color get _iceBody => mixColor(
    mixColor(Pal.objectInk, Pal.moon, .34),
    const Color(0xFF3C64B4),
    .6,
  );
  static Color get _iceEdge => mixColor(
    mixColor(Pal.objectInk, Pal.moon, .75),
    const Color(0xFF8CB4FF),
    .45,
  );
  static Color get _snow => mixColor(Pal.objectInk, Pal.moon, .36);

  /// Two ice lanterns, the way they make them up north: a bucket of water
  /// left out to freeze, the middle poured out, a candle set inside. Round
  /// as the bucket was; thick walls of cold ice round a hollow that glows,
  /// the opening seen a little from above. On a bank of packed snow.
  static void _iceLanterns(
    Canvas c,
    double t,
    Color emis,
    double a,
    double f,
    Color core,
  ) {
    // The snow bank: low and soft.
    c.drawPath(
      Path()
        ..moveTo(-33, 1)
        ..quadraticBezierTo(-29, -3.4, -16, -4.4)
        ..quadraticBezierTo(0, -5.6, 14, -4.6)
        ..quadraticBezierTo(25.5, -3.6, 29, 1)
        ..close(),
      Paint()..color = _snow,
    );
    c.save();
    c.translate(-18.5, -3.8);
    c.rotate(-.05);
    c.scale(.64);
    _iceLantern(c, t + 1.7, emis, a * .85, f, core, seed: 2);
    c.restore();
    c.save();
    c.translate(3, -4.2);
    _iceLantern(c, t, emis, a, f, core, seed: 0);
    c.restore();
    _glow(c, const Offset(3, -16), 28, emis, .2 * a);
    // Warm light on the snow round them.
    _glow(c, const Offset(-2, -3), 24, emis, .2 * a);
  }

  /// One ice lantern standing on y = 0, 24 high and about as wide: walls
  /// that bulge a little, rounded at the foot, an open top whose rim has
  /// melted unevenly, lower in a place or two. [seed] varies the rim.
  static void _iceLantern(
    Canvas c,
    double t,
    Color emis,
    double a,
    double f,
    Color core, {
    required int seed,
  }) {
    const top = -24.0, rx = 11.5, ry = 3.0;
    // Where the rim has melted lower: on the far side, and a little on
    // the near side (angles: 0 right, -pi/2 far, pi/2 near).
    final dips = seed == 0
        ? const [(-1.05, 1.7), (2.3, .5)]
        : const [(-2.1, 1.3), (1.0, .4)];
    double wrap(double d) => atan2(sin(d), cos(d));
    // A point on the rim at angle [th]; [s] below 1 for the inner edge.
    Offset rimAt(double th, double s) {
      final wob = 1 + .045 * sin(th * 3 + seed) + .03 * sin(th * 5 + seed * 2);
      var dip = 0.0;
      for (final (at, depth) in dips) {
        dip += depth * exp(-pow(wrap(th - at) / .38, 2));
      }
      return Offset(
        cos(th) * rx * s * wob,
        top + sin(th) * ry * s * wob + dip * (.6 + .4 * s),
      );
    }

    Path loop(double s, [double dy = 0]) {
      final p = Path();
      for (var i = 0; i <= 36; i++) {
        final o = rimAt(i / 36 * pi * 2, s);
        i == 0 ? p.moveTo(o.dx, o.dy + dy) : p.lineTo(o.dx, o.dy + dy);
      }
      return p..close();
    }

    final right = rimAt(0, 1), left = rimAt(pi, 1);
    // The outline: up one side, along the far edge of the rim, down the
    // other.
    final body = Path()
      ..moveTo(-6, .4)
      ..lineTo(6, .4)
      ..quadraticBezierTo(10.2, .4, 10.4, -3.8)
      ..quadraticBezierTo(11.9, -13, right.dx, right.dy);
    for (var i = 1; i <= 18; i++) {
      final o = rimAt(-i / 18 * pi, 1);
      body.lineTo(o.dx, o.dy);
    }
    body
      ..quadraticBezierTo(-11.9, -13, -10.4, -3.8)
      ..quadraticBezierTo(-10.2, .4, -6, .4)
      ..close();
    final inR = rimAt(0, .78), inL = rimAt(pi, .78);
    // The hollow, seen through the front wall: thick at the bottom.
    final hollow = Path()
      ..moveTo(-4.6, -5)
      ..lineTo(4.6, -5)
      ..quadraticBezierTo(7.8, -5, 8, -8.4)
      ..quadraticBezierTo(9.4, -15, inR.dx, inR.dy)
      ..lineTo(inL.dx, inL.dy)
      ..quadraticBezierTo(-9.4, -15, -8, -8.4)
      ..quadraticBezierTo(-7.8, -5, -4.6, -5)
      ..close();

    // Cold ice.
    c.drawPath(body, Paint()..color = _iceBody.withValues(alpha: .82));
    if (a > 0) {
      // The walls warmed a little by the flame, the hollow full of it.
      c.drawPath(
        body,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(const Offset(0, -11), 16, [
            emis.withValues(alpha: (.1 * a).clamp(0, 1)),
            emis.withValues(alpha: (.02 * a).clamp(0, 1)),
          ]),
      );
      c.drawPath(
        hollow,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(
            const Offset(0, -10),
            14,
            [
              emis.withValues(alpha: (.6 * a).clamp(0, 1)),
              emis.withValues(alpha: (.34 * a).clamp(0, 1)),
              emis.withValues(alpha: (.16 * a).clamp(0, 1)),
            ],
            [0, .5, 1],
          ),
      );
    }
    // The candle, through the frosted front wall.
    _emis.color = Pal.objectInk.withValues(alpha: .5);
    c.drawRect(const Rect.fromLTWH(-2, -11, 4, 6), _emis);
    _emis.color = core.withValues(alpha: (.85 * a).clamp(0, 1));
    c.drawPath(_flame(0, -11, 2.8, 6 * f, sin(t * 4.3) * .4), _emis);

    // The top of the wall all round, and the opening in it, bright with
    // the inside of the far wall.
    c.drawPath(loop(1), Paint()..color = _iceEdge.withValues(alpha: .6));
    final opening = loop(.78, .3);
    c.drawPath(opening, Paint()..color = mixColor(_iceBody, Pal.objectInk, .2));
    if (a > 0) {
      // Looking in: the far wall inside lit by the flame, the near side in
      // the shadow of the rim.
      c.drawPath(
        opening,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.linear(
            const Offset(0, top - ry),
            const Offset(0, top + ry),
            [
              emis.withValues(alpha: (.75 * a).clamp(0, 1)),
              emis.withValues(alpha: (.36 * a).clamp(0, 1)),
              emis.withValues(alpha: (.08 * a).clamp(0, 1)),
            ],
            [0, .45, 1],
          ),
      );
    }

    // The moon on the left: along the side and the near rim.
    final edge = Paint()
      ..color = _iceEdge.withValues(alpha: .9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(
      Path()
        ..moveTo(-8.4, -1.4)
        ..quadraticBezierTo(-10.8, -4, -11.2, -9)
        ..quadraticBezierTo(-11.8, -16, left.dx, left.dy),
      edge,
    );
    final near = Path();
    for (var i = 0; i <= 10; i++) {
      final o = rimAt(pi * (.62 + .5 * i / 10), 1);
      i == 0 ? near.moveTo(o.dx, o.dy) : near.lineTo(o.dx, o.dy);
    }
    c.drawPath(near, edge..strokeWidth = .6);
    // A crack or two in the ice.
    c.drawPath(
      Path()
        ..moveTo(6.4, -2.2)
        ..lineTo(7.6, -9)
        ..lineTo(6.6, -14)
        ..moveTo(-7.6, -16)
        ..lineTo(-5.2, -19.5),
      edge
        ..strokeWidth = .45
        ..color = _iceEdge.withValues(alpha: .45),
    );
    if (a > 0) _glow(c, const Offset(0, top - 1), 12, emis, .3 * a);
  }

  // ------------------------------------------------------------ firefly jar

  /// A jar of fireflies the wanderer caught and set down on a mossy stone,
  /// the lid off beside it: most are still inside, drifting and blinking;
  /// a few are finding their way out and up into the dark.
  static void _fireflyJar(
    Canvas c,
    double t,
    Color emis,
    double a,
    Color core,
  ) {
    _tuft(c, -11, 12, 41);
    _tuft(c, 13, 14, 42);
    _litStone(c, _stone(0, 0, 24, 7, .5), emis, a * .3);
    // The lid, lying in the grass.
    c.drawPath(
      _poly([-22, .6, -21.5, -2, -14, -3.8, -12.6, -1.6, -13.2, .6]),
      _ink,
    );
    _tuft(c, 18, 8, 43);

    c.save();
    c.translate(0, -6.4);
    c.scale(1.25);
    // The jar: straight sides, rounded shoulders, a short neck with a rim.
    final jar = Path()
      ..moveTo(-4.4, 0)
      ..quadraticBezierTo(-5.8, 0, -5.8, -1.6)
      ..lineTo(-5.8, -12.4)
      ..quadraticBezierTo(-5.8, -14.4, -3.6, -15.4)
      ..lineTo(-3.6, -17.4)
      ..lineTo(3.6, -17.4)
      ..lineTo(3.6, -15.4)
      ..quadraticBezierTo(5.8, -14.4, 5.8, -12.4)
      ..lineTo(5.8, -1.6)
      ..quadraticBezierTo(5.8, 0, 4.4, 0)
      ..close();
    // Glass: dark, faintly warmed by what is inside.
    c.drawPath(
      jar,
      Paint()
        ..color = mixColor(Pal.objectInk, Pal.moon, .2).withValues(alpha: .55),
    );
    _emis.color = emis.withValues(alpha: (.05 * a).clamp(0, 1));
    c.drawPath(jar, _emis);

    // Fireflies inside: each its own slow path and its own blink.
    for (var i = 0; i < 9; i++) {
      final x = sin(t * (.6 + i * .11) + i * 1.9) * 4.3;
      final y = -7.6 + sin(t * (.45 + i * .09) + i * 2.7) * 5.8;
      _firefly(c, x, y, t, i, emis, core, a, halo: 2.2);
    }
    // Rim, and the glass edges catching the moon and the fireflies.
    c.drawRect(const Rect.fromLTRB(-4, -18.2, 4, -16.6), _ink);
    _line
      ..strokeWidth = .55
      ..color = mixColor(Pal.objectInk, Pal.moon, .7).withValues(alpha: .7);
    c.drawPath(jar, _line);
    _line
      ..strokeWidth = .5
      ..color = mixColor(Pal.objectInk, Pal.moon, .9).withValues(alpha: .45);
    c.drawLine(const Offset(-4.2, -3), const Offset(-4.2, -11.5), _line);
    _line.color = Pal.objectInk;

    // A few out already, rising slowly, wandering, going dim and bright.
    for (var i = 0; i < 6; i++) {
      final ph = (t * (.035 + .01 * (i % 3)) + i / 6) % 1.0;
      final y = -17 - ph * 50;
      final x =
          sin(ph * 6.5 + i * 1.7) * (3 + ph * 11) +
          (i.isEven ? 1 : -1) * ph * 7;
      _firefly(c, x, y, t, i + 9, emis, core, a * sin(ph * pi));
    }
    c.restore();
    _glow(c, const Offset(0, -16), 26, emis, .26 * a);
  }

  static void _firefly(
    Canvas c,
    double x,
    double y,
    double t,
    int i,
    Color emis,
    Color core,
    double a, {
    double halo = 3.2,
  }) {
    // A blink: mostly lit, now and then dim for a moment.
    final b = (.55 + .45 * sin(t * (1.1 + i * .29) + i * 2.3)).clamp(0.0, 1.0);
    final k = a * (.2 + .8 * b);
    if (k <= .02) return;
    _glow(c, Offset(x, y), halo, emis, .5 * k);
    _emis.color = core.withValues(alpha: k.clamp(0, 1));
    c.drawCircle(Offset(x, y), .6, _emis);
  }
}
