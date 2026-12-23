import 'dart:math';
import 'dart:ui';

import 'palette.dart';

/// The wanderer: a small figure in a big hood and a long cape, black as the
/// night, with two glowing eyes, carrying a small lantern at its side. The
/// fire it carries is the fire it leaves on the trail. Only the eyes and the
/// lantern glow.
///
/// Local coordinates: feet on the ground at y = 0, up is negative; about 47
/// units tall to the top of the hood. The caller scales.
///
/// The gait follows the speed: a walk when slow, a light run when fast, and
/// everything in between. Feet stay put on the ground while they carry the
/// weight. Turning, it passes through a front view: hood, eyes, cape and
/// lantern swing round rather than flip.
class WandererArt {
  WandererArt._();

  static final _ink = Paint()..color = Pal.char;
  static final _line = Paint()
    ..color = Pal.char
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final _eyes = Paint()..color = Pal.eyes;
  static final _eyeGlow = Paint()
    ..blendMode = BlendMode.plus
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);
  static final _emis = Paint();
  static final _halo = Paint()..blendMode = BlendMode.plus;

  /// Height to the top of the hood, in local units.
  static const height = 47.0;

  // Legs: hip to knee, knee to ankle; the ankle sits this high in the boot.
  static const _thigh = 7.6, _shin = 7.4, _ankle = 1.4, _hipY = -15.6;

  /// How run-like the gait is at [speed] (local units a second): 0 a walk,
  /// 1 a light run.
  static double _run(double speed) {
    final x = ((speed / height - .55) / .75).clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  /// Steps a second at [speed] (local units a second). The phase of the
  /// gait goes π a step.
  static double cadence(double speed) {
    final r = _run(speed);
    return (1.9 + r + max(0.0, speed / height - 1.5) * .35).clamp(1.2, 3.8);
  }

  static double _ease(double x) {
    x = x.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  static Offset _mix(Offset front, Offset side, double s) =>
      front + (side - front) * s;

  /// Everything about the pose at this moment. [yaw]: 1 facing right, -1
  /// left, 0 to the front. [raise]: 0 the lantern at its side, 1 held up
  /// and out towards something.
  static _Pose _pose(
    double phase,
    double go,
    double t,
    double speed,
    double yaw,
    double raise,
  ) {
    final r = _run(speed);
    final step = speed <= 0 ? 0.0 : speed / cadence(speed);
    // The share of a two-step cycle each foot is on the ground.
    final stance = .6 - .3 * r;
    final reach = min(stance * step, 9.0);
    final u = (phase / (2 * pi)) % 1;

    (Offset, double) foot(double u, double idleX) {
      double x, lift;
      if (u < stance) {
        x = reach - 2 * reach * (u / stance);
        lift = 0;
      } else {
        final q = (u - stance) / (1 - stance);
        x = -reach + 2 * reach * (q * q * (3 - 2 * q));
        lift = sin(pi * q) * (2.2 + 3.4 * r) * min(1.0, step / 8);
        // Running, the heel kicks up behind first.
        x -= sin(pi * q) * (1 - q) * 3 * r * min(1.0, step / 8);
      }
      final gx = idleX + (x - idleX) * go;
      // The toe tips down as the foot leaves the ground and swings.
      final tilt = u < stance ? 0.0 : sin(pi * (u - stance) / (1 - stance));
      return (Offset(gx, -lift * go), tilt * .45 * go);
    }

    final (a, ta) = foot(u, 1.4);
    final (b, tb) = foot((u + .5) % 1, -1.6);

    // Up and down: a walk is highest over the foot, a run lowest there and
    // highest in the air between steps.
    final m = cos(4 * pi * (u - stance / 2));
    final walkUp = (1 + m) / 2 * .7, runUp = (1 - m) / 2 * 1.7;
    // Standing, the legs are straight (the hips up as far as they reach);
    // on the move the knees give a little. Breathing moves only the chest
    // and the head, not the hips.
    final straight = -_hipY - _ankle - (_thigh + _shin - .03);
    final breath = sin(t * 1.6) * .28 * (1 - go);
    final bob = (walkUp + (runUp - walkUp) * r) * go - straight * (1 - go);
    final lean = (.035 + .1 * r) * go + sin(t * .7) * .012 * (1 - go);
    return _Pose(
      r: r * go,
      u: u,
      side: yaw.abs(),
      raise: _ease(raise),
      bob: bob,
      breath: breath,
      lean: lean - .05 * _ease(raise),
      footA: a,
      tiltA: ta,
      footB: b,
      tiltB: tb,
    );
  }

  /// A point of the upper body (cape, hood, arm) as it leans and bobs.
  static Offset _body(_Pose p, Offset q) {
    final d = q - const Offset(0, _hipY);
    final c = cos(p.lean), s = sin(p.lean);
    return Offset(
      d.dx * c - d.dy * s,
      _hipY - p.bob - p.breath + d.dx * s + d.dy * c,
    );
  }

  /// Where the lantern hand is, and the lantern's swing (facing right).
  static (Offset hand, double swing) _lantern(_Pose p, double go, double t) {
    final swingArm = cos(2 * pi * p.u + .6) * (1 + 1.6 * p.r) * go;
    final low = _mix(
      const Offset(.6, -17.6),
      Offset(5.6 + swingArm, -18.2 - p.r * 1.2),
      p.side,
    );
    // Held up and out: towards whatever it is lighting.
    final up = _mix(const Offset(.6, -26), const Offset(9.4, -27.4), p.side);
    final hand = _body(p, Offset.lerp(low, up, p.raise)!);
    final sway =
        -sin(2 * pi * p.u - .4) * (.14 + .24 * p.r) * go +
        sin(t * 1.15) * .05 * (1 - go);
    return (hand, (sway + p.lean * .6) * (1 - .7 * p.raise));
  }

  /// The middle of the lantern glass, in local units, the right way round
  /// for [yaw]: for the scene's light map, and for the fire it passes on.
  static Offset lanternAt(
    double phase,
    double go,
    double t, {
    double speed = 0,
    double yaw = 1,
    double raise = 0,
  }) {
    final p = _pose(phase, go, t, speed, yaw, raise);
    final (hand, swing) = _lantern(p, go, t);
    final g = hand + Offset(-sin(swing) * 4.7, cos(swing) * 4.7);
    return Offset(g.dx * _flip(yaw), g.dy);
  }

  /// Facing, and a little narrower half way round a turn.
  static double _flip(double yaw) =>
      (yaw >= 0 ? 1 : -1) * (.88 + .12 * yaw.abs());

  /// The wanderer. [go] is 0 standing to 1 on the move, at [speed] (local
  /// units a second). [yaw]: 1 facing right, -1 left, between them turning
  /// through a front view. [raise]: the lantern held up (0..1). [halo]:
  /// only the soft glow of the lantern (drawn once, outside any rim-light
  /// pass); otherwise everything but the glow.
  static void draw(
    Canvas c,
    double phase,
    double go,
    double t, {
    double speed = 0,
    double yaw = 1,
    double raise = 0,
    bool halo = false,
    Color lantern = const Color(0xFFFFB662),
  }) {
    c.save();
    c.scale(_flip(yaw), 1);
    final p = _pose(phase, go, t, speed, yaw, raise);
    final (hand, swing) = _lantern(p, go, t);

    if (halo) {
      final g = hand + Offset(-sin(swing) * 4.7, cos(swing) * 4.7);
      final r = 11 + 3 * p.raise;
      _halo.shader = Gradient.radial(g, r, [
        lantern.withValues(alpha: .55 + .2 * p.raise),
        lantern.withValues(alpha: 0),
      ]);
      c.drawCircle(g, r, _halo);
      c.restore();
      return;
    }

    final hip = Offset(0, _hipY - p.bob);
    _leg(c, hip + const Offset(-1, 0), p.footB, p.tiltB, p.side);
    _leg(c, hip + const Offset(1, 0), p.footA, p.tiltA, p.side);

    // Cape and hood lean and bob with the body.
    c.save();
    c.translate(0, -p.bob - p.breath);
    c.translate(0, _hipY);
    c.rotate(p.lean);
    c.translate(0, -_hipY);
    _cape(c, p, go, t);
    _hood(c, p, t);
    c.restore();

    _arm(c, p, hand);
    _lanternDraw(c, hand, swing, t, lantern);
    c.restore();
  }

  /// A leg from [hip] to the boot at [foot] (its sole on the ground at
  /// lift 0), the knee bending forward. [side]: 1 seen from the side, 0
  /// from the front (the boot is shorter).
  static void _leg(
    Canvas c,
    Offset hip,
    Offset foot,
    double tilt,
    double side,
  ) {
    final ankle = foot + const Offset(0, -_ankle);
    final v = ankle - hip;
    final d = v.distance;
    Offset knee;
    if (d >= _thigh + _shin - .01) {
      knee = hip + v * (_thigh / d);
    } else {
      // Two bones: the knee off the line hip–ankle, towards the front.
      final a = (_thigh * _thigh - _shin * _shin + d * d) / (2 * d);
      final h = sqrt(max(0.0, _thigh * _thigh - a * a));
      final n = v / d;
      knee = hip + n * a + Offset(n.dy, -n.dx) * h * side;
    }
    _line.strokeWidth = 3.0;
    c.drawLine(hip, knee, _line);
    _line.strokeWidth = 2.6;
    c.drawLine(knee, ankle, _line);

    // A boot with a small heel; tips about the ball of the foot.
    c.save();
    c.translate(ankle.dx, ankle.dy);
    c.rotate(tilt);
    c.scale(.6 + .4 * side, 1);
    c.drawPath(
      Path()
        ..moveTo(-1.45, -2.7)
        ..lineTo(1.3, -2.7)
        ..lineTo(1.55, -.45)
        ..quadraticBezierTo(3.0, -.15, 3.7, .8)
        ..lineTo(3.6, _ankle)
        ..lineTo(-.3, _ankle)
        ..lineTo(-.55, _ankle - .5)
        ..lineTo(-1.2, _ankle - .5)
        ..lineTo(-1.45, _ankle)
        ..lineTo(-1.75, .2)
        ..close(),
      _ink,
    );
    c.restore();
  }

  /// The cape: from the shoulders to the knees at the front, longer at the
  /// back, streaming back the faster the wanderer goes, and moving a beat
  /// behind the body. From the front, a bell.
  static void _cape(Canvas c, _Pose p, double go, double t) {
    final w = 2 * pi * p.u;
    final flare = p.r + .35 * go;
    final idle = sin(t * 1.3) * .5 * (1 - go);
    // The front edge is pushed by the front knee.
    final push = max(0.0, max(p.footA.dx, p.footB.dx)) * .18;
    final wave = sin(2 * w - 1.2) * (.5 + .7 * p.r) * go;
    final s = p.side;
    Offset m(double fx, double fy, double sx, double sy) =>
        _mix(Offset(fx, fy), Offset(sx, sy), s);

    final back = m(
      -6.5 + idle * .4,
      -12.4,
      -8.2 - 5.5 * flare + wave * .6 + idle,
      -10.6 - 3.4 * flare + wave,
    );
    final mid = m(0, -11.4, -1.4 - flare * 1.2, -11.4 + sin(2 * w) * .6 * go);
    final p0 = m(3.6, -31.2, 3.4, -31.2);
    final c1 = m(6.9, -24, 6.6, -24);
    final p1 = m(6.5 + idle * .3, -12.4, 5.4 + push, -13);
    final c2 = m(3.2, -11.2, 2.4 + push * .5, -11.6);
    final c3 = m(-3.2, -11.2, back.dx * .55, mid.dy + .4);
    final c4 = m(
      -6.9,
      -24,
      -8.6 - 3.2 * flare - wave * .8,
      -21.5 - flare * 1.5,
    );
    final p4 = m(-4.6, -29.2, -4.9, -29.2);
    final c5 = m(-4.0, -31.2, -4.4, -31.4);
    final p5 = m(-2.0, -31.6, -2.2, -31.8);
    c.drawPath(
      Path()
        ..moveTo(p0.dx, p0.dy)
        // Front edge, out over the chest and down to the knee.
        ..quadraticBezierTo(c1.dx, c1.dy, p1.dx, p1.dy)
        // Hem: a soft point at the front, then back to the long tail.
        ..quadraticBezierTo(c2.dx, c2.dy, mid.dx, mid.dy)
        ..quadraticBezierTo(c3.dx, c3.dy, back.dx, back.dy)
        // Back edge, billowing up to the shoulder.
        ..quadraticBezierTo(c4.dx, c4.dy, p4.dx, p4.dy)
        ..quadraticBezierTo(c5.dx, c5.dy, p5.dx, p5.dy)
        ..close(),
      _ink,
    );
  }

  /// The hood: big and round, its peak tipping forward over the eyes. From
  /// the front, the peak stands up in the middle.
  static void _hood(Canvas c, _Pose p, double t) {
    final s = p.side;
    Offset m(double fx, double fy, double sx, double sy) =>
        _mix(Offset(fx, fy), Offset(sx, sy), s);
    final pts = [
      m(-4.4, -30.6, -4.2, -30.6),
      m(-7.6, -33.6, -7.6, -33.6),
      m(-7.4, -38.6, -7.4, -38.6),
      m(-7.0, -45.4, -7.0, -45.2),
      m(-1.6, -47.0, -1.0, -46.6),
      m(-.4, -47.5, 4.2, -47.4),
      m(.3, -48.6, 7.4, -45.2),
      m(1.2, -47.2, 8.6, -44.6),
      m(6.6, -46.2, 7.2, -43.6),
      m(7.4, -39.2, 6.9, -41.8),
      m(7.7, -34.2, 7.3, -36.2),
      m(4.4, -30.6, 5.8, -32.6),
      m(1.5, -30.0, 4.6, -30.6),
      m(-1.5, -30.1, 1.6, -30.2),
    ];
    c.drawPath(
      Path()
        ..moveTo(pts[0].dx, pts[0].dy)
        ..quadraticBezierTo(pts[1].dx, pts[1].dy, pts[2].dx, pts[2].dy)
        ..quadraticBezierTo(pts[3].dx, pts[3].dy, pts[4].dx, pts[4].dy)
        ..quadraticBezierTo(pts[5].dx, pts[5].dy, pts[6].dx, pts[6].dy)
        // The peak.
        ..lineTo(pts[7].dx, pts[7].dy)
        ..quadraticBezierTo(pts[8].dx, pts[8].dy, pts[9].dx, pts[9].dy)
        ..quadraticBezierTo(pts[10].dx, pts[10].dy, pts[11].dx, pts[11].dy)
        ..quadraticBezierTo(pts[12].dx, pts[12].dy, pts[13].dx, pts[13].dy)
        ..close(),
      _ink,
    );

    // Eyes: from the side the near one larger, the far one narrower by the
    // edge of the hood (three quarters to the front); from the front a
    // pair. They blink now and then (twice, sometimes) and every so often
    // glance back. Holding the lantern up, they look up at it a little.
    final bt = t % 5.1;
    final blink = bt < .11 || (t % 15.3 > 10.2 && bt > .24 && bt < .33)
        ? .12
        : 1.0;
    final lt = t % 11;
    final look = lt > 7 && lt < 8.6
        ? -sin(pi * (lt - 7) / 1.6).clamp(0.0, 1.0) * 1.1 * (1 - p.raise)
        : 0.0;
    final eyeY = -38.4 - .7 * p.raise;
    final eyes = [
      (m(-1.8, 0, 2.6, 0).dx, 2.3, 3.0),
      (m(1.8, 0, 5.3, 0).dx, 2.3 + (1.6 - 2.3) * s, 3.0 + (2.7 - 3.0) * s),
    ];
    for (final (x, wd, ht) in eyes) {
      final r = Rect.fromCenter(
        center: Offset(x + look + .5 * p.raise, eyeY),
        width: wd,
        height: ht * blink,
      );
      _eyeGlow.color = Pal.eyes.withValues(alpha: .55);
      c.drawOval(r.inflate(1.2), _eyeGlow);
      c.drawOval(r, _eyes);
    }
  }

  /// The arm out from under the cape to the lantern.
  static void _arm(Canvas c, _Pose p, Offset hand) {
    final shoulder = _body(
      p,
      _mix(const Offset(2.2, -25.8), const Offset(3.6, -25.4), p.side),
    );
    final bend = (1 - p.raise) * .9 * p.side;
    final elbow = Offset.lerp(shoulder, hand, .5)! + Offset(bend, .4 * p.raise);
    _line.strokeWidth = 2.4;
    c.drawLine(shoulder, elbow, _line);
    _line.strokeWidth = 2;
    c.drawLine(elbow, hand, _line);
    c.drawCircle(hand, 1.25, _ink);
  }

  /// The lantern, hanging from the hand by its bail and swinging.
  static void _lanternDraw(
    Canvas c,
    Offset hand,
    double swing,
    double t,
    Color glow,
  ) {
    c.save();
    c.translate(hand.dx, hand.dy);
    c.rotate(swing);
    _line.strokeWidth = .7;
    c.drawPath(
      Path()
        ..moveTo(-1.6, 2.4)
        ..quadraticBezierTo(0, -.6, 1.6, 2.4),
      _line,
    );
    // Cap, glass, base.
    c.drawPath(
      Path()
        ..moveTo(-1.1, 1.9)
        ..lineTo(1.1, 1.9)
        ..lineTo(2.3, 2.9)
        ..lineTo(-2.3, 2.9)
        ..close(),
      _ink,
    );
    _emis.color = glow;
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-1.9, 2.8, 3.8, 3.8),
        const Radius.circular(.7),
      ),
      _emis,
    );
    _emis.color = const Color(0xFFFFF0C8);
    c.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 4.8),
        width: 1.1,
        height: 1.8 + .35 * sin(t * 11),
      ),
      _emis,
    );
    _line.strokeWidth = .45;
    c.drawLine(const Offset(0, 2.8), const Offset(0, 6.6), _line);
    c.drawRect(const Rect.fromLTWH(-2.2, 6.5, 4.4, 1.1), _ink);
    c.restore();
  }
}

class _Pose {
  const _Pose({
    required this.r,
    required this.u,
    required this.side,
    required this.raise,
    required this.bob,
    required this.breath,
    required this.lean,
    required this.footA,
    required this.tiltA,
    required this.footB,
    required this.tiltB,
  });

  /// How run-like (0..1), where in the two-step cycle (0..1), how much seen
  /// from the side (0 front .. 1 side), how far the lantern is held up.
  final double r, u, side, raise;
  final double bob, breath, lean;
  final Offset footA, footB;
  final double tiltA, tiltB;
}
