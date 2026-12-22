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
  static const ids = {'lantern', 'candle', 'hanging', 'tent'};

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
    }
  }
}
