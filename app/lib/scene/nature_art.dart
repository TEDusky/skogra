import 'dart:math';
import 'dart:ui';

import 'palette.dart';

/// The nature lights (direction B: the forest wakes up). Drawn like the rest:
/// ink silhouettes, and only the living light glows. Natural shapes, no
/// cartoon: the light and its motion carry them.
///
/// Same local units as LightArt: ground at y = 0, up is negative; the
/// character is ~44 units tall.
class NatureArt {
  NatureArt._();

  static final _ink = Paint()..color = Pal.objectInk;
  static final _inkLine = Paint()
    ..color = Pal.objectInk
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final _emis = Paint();
  static final _emisLine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final _halo = Paint()..blendMode = BlendMode.plus;

  /// A soft additive halo, so a small light reads as light, not as paint.
  static void _glow(Canvas c, Offset p, double r, Color col, double a) {
    if (a <= 0) return;
    _halo.shader = Gradient.radial(p, r, [
      col.withValues(alpha: a.clamp(0, 1)),
      col.withValues(alpha: 0),
    ]);
    c.drawCircle(p, r, _halo);
  }

  static Offset _bez(Offset a, Offset b, Offset c, double s) {
    final u = 1 - s;
    return a * (u * u) + b * (2 * u * s) + c * (s * s);
  }

  static Offset _bezT(Offset a, Offset b, Offset c, double s) {
    final d = (b - a) * (2 * (1 - s)) + (c - b) * (2 * s);
    return d / max(d.distance, 1e-6);
  }

