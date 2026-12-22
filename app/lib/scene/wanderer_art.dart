import 'dart:math';
import 'dart:ui';

import 'palette.dart';

/// The wanderer: a pilgrim in a hooded cloak, a staff in the front hand and
/// a small lantern hanging from its crook. The fire it carries is the fire it
/// leaves on the trail. Only the eyes and the lantern glow.
///
/// Local coordinates: feet on the ground at y = 0, up is negative, facing
/// right; about 50 units tall to the top of the hood. The caller scales and
/// flips.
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
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6)
    ..color = Pal.eyes.withValues(alpha: .4);
  static final _emis = Paint();
  static final _halo = Paint()..blendMode = BlendMode.plus;

  /// Body bob and stride for this moment of the walk.
  static (double bob, double s) _gait(double phase, bool walking, double t) => (
    walking ? sin(phase * 2).abs() * 1.0 : sin(t * 1.8) * .3,
    walking ? sin(phase) : 0.0,
  );

  /// Where the hand holds the staff, and the staff's foot.
  static (Offset hand, Offset foot) _staff(double s, double bob) {
    final hand = Offset(6.4 + s * .8, -23.5 - bob);
    // Walking, the staff swings forward and plants with the stride.
    final foot = Offset(9.5 + s * 3.5, .5);
    return (hand, foot);
  }

  /// The top of the staff, where the crook starts.
  static Offset _staffTop(Offset hand, Offset foot) {
    final d = hand - foot;
    return hand + d / d.distance * 27;
  }

  /// Where the lantern hangs (its ring), in local units.
  static Offset _hook(Offset top) => top + const Offset(3.4, 1.6);

  /// The middle of the lantern glass, in local units (facing right): for the
  /// scene's light map.
  static Offset lanternAt(double phase, bool walking, double t) {
    final (bob, s) = _gait(phase, walking, t);
    final (hand, foot) = _staff(s, bob);
    return _hook(_staffTop(hand, foot)) + const Offset(0, 4.2);
  }

  /// The wanderer. [face] is 1 (right) or -1 (left). [halo]: only the soft
  /// glow of the lantern (drawn once, outside any rim-light pass); otherwise
  /// everything but the glow.
  static void draw(
    Canvas c,
    double phase,
    bool walking,
    double t, {
    double face = 1,
    bool halo = false,
    Color lantern = const Color(0xFFFFB662),
  }) {
    c.save();
    c.scale(face, 1);
    final (bob, s) = _gait(phase, walking, t);
    final (hand, foot) = _staff(s, bob);
    final top = _staffTop(hand, foot);
    final hook = _hook(top);
    final swing = walking ? -s * .18 : sin(t * 1.2) * .04;

    if (halo) {
      final g = hook + Offset(sin(swing) * -4.2, 4.2);
      _halo.shader = Gradient.radial(g, 9, [
        lantern.withValues(alpha: .5),
        lantern.withValues(alpha: 0),
      ]);
      c.drawCircle(g, 9, _halo);
      c.restore();
      return;
    }

    // Legs below the hem: shin and boot, the knee lifting on the back stroke.
    void leg(double hipX, double sw) {
      final knee = Offset(hipX + sw * 3, -6.8 - (sw < 0 ? -sw * 1.2 : 0));
      final boot = Offset(hipX + sw * 4.6, sw < 0 ? -sw * 1.6 : 0);
      _line.strokeWidth = 2.1;
      c.drawPath(
        Path()
          ..moveTo(hipX, -14)
          ..lineTo(knee.dx, knee.dy)
          ..lineTo(boot.dx, boot.dy),
        _line,
      );
      c.drawPath(
        Path()
          ..moveTo(boot.dx - 1.4, boot.dy - 1.6)
          ..lineTo(boot.dx + 1.6, boot.dy - 1.4)
          ..quadraticBezierTo(boot.dx + 3.2, boot.dy - .9, boot.dx + 3, boot.dy)
          ..lineTo(boot.dx - 1.6, boot.dy)
          ..close(),
        _ink,
      );
    }

    leg(-1.1, s);
    leg(1.1, -s);

    c.save();
    c.translate(0, -bob);
    // The cloak trails behind as the wanderer walks.
    final trail = walking ? 1.4 + .9 * sin(phase * 2) : .4 * sin(t * 1.3);
    final hemBack = Offset(-6.4 - trail, -12 + trail * .25);
    final hemFront = Offset(5.2 + s * .5, -12.8);
    c.drawPath(
      Path()
        ..moveTo(-3.4, -31)
        ..quadraticBezierTo(-5, -22, hemBack.dx, hemBack.dy)
        ..quadraticBezierTo(-.5, -10.6, hemFront.dx, hemFront.dy)
        ..quadraticBezierTo(4.6, -22, 3.4, -31)
        ..quadraticBezierTo(0, -32.6, -3.4, -31)
        ..close(),
      _ink,
    );
    // Hood: deep, with a point falling down the back.
    c.drawPath(
      Path()
        ..moveTo(-3.6, -30.5)
        ..quadraticBezierTo(-4.9, -35.5, -4.4, -39.4)
        ..quadraticBezierTo(-3.4, -43.8, .9, -43.8)
        ..quadraticBezierTo(5, -43.5, 5.3, -39.2)
        ..quadraticBezierTo(6, -35.8, 4.6, -32.8)
        ..lineTo(3, -30.4)
        ..close(),
      _ink,
    );
    c.drawPath(
      Path()
        ..moveTo(-3.6, -41.4)
        ..quadraticBezierTo(-6.8 - trail * .4, -39.4, -6.8 - trail * .8, -32.4)
        ..quadraticBezierTo(-5.4, -35.8, -4.3, -36.8)
        ..close(),
      _ink,
    );
    // Eyes in the shadow of the hood, blinking now and then.
    final blink = (t % 4.3) < .12 ? .15 : 1.0;
    for (final x in const [2.1, 4.2]) {
      final r = Rect.fromCenter(
        center: Offset(x, -37.8),
        width: 1.7,
        height: 2.1 * blink,
      );
      c.drawOval(r.inflate(1.4), _eyeGlow);
      c.drawOval(r, _eyes);
    }
    c.restore();

    // Front arm: sleeve to the elbow, then forearm to the staff.
    final elbow = Offset(3.6 + s * .4, -25.8 - bob);
    _line.strokeWidth = 3;
    c.drawLine(Offset(2.2, -29 - bob), elbow, _line);
    _line.strokeWidth = 2;
    c.drawLine(elbow, hand, _line);

    // Staff with a crook at the top.
    _line.strokeWidth = 1.2;
    c.drawPath(
      Path()
        ..moveTo(foot.dx, foot.dy)
        ..lineTo(top.dx, top.dy)
        ..quadraticBezierTo(top.dx + .6, top.dy - 3, hook.dx, hook.dy - 1.2)
        ..lineTo(hook.dx, hook.dy),
      _line,
    );

    // The lantern, swinging from the crook.
    c.save();
    c.translate(hook.dx, hook.dy);
    c.rotate(swing);
    _line.strokeWidth = .7;
    c.drawCircle(const Offset(0, .8), .8, _line);
    c.drawPath(
      Path()
        ..moveTo(-1.2, 1.6)
        ..lineTo(1.2, 1.6)
        ..lineTo(2, 2.6)
        ..lineTo(-2, 2.6)
        ..close(),
      _ink,
    );
    _emis.color = lantern;
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-1.7, 2.5, 3.4, 3.6),
        const Radius.circular(.8),
      ),
      _emis,
    );
    _emis.color = const Color(0xFFFFF0C8);
    c.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 4.4),
        width: 1,
        height: 1.6 + .3 * sin(t * 11),
      ),
      _emis,
    );
    c.drawRect(const Rect.fromLTWH(-2, 6, 4, 1), _ink);
    c.restore();

    c.restore();
  }
}