  /// A fern frond: an arching stem with leaflets that shrink to the tip.
  /// Every leaflet winds the same way, so they union under non-zero fill.
  static void _frond(
    Canvas c,
    Offset base,
    Offset ctrl,
    Offset tip,
    double leaf,
  ) {
    _inkLine.strokeWidth = 1.1;
    c.drawPath(
      Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy),
      _inkLine,
    );
    final p = Path();
    const n = 22;
    for (var i = 2; i < n; i++) {
      final s = i / n;
      final at = _bez(base, ctrl, tip, s);
      final tan = _bezT(base, ctrl, tip, s);
      final nor = Offset(-tan.dy, tan.dx);
      final l = leaf * pow(sin(pi * (.15 + s * .85)), .6) * (1.05 - s * .5);
      // Rounded leaflets, swept towards the tip. One side, then the other
      // with the points in reverse order, so all wind the same way.
      for (final side in const [1.0, -1.0]) {
        final n2 = nor * side;
        final out = at + n2 * l * 1.0 + tan * l * .15;
        final end = at + n2 * l * .85 + tan * l * .7;
        final back = at + tan * l * .75;
        if (side > 0) {
          p
            ..moveTo(at.dx, at.dy)
            ..quadraticBezierTo(out.dx, out.dy, end.dx, end.dy)
            ..quadraticBezierTo(
              (end.dx + back.dx) / 2,
              (end.dy + back.dy) / 2,
              back.dx,
              back.dy,
            )
            ..close();
        } else {
          p
            ..moveTo(at.dx, at.dy)
            ..lineTo(back.dx, back.dy)
            ..quadraticBezierTo(
              (end.dx + back.dx) / 2,
              (end.dy + back.dy) / 2,
              end.dx,
              end.dy,
            )
            ..quadraticBezierTo(out.dx, out.dy, at.dx, at.dy)
            ..close();
        }
      }
    }
    c.drawPath(p, _ink);
  }

  /// A grass blade: a thin curved sliver.
  static void _blade(Canvas c, double x, double h, double lean, double w) {
    c.drawPath(
      Path()
        ..moveTo(x - w, 1)
        ..quadraticBezierTo(x - w * .4 + lean * .4, -h * .55, x + lean, -h)
        ..quadraticBezierTo(x + w * .5 + lean * .35, -h * .5, x + w, 1)
        ..close(),
      _ink,
    );
  }

  // ------------------------------------------------------------- fireflies

  /// Ferns and long grass at dusk, and a loose swarm of fireflies over them.
  /// Each firefly has its own slow drift and blinks on its own rhythm: mostly
  /// dark, then a soft flash.
  static void fireflies(Canvas c, double t, Color emis, double a) {
    // Ferns: a clump on the left, a smaller one on the right.
    for (final f in const [
      (-12.0, -54.0, -14.0, 6.5),
      (-10.0, -36.0, -40.0, 7.0),
      (-8.0, 10.0, -46.0, 7.0),
      (-6.0, 18.0, -38.0, 6.5),
      (-4.0, 38.0, -16.0, 6.0),
      (18.0, 6.0, -30.0, 5.5),
      (20.0, 46.0, -20.0, 5.5),
    ]) {
      final bx = f.$1, tx = f.$2, ty = f.$3, leaf = f.$4;
      final sway = sin(t * .9 + bx) * 1.2;
      final base = Offset(bx, 1);
      final tip = Offset(tx + sway, ty + 12 + sway.abs() * .3);
      final ctrl = Offset(bx + (tx - bx) * .35, min(ty, -20.0) - 18);
      _frond(c, base, ctrl, tip, leaf);
    }
    // Long grass between and around the ferns.
    for (var i = 0; i < 16; i++) {
      final x = -34.0 + i * 4.6 + sin(i * 2.7) * 2;
      final h = 14.0 + (i * 53 % 17) + (i % 4 == 0 ? 12 : 0);
      final lean = sin(i * 1.3) * 7 + sin(t * 1.1 + i) * 1.2;
      _blade(c, x, h, lean, .9);
    }

    // The swarm.
    for (var i = 0; i < 36; i++) {
      final r = Random(i * 7919 + 13);
      final hx = (r.nextDouble() - .5) * 110;
      final hy = -8 - pow(r.nextDouble(), .9) * 84;
      final sx = 4 + r.nextDouble() * 9, sy = 3 + r.nextDouble() * 6;
      final vx = .18 + r.nextDouble() * .25, vy = .22 + r.nextDouble() * .3;
      final ph = r.nextDouble() * 6.3;
      final p = Offset(
        hx + sin(t * vx + ph) * sx + sin(t * vx * 2.3 + ph) * sx * .3,
        hy + cos(t * vy + ph * 1.3) * sy,
      );
      // Blink: a slow sine pushed hard towards dark, so flashes are short.
      final rate = .55 + r.nextDouble() * .6;
      final b = pow(.5 + .5 * sin(t * rate * 2.4 + ph * 3), 6).toDouble();
      final k = (.3 + .7 * b) * a;
      _glow(c, p, 9, emis, .45 * k);
      _emis.color = mixColor(
        emis,
        const Color(0xFFFFFFF0),
        .35 * b,
      ).withValues(alpha: k.clamp(0, 1));
      c.drawCircle(p, 1.2 + .6 * b, _emis);
    }
  }

  // ------------------------------------------------------------- mushrooms

  /// An old stump with clusters of small bell-capped mushrooms (like Mycena)
  /// growing from its top, its side and its roots. The caps glow through,
  /// brightest at the rim; the stems glow faintly.
  static void mushrooms(Canvas c, double t, Color emis, double a) {
    // The stump: flared roots, a broken top, a root running off to the right.
    c.drawPath(
      Path()
        ..moveTo(-30, 1)
        ..quadraticBezierTo(-22, -1, -19, -8)
        ..lineTo(-18, -24)
        ..lineTo(-15, -30)
        ..lineTo(-11, -27)
        ..lineTo(-7, -35)
        ..lineTo(-3, -29)
        ..lineTo(2, -32)
        ..lineTo(7, -27)
        ..lineTo(12, -30)
        ..lineTo(15, -23)
        ..lineTo(16, -8)
        ..quadraticBezierTo(18, -2, 26, -2)
        ..lineTo(44, -1.5)
        ..lineTo(46, 1)
        ..close(),
      _ink,
    );
    // (x, y of the stem foot, stem length, cap radius, lean, phase)
    const caps = [
      // On top of the stump.
      (-9.0, -32.0, 9.0, 3.4, -2.5, .0),
      (-5.0, -33.0, 12.0, 4.2, .5, .7),
      (-1.0, -30.0, 8.0, 3.0, 2.5, 1.9),
      (3.0, -31.0, 6.0, 2.4, 3.0, 2.6),
      // From the left side, growing out and up.
      (-18.0, -16.0, 7.0, 2.8, -6.0, 3.1),
      (-18.5, -11.0, 5.0, 2.2, -5.0, 4.0),
      // At the roots on the right, on the ground.
      (19.0, -1.0, 10.0, 4.6, -1.0, 4.6),
      (23.0, -1.5, 14.0, 5.6, 1.5, 5.2),
      (28.0, -1.5, 9.0, 3.8, 3.0, .4),
      (32.0, -1.5, 6.0, 2.6, 3.5, 1.2),
      (36.5, -1.0, 4.0, 1.8, 2.0, 2.2),
      // A few on the ground at the left.
      (-25.0, 0.0, 7.0, 3.0, -2.0, 2.9),
      (-29.0, 0.5, 4.5, 2.0, -2.5, 3.7),
    ];
    for (final m in caps) {
      final x = m.$1, y = m.$2, len = m.$3, r = m.$4, lean = m.$5;
      final breathe = .88 + .12 * sin(t * .8 + m.$6 * 2);
      final top = Offset(x + lean, y - len);
      // Stem: ink, with a faint glow along it.
      final stem = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x + lean * .15, y - len * .55, top.dx, top.dy);
      _inkLine.strokeWidth = max(.7, r * .28);
      c.drawPath(stem, _inkLine);
      _emisLine
        ..strokeWidth = max(.4, r * .16)
        ..color = emis.withValues(alpha: (.35 * a * breathe).clamp(0, 1));
      c.drawPath(stem, _emisLine);

      // Cap: a bell, tilted with the stem, a little flared at the rim.
      final tilt = atan2(lean, len) * .8;
      c.save();
      c.translate(top.dx, top.dy);
      c.rotate(tilt);
      final cap = Path()
        ..moveTo(-r * 1.05, .4)
        ..cubicTo(-r * 1.0, -r * .55, -r * .45, -r * 1.35, 0, -r * 1.4)
        ..cubicTo(r * .45, -r * 1.35, r * 1.0, -r * .55, r * 1.05, .4)
        ..quadraticBezierTo(0, -r * .25, -r * 1.05, .4)
        ..close();
      _emis.color = emis.withValues(alpha: (.78 * a * breathe).clamp(0, 1));
      c.drawPath(cap, _emis);
      // The rim and gills glow brightest.
      _emis.color = mixColor(
        emis,
        const Color(0xFFF4FFF4),
        .45,
      ).withValues(alpha: (a * breathe).clamp(0, 1));
      c.drawPath(
        Path()
          ..moveTo(-r * 1.05, .4)
          ..quadraticBezierTo(0, -r * .25, r * 1.05, .4)
          ..quadraticBezierTo(0, -r * .02, -r * 1.05, .4)
          ..close(),
        _emis,
      );
      c.restore();
      _glow(c, top.translate(0, -r * .5), r * 3.2, emis, .3 * a * breathe);
    }
  }

  // ------------------------------------------------------------------ moss

  /// A fallen log on two stones, moss glowing along its back and on the
  /// stones, a few spores drifting up out of it.
  static void moss(Canvas c, double t, Color emis, double a) {
    // Stones under the log.
    for (final s in const [(-22.0, 9.0, 7.0), (16.0, 11.0, 8.0)]) {
      c.drawPath(
        Path()
          ..moveTo(s.$1 - s.$2, 1)
          ..quadraticBezierTo(
            s.$1 - s.$2 * 1.05,
            -s.$3 * .9,
            s.$1 - s.$2 * .2,
            -s.$3,
          )
          ..quadraticBezierTo(s.$1 + s.$2 * .8, -s.$3 * 1.1, s.$1 + s.$2, 1)
          ..close(),
        _ink,
      );
    }
    // The log: long, a little bent, broken at the right end, a stub of a
    // branch on top.
    final log = Path()
      ..moveTo(-40, -6)
      ..quadraticBezierTo(-41, -14, -36, -16)
      ..quadraticBezierTo(-4, -20, 28, -17)
      ..lineTo(30, -21)
      ..lineTo(33, -16)
      ..lineTo(36, -19)
      ..lineTo(37, -12)
      ..lineTo(35, -7)
      ..quadraticBezierTo(0, -3, -40, -6)
      ..close()
      ..moveTo(-6, -18)
      ..lineTo(-2, -28)
      ..lineTo(0, -27)
      ..lineTo(-1, -18.5)
      ..close();
    c.drawPath(log, _ink);

    // Moss: soft cushions along the top of the log and the stones.
    final breathe = .85 + .15 * sin(t * .7);
    final moss = Path();
    for (var i = 0; i < 18; i++) {
      final x = -36.0 + i * 3.6;
      final y = -16.6 - 3.5 * sin((x + 36) / 76 * pi) + (i == 9 ? -1.5 : 0);
      final r = 1.8 + (i * 37 % 5) * .35;
      moss.addOval(
        Rect.fromCenter(center: Offset(x, y), width: r * 2.6, height: r * 1.5),
      );
    }
    for (final m in const [
      (-24.0, -6.5, 4.0),
      (-19.0, -5.5, 3.0),
      (14.0, -8.0, 4.5),
      (19.0, -7.0, 3.5),
    ]) {
      moss.addOval(
        Rect.fromCenter(
          center: Offset(m.$1, m.$2),
          width: m.$3 * 2.4,
          height: m.$3 * 1.2,
        ),
      );
    }
    _emis.color = emis.withValues(alpha: (.85 * a * breathe).clamp(0, 1));
    c.drawPath(moss, _emis);
    // Tiny sporophytes: thin stalks standing up out of the moss.
    _emisLine
      ..strokeWidth = .45
      ..color = emis.withValues(alpha: (.7 * a).clamp(0, 1));
    for (var i = 0; i < 14; i++) {
      final x = -32.0 + i * 4.9 + sin(i * 2.3) * 1.5;
      final y = -17.5 - 3.5 * sin((x + 36) / 76 * pi);
      final hh = 3.0 + (i * 29 % 4);
      c.drawLine(
        Offset(x, y),
        Offset(x + sin(i * 1.7) * .8, y - hh),
        _emisLine,
      );
    }
    for (var i = 0; i < 3; i++) {
      _glow(c, Offset(-24.0 + i * 24, -18), 16, emis, .28 * a * breathe);
    }
    // Spores, rising slowly and fading.
    for (var i = 0; i < 12; i++) {
      final r = Random(i * 131 + 7);
      final life = 5 + r.nextDouble() * 4;
      final age = ((t + r.nextDouble() * life) % life) / life;
      final p = Offset(
        -34 + r.nextDouble() * 66 + sin(t * .5 + i) * 3,
        -18 - age * 40,
      );
      final k = sin(age * pi) * a;
      _glow(c, p, 3.5, emis, .4 * k);
    }
  }

  // --------------------------------------------------------------- flowers

  /// Bellflowers among long grass: arched stems with hanging bells that glow
  /// from inside, swaying a little.
  static void flowers(Canvas c, double t, Color emis, double a) {
    for (var i = 0; i < 18; i++) {
      final x = -30.0 + i * 3.6 + sin(i * 2.1) * 2;
      final h = 10.0 + (i * 41 % 13);
      _blade(c, x, h, sin(i * 1.9) * 6 + sin(t * 1.1 + i) * 1.2, .8);
    }
    // (foot x, height, arch to the side, bells)
    const stems = [
      (-18.0, 30.0, -9.0, 3),
      (-9.0, 40.0, -5.0, 4),
      (-1.0, 46.0, 6.0, 5),
      (7.0, 36.0, 9.0, 4),
      (15.0, 27.0, 8.0, 3),
      (-25.0, 20.0, -6.0, 2),
      (22.0, 19.0, 6.0, 2),
    ];
    for (var si = 0; si < stems.length; si++) {
      final s = stems[si];
      final sway = sin(t * .9 + si * 1.3) * 1.4;
      final base = Offset(s.$1, 1);
      final tip = Offset(s.$1 + s.$3 + sway, -s.$2 + 4);
      final ctrl = Offset(s.$1 + s.$3 * .2, -s.$2 - 4);
      _inkLine.strokeWidth = .9;
      c.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy),
        _inkLine,
      );
      // A leaf low on the stem.
      final lf = _bez(base, ctrl, tip, .25);
      final side = s.$3 >= 0 ? -1.0 : 1.0;
      c.drawPath(
        Path()
          ..moveTo(lf.dx, lf.dy)
          ..quadraticBezierTo(
            lf.dx + side * 6,
            lf.dy - 6,
            lf.dx + side * 10,
            lf.dy - 3,
          )
          ..quadraticBezierTo(lf.dx + side * 5, lf.dy - 1, lf.dx, lf.dy)
          ..close(),
        _ink,
      );
      // Bells along the upper, arching part, hanging down.
      for (var b = 0; b < s.$4; b++) {
        final at = _bez(base, ctrl, tip, .55 + b * (.45 / s.$4));
        final r = 2.6 - b * .25;
        final swing = sin(t * 1.4 + si + b) * .15;
        c.save();
        c.translate(at.dx, at.dy);
        c.rotate(swing);
        _inkLine.strokeWidth = .5;
        c.drawLine(Offset.zero, const Offset(0, 2.2), _inkLine);
        final bell = Path()
          ..moveTo(-r * .55, 2)
          ..quadraticBezierTo(-r * .7, 2 + r * 1.1, -r, 2 + r * 1.7)
          ..quadraticBezierTo(0, 2 + r * 1.35, r, 2 + r * 1.7)
          ..quadraticBezierTo(r * .7, 2 + r * 1.1, r * .55, 2)
          ..close();
        final glow = .8 + .2 * sin(t * .8 + si * 2 + b);
        _emis.color = emis.withValues(alpha: (.85 * a * glow).clamp(0, 1));
        c.drawPath(bell, _emis);
        _emis.color = mixColor(
          emis,
          const Color(0xFFFFFFF4),
          .6,
        ).withValues(alpha: (a * glow).clamp(0, 1));
        c.drawOval(
          Rect.fromCenter(
            center: Offset(0, 2 + r * 1.55),
            width: r * 1.6,
            height: r * .5,
          ),
          _emis,
        );
        c.restore();
        _glow(c, at.translate(0, 4), 7, emis, .3 * a * glow);
      }
    }
  }

  // ------------------------------------------------------------------ wisp

  /// A will-o'-the-wisp: a soft flame of cold light hovering over the reeds,
  /// bobbing and leaning, trailing faint motes.
  static void wisp(Canvas c, double t, Color emis, double a) {
    // Reeds and a low stone under it.
    c.drawPath(
      Path()
        ..moveTo(-16, 1)
        ..quadraticBezierTo(-14, -7, -6, -8)
        ..quadraticBezierTo(4, -9, 7, 1)
        ..close(),
      _ink,
    );
    for (var i = 0; i < 12; i++) {
      final x = -26.0 + i * 4.6 + sin(i * 2.7) * 1.5;
      final h = 16.0 + (i * 47 % 15);
      _blade(c, x, h, sin(i * 1.7) * 5 + sin(t * .9 + i) * 1.5, .7);
    }

    final bob = sin(t * .9) * 3.5 + sin(t * 2.3) * 1;
    final drift = sin(t * .5) * 4;
    final center = Offset(drift, -52 + bob);
    // Motes it leaves behind.
    for (var i = 0; i < 10; i++) {
      final life = 2.4;
      final age = ((t * .8 + i * life / 10) % life) / life;
      final p = Offset(
        sin((t - age * 2) * .5) * 4 + sin(i * 3.1) * 4 * age,
        -52 + sin((t - age * 2) * .9) * 3.5 + age * 14,
      );
      _glow(c, p, 3 + 2 * (1 - age), emis, .45 * (1 - age) * a);
    }
    _glow(c, center, 40, emis, .4 * a);
    // The flame: a teardrop pointing up, leaning with its motion.
    final lean = cos(t * .5) * 1.5;
    final fl = 1 + .08 * sin(t * 7) + .05 * sin(t * 11.3);
    for (final (k, s, col) in [
      (1.0, 1.0, emis),
      (.7, .62, mixColor(emis, const Color(0xFFFFFFFF), .55)),
      (.4, .32, const Color(0xFFFFFFFF)),
    ]) {
      final rw = 7.0 * s, rh = 17.0 * s * fl;
      _emis.color = col.withValues(alpha: (k * a).clamp(0, 1));
      c.drawPath(
        Path()
          ..moveTo(center.dx - rw, center.dy + rw * .2)
          ..cubicTo(
            center.dx - rw * 1.1,
            center.dy + rw * 1.3,
            center.dx + rw * 1.1,
            center.dy + rw * 1.3,
            center.dx + rw,
            center.dy + rw * .2,
          )
          ..cubicTo(
            center.dx + rw * .9,
            center.dy - rh * .4,
            center.dx + lean * .5,
            center.dy - rh * .7,
            center.dx + lean,
            center.dy - rh,
          )
          ..cubicTo(
            center.dx + lean * .5 - rw * .2,
            center.dy - rh * .6,
            center.dx - rw * .9,
            center.dy - rh * .35,
            center.dx - rw,
            center.dy + rw * .2,
          )
          ..close(),
        _emis,
      );
    }
  }

  // ---------------------------------------------------------------- hollow

  /// An old broken trunk, twice the character's height, with a hollow at its
  /// foot full of light: it spills out onto the roots, and spores drift out.
  static void hollow(Canvas c, double t, Color emis, double a) {
    final trunk = Path()
      ..moveTo(-46, 1)
      ..quadraticBezierTo(-30, -1, -24, -10)
      ..lineTo(-22, -60)
      ..lineTo(-24, -78)
      ..lineTo(-18, -86)
      ..lineTo(-15, -80)
      ..lineTo(-9, -96)
      ..lineTo(-4, -84)
      ..lineTo(2, -90)
      ..lineTo(6, -80)
      ..lineTo(12, -88)
      ..lineTo(15, -74)
      ..lineTo(18, -60)
      ..lineTo(20, -12)
      ..quadraticBezierTo(28, -1, 46, 1)
      ..close()
      // A broken branch reaching out to the right.
      ..moveTo(17, -56)
      ..lineTo(40, -70)
      ..lineTo(42, -68)
      ..lineTo(19, -50)
      ..close();
    c.drawPath(trunk, _ink);

    // The hollow: a tall uneven opening at the foot.
    final hole = Path()
      ..moveTo(-10, 0)
      ..quadraticBezierTo(-12, -18, -7, -30)
      ..quadraticBezierTo(-2, -38, 3, -29)
      ..quadraticBezierTo(8, -16, 6, 0)
      ..close();
    final pulse = .88 + .12 * sin(t * .6);
    _emis.shader = Gradient.linear(
      const Offset(0, 0),
      const Offset(0, -36),
      [
        mixColor(
          emis,
          const Color(0xFFFFFFF0),
          .55,
        ).withValues(alpha: (a * pulse).clamp(0, 1)),
        emis.withValues(alpha: (.85 * a * pulse).clamp(0, 1)),
        emis.withValues(alpha: (.5 * a * pulse).clamp(0, 1)),
      ],
      [0, .45, 1],
    );
    c.drawPath(hole, _emis);
    _emis.shader = null;
    // Roots in front of the opening, black against the light.
    c.drawPath(
      Path()
        ..moveTo(-14, 1)
        ..quadraticBezierTo(-6, -6, 2, -4)
        ..lineTo(3, -2.5)
        ..quadraticBezierTo(-4, -3, -9, 1)
        ..close()
        ..moveTo(-2, 1)
        ..quadraticBezierTo(4, -8, 10, -5)
        ..lineTo(10, -3.5)
        ..quadraticBezierTo(5, -4, 2, 1)
        ..close(),
      _ink,
    );
    _glow(c, const Offset(-2, -14), 26, emis, .45 * a * pulse);
    // Spores drifting out of the hollow.
    for (var i = 0; i < 14; i++) {
      final r = Random(i * 977 + 3);
      final life = 4 + r.nextDouble() * 4;
      final age = ((t + r.nextDouble() * life) % life) / life;
      final dir = r.nextDouble() * 2 - 1;
      final p = Offset(
        -2 + dir * age * 30 + sin(t + i) * 2,
        -14 - age * (20 + r.nextDouble() * 40),
      );
      _glow(c, p, 3.2, emis, .5 * sin(age * pi) * a);
    }
  }
}
