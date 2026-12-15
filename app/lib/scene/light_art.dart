import 'dart:math';
import 'dart:ui';

import 'palette.dart';

/// Light objects and the character, drawn in code.
///
/// Local coordinates: ground at y = 0, up is negative, about 1 unit = 1 dp on
/// a 390 dp wide phone. The caller scales. The character is ~44 units tall;
/// objects are sized against it.
class LightArt {
  LightArt._();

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

  /// [emis] is the glowing colour, [a] its strength (0 while unlit, 1 lit).
  /// [dim]: filtered out; hot white cores are not drawn.
  static void draw(
    Canvas c,
    String id,
    double t,
    Color emis,
    double a, {
    bool dim = false,
  }) {
    void e([double k = 1]) =>
        _emis.color = emis.withValues(alpha: (k * a).clamp(0, 1));
    Color hot(Color col) => dim ? emis : col;
    final f = 1 + .12 * sin(t * 13) + .08 * sin(t * 7.3);
    final sway = sin(t * 5.1) * .9 + sin(t * 8.7) * .5;

    switch (id) {
      case 'lamp':
        // Forged lamp post: stepped base, tapered post, glass cage, curved cap.
        c.drawPath(
          _poly([-7, 0, 7, 0, 5, -3, 3, -3, 2.5, -6, -2.5, -6, -3, -3, -5, -3]),
          _ink,
        );
        c.drawPath(_poly([-1.7, -6, 1.7, -6, 1.1, -50, -1.1, -50]), _ink);
        c.drawRect(const Rect.fromLTWH(-3.5, -52, 7, 2), _ink);
        _stroke(c, .9, [-1.1, -45, -4.5, -51]);
        _stroke(c, .9, [1.1, -45, 4.5, -51]);
        e();
        c.drawRect(const Rect.fromLTWH(-4.2, -63, 8.4, 11), _emis);
        _emis.color = hot(const Color(0xFFFFF4D8)).withValues(alpha: a);
        c.drawOval(
          Rect.fromCenter(
            center: const Offset(0, -57),
            width: 3,
            height: 4.4 * f,
          ),
          _emis,
        );
        _line.strokeWidth = 1.1;
        c.drawRect(const Rect.fromLTWH(-4.6, -63.4, 9.2, 11.8), _line);
        _stroke(c, .6, [0, -63, 0, -52]);
        c.drawPath(
          Path()
            ..moveTo(-8.5, -63)
            ..quadraticBezierTo(-5, -64, -3, -68)
            ..lineTo(0, -71)
            ..lineTo(3, -68)
            ..quadraticBezierTo(5, -64, 8.5, -63)
            ..close(),
          _ink,
        );
        c.drawCircle(const Offset(0, -72.5), 1.4, _ink);

      case 'lantern':
        // A bent wooden crook with a lantern hanging from the hook.
        _line.strokeWidth = 3.4;
        c.drawPath(
          Path()
            ..moveTo(-26, 2)
            ..quadraticBezierTo(-27, -50, -24, -92)
            ..quadraticBezierTo(-20, -104, -6, -102)
            ..quadraticBezierTo(-1, -101, 0, -96),
          _line,
        );
        _stroke(c, 2, [-26, 0, -31, 2]);
        _stroke(c, 2, [-26, 0, -21, 2]);
        c.save();
        c.translate(0, -96);
        c.rotate(sin(t * 1.6) * .08);
        _stroke(c, .8, [0, 0, 0, 8]);
        _line.strokeWidth = 1;
        c.drawCircle(const Offset(0, 9.5), 1.6, _line);
        c.drawPath(_poly([-3, 11, 3, 11, 5.5, 14, -5.5, 14]), _ink);
        e();
        c.drawRect(const Rect.fromLTWH(-4.2, 14, 8.4, 11), _emis);
        _emis.color = hot(const Color(0xFFFFF0C8)).withValues(alpha: a);
        c.drawOval(
          Rect.fromCenter(
            center: const Offset(0, 20),
            width: 2.6,
            height: 4 * f,
          ),
          _emis,
        );
        _stroke(c, .8, [-4.4, 14, -4.4, 25]);
        _stroke(c, .8, [4.4, 14, 4.4, 25]);
        _stroke(c, .6, [-1.5, 14, -1.5, 25]);
        _stroke(c, .6, [1.5, 14, 1.5, 25]);
        c.drawPath(_poly([-5.5, 25, 5.5, 25, 4, 27.5, -4, 27.5]), _ink);
        c.restore();

      case 'torch':
        // A stake driven in at a slight angle, wrapped head, living flame.
        c.save();
        c.rotate(.06);
        c.drawPath(_poly([-1.6, 1, 1.6, 1, 1.2, -36, -1.2, -36]), _ink);
        c.drawPath(_poly([-2.8, -36, 2.8, -36, 3.2, -44, -3.2, -44]), _ink);
        _emisLine
          ..strokeWidth = .7
          ..color = emis.withValues(alpha: .4 * a);
        c.drawLine(const Offset(-2.8, -38), const Offset(2.8, -40), _emisLine);
        c.drawLine(const Offset(-2.8, -41), const Offset(2.8, -43), _emisLine);
        e();
        c.drawPath(_flame(0, -43, 7.5, 15 * f, sway), _emis);
        _emis.color = hot(const Color(0xFFFFE9B0)).withValues(alpha: a);
        c.drawPath(_flame(0, -43.5, 3.6, 8 * f, sway * .6), _emis);
        c.restore();

      case 'campfire':
        // Log seat, ring of stones, a teepee of sticks, three tongues of flame.
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-38, -6, 17, 6),
            const Radius.circular(3),
          ),
          _ink,
        );
        _stroke(c, 1.2, [-24, -5, -22, -9]);
        e();
        c.drawPath(_flame(-4, -2, 6, 11 * f, sway * .7), _emis);
        c.drawPath(_flame(4, -2, 6, 10 * (2 - f), -sway * .7), _emis);
        c.drawPath(_flame(0, -2, 8, 17 * f, sway), _emis);
        _emis.color = hot(const Color(0xFFFFE6AA)).withValues(alpha: a);
        c.drawPath(_flame(0, -2, 4, 8 * f, sway * .5), _emis);
        _stroke(c, 2.2, [-9, 0, 1, -12]);
        _stroke(c, 2.2, [9, 0, -1, -12]);
        _stroke(c, 2.2, [-1, 0, 0, -13]);
        for (final s in const [
          (-14.0, 4.6),
          (-9.0, 5.2),
          (-3.0, 4.8),
          (3.0, 5.0),
          (9.0, 5.4),
          (14.0, 4.4),
        ]) {
          c.drawOval(
            Rect.fromCenter(
              center: Offset(s.$1, -1.2),
              width: s.$2 + 1,
              height: 4,
            ),
            _ink,
          );
        }

      case 'candle':
        // A stump with roots, a jar on it, a candle inside.
        c.drawPath(
          _poly([-14, 1, -9, -2, -8, -13, 8, -13, 9, -2, 15, 1]),
          _ink,
        );
        _stroke(c, .7, [-5, -13, -4, -15]);
        _emisLine
          ..strokeWidth = 1
          ..color = emis.withValues(alpha: .6 * a);
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4.5, -27, 9, 14),
            const Radius.circular(2),
          ),
          _emisLine,
        );
        e(.18);
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4.5, -27, 9, 14),
            const Radius.circular(2),
          ),
          _emis,
        );
        c.drawRect(const Rect.fromLTWH(-5, -29, 10, 2.4), _ink);
        e();
        c.drawRect(const Rect.fromLTWH(-1.6, -20, 3.2, 7), _emis);
        _emis.color = hot(const Color(0xFFFFF1CC)).withValues(alpha: a);
        c.drawPath(_flame(0, -20.5, 2.4, 5 * f, sway * .3), _emis);

      case 'fireflies':
        // Reeds and two cattails; fireflies drifting through them.
        for (var i = 0; i < 7; i++) {
          final x = -12.0 + i * 4;
          final h = 18.0 + (i * 37 % 13);
          final lean = (i - 3) * 1.6 + sin(t * 1.1 + i) * .8;
          _line.strokeWidth = 1.2;
          c.drawPath(
            Path()
              ..moveTo(x, 1)
              ..quadraticBezierTo(x + lean * .3, -h * .5, x + lean, -h),
            _line,
          );
          if (i == 2 || i == 5) {
            c.drawOval(
              Rect.fromCenter(
                center: Offset(x + lean * .95, -h + 3),
                width: 2.6,
                height: 7,
              ),
              _ink,
            );
          }
        }
        for (var i = 0; i < 10; i++) {
          e(.35 + .65 * (.5 + .5 * sin(t * 2.2 + i * 1.7)));
          c.drawCircle(
            Offset(
              sin(t * .6 + i * 1.9) * 22,
              -26 + cos(t * .8 + i * 2.3) * 13,
            ),
            1.4,
            _emis,
          );
        }

      case 'mushrooms':
        // A fallen root, with a cluster of glowing caps growing from it.
        c.drawPath(
          _poly([
            -20,
            1,
            -18,
            -5,
            -8,
            -7,
            6,
            -6,
            16,
            -4,
            19,
            -7,
            20,
            -3,
            18,
            1,
          ]),
          _ink,
        );
        for (final m in const [
          (-10.0, 11.0, 4.5, -1.0),
          (-3.0, 17.0, 6.5, .8),
          (5.0, 12.0, 5.0, 1.5),
          (11.0, 8.0, 3.2, 2.0),
        ]) {
          final x = m.$1, h = m.$2, r = m.$3, lean = m.$4;
          _line.strokeWidth = 1.8;
          c.drawPath(
            Path()
              ..moveTo(x, -5)
              ..quadraticBezierTo(x + lean * .2, -h * .6, x + lean, -h),
            _line,
          );
          e();
          final cx = x + lean;
          c.drawPath(
            Path()
              ..moveTo(cx - r, -h + .5)
              ..quadraticBezierTo(cx - r * .9, -h - r * 1.15, cx, -h - r * 1.05)
              ..quadraticBezierTo(cx + r * .9, -h - r * 1.15, cx + r, -h + .5)
              ..quadraticBezierTo(cx, -h - r * .15, cx - r, -h + .5)
              ..close(),
            _emis,
          );
        }

      case 'moss':
        // A fallen log, broken at one end, moss glowing along its back.
        c.drawPath(
          _poly([
            -24,
            1,
            -24,
            -9,
            -21,
            -11,
            -18,
            -9.5,
            -15,
            -12,
            12,
            -11,
            18,
            -9,
            21,
            -10,
            22,
            -6,
            21,
            -2,
            22,
            1,
          ]),
          _ink,
        );
        _stroke(c, 1.6, [4, -11, 8, -19]);
        _stroke(c, 1, [7, -17, 10, -19]);
        for (var i = 0; i < 18; i++) {
          final x = -20 + i * 2.3;
          final y = -11.5 + sin(i * 1.3) * .6;
          e(.55 + .45 * sin(t * 1.3 + i * .7));
          c.drawOval(
            Rect.fromCenter(center: Offset(x, y), width: 2.6, height: 1.6),
            _emis,
          );
          if (i % 4 == 1) {
            c.drawOval(
              Rect.fromCenter(
                center: Offset(x + 1, y + 3 + (i % 3)),
                width: 1.6,
                height: 2.4,
              ),
              _emis,
            );
          }
        }

      case 'tent':
        // A-frame tent, guy ropes and pegs, light through the fabric, open door.
        _stroke(c, .6, [-1, -27, -33, 0]);
        _stroke(c, .6, [1, -27, 33, 0]);
        _stroke(c, 1.2, [-33, 0, -34, -3]);
        _stroke(c, 1.2, [33, 0, 34, -3]);
        c.drawPath(_poly([-23, 0, -1, -27, 1, -27, 23, 0]), _ink);
        _stroke(c, 1.3, [0, -27, 0, -31]);
        e(.28);
        c.drawPath(_poly([-19, -1, 0, -24, 19, -1]), _emis);
        e(.95);
        c.drawPath(_poly([-8, 0, 0, -19, 8, 0]), _emis);
        c.drawPath(_poly([0, -19, 8, 0, 3.5, 0, 1, -10]), _ink);
        c.drawPath(_poly([-23, 0, -1, -27, 0, -24, -20, 0]), _ink);

      case 'shrine':
        // A small roofed box on a post, candles inside; a cairn beside it.
        c.drawPath(_poly([-2, 0, 2, 0, 1.5, -15, -1.5, -15]), _ink);
        c.drawRect(const Rect.fromLTWH(-10, -31, 20, 16), _ink);
        e(.35);
        c.drawRect(const Rect.fromLTWH(-7, -28, 14, 11), _emis);
        for (var i = 0; i < 3; i++) {
          final x = -4.0 + i * 4;
          final lift = i == 1 ? 2.0 : 0.0;
          e(.95);
          c.drawRect(Rect.fromLTWH(x - .9, -21 - lift, 1.8, 4 + lift), _emis);
          c.drawPath(
            _flame(
              x,
              -21.5 - lift,
              1.8,
              3.6 * (1 + .15 * sin(t * 11 + i)),
              sway * .2,
            ),
            _emis,
          );
        }
        c.drawPath(
          Path()
            ..moveTo(-15, -30)
            ..quadraticBezierTo(-9, -31, -6, -36)
            ..lineTo(0, -40)
            ..lineTo(6, -36)
            ..quadraticBezierTo(9, -31, 15, -30)
            ..close(),
          _ink,
        );
        for (final s in const [
          (18.0, -2.0, 9.0, 4.5),
          (18.5, -5.8, 7.0, 3.6),
          (18.0, -9.0, 5.0, 3.0),
        ]) {
          c.drawOval(
            Rect.fromCenter(
              center: Offset(s.$1, s.$2),
              width: s.$3,
              height: s.$4,
            ),
            _ink,
          );
        }

      case 'stone':
        // A standing stone, faceted, with runes and small stones at its foot.
        c.drawPath(
          _poly([-8, 1, -10, -18, -8, -36, -2, -46, 5, -43, 9, -26, 8, 1]),
          _ink,
        );
        for (final s in const [(-14.0, 3.5), (13.0, 2.8), (16.5, 2.0)]) {
          c.drawOval(
            Rect.fromCenter(
              center: Offset(s.$1, -s.$2 * .5),
              width: s.$2 * 2.2,
              height: s.$2 * 1.4,
            ),
            _ink,
          );
        }
        _emisLine
          ..strokeWidth = 1.3
          ..color = emis.withValues(
            alpha: (a * (.7 + .3 * sin(t * 1.1))).clamp(0, 1),
          );
        c.drawPath(
          Path()
            ..moveTo(-2, -38)
            ..lineTo(1.5, -34)
            ..lineTo(-2, -30)
            ..moveTo(1, -27)
            ..lineTo(1, -20)
            ..moveTo(-2.5, -23)
            ..lineTo(1, -20)
            ..moveTo(-2.5, -15)
            ..lineTo(2, -15)
            ..moveTo(-1, -12)
            ..lineTo(1, -8),
          _emisLine,
        );

      case 'cabin':
        // Log cabin: overhanging roof, chimney with smoke, two lit windows, a door.
        c.drawRect(const Rect.fromLTWH(12, -52, 6, 16), _ink);
        c.drawRect(const Rect.fromLTWH(-25, -28, 46, 28), _ink);
        c.drawPath(
          _poly([-33, -25, -2, -50, 29, -25, 27, -23, -2, -46, -31, -23]),
          _ink,
        );
        c.drawPath(_poly([-31, -24, -2, -47, 27, -24]), _ink);
        for (var i = 0; i < 3; i++) {
          final st = (t * .25 + i / 3) % 1;
          final p = Paint()
            ..color = Pal.snow.withValues(
              alpha: (.22 * (1 - st) * a).clamp(0, 1),
            );
          c.drawCircle(
            Offset(15 + sin(st * 5 + i) * 3 + st * 8, -54 - st * 26),
            2 + st * 4,
            p,
          );
        }
        e();
        c.drawRect(const Rect.fromLTWH(-20, -21, 11, 10), _emis);
        e(.75);
        c.drawRect(const Rect.fromLTWH(9, -21, 8, 9), _emis);
        _stroke(c, 1.1, [-14.5, -21, -14.5, -11]);
        _stroke(c, 1.1, [-20, -16, -9, -16]);
        _stroke(c, 1, [13, -21, 13, -12]);
        e(.5);
        c.drawRect(const Rect.fromLTWH(-3, -19, 1, 19), _emis);
        c.drawRect(const Rect.fromLTWH(-2, -19, 8, 19), _ink);
        _stroke(c, 1.6, [-27, 0, -27, -26]);
        _stroke(c, 1.6, [23, 0, 23, -26]);
    }
  }

  static final _char = Paint()..color = Pal.char;
  static final _charLine = Paint()
    ..color = Pal.char
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final _eyes = Paint()..color = Pal.eyes;
  static final _eyeGlow = Paint()
    ..blendMode = BlendMode.plus
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2)
    ..color = Pal.eyes.withValues(alpha: .45);

  /// Placeholder character until the bought walk cycle: a small Limbo-like
  /// silhouette with a big head, a tuft of hair, shorts and thin legs. Only
  /// the eyes are lit. [face] is 1 (right) or -1 (left).
  static void character(
    Canvas c,
    double phase,
    bool walking,
    double t, {
    double face = 1,
  }) {
    c.save();
    c.scale(face, 1);
    final bob = walking ? sin(phase * 2).abs() * 1.1 : sin(t * 1.8) * .3;
    final s = walking ? sin(phase) : 0.0;

    // Legs: thigh + shin, the knee lifts on the back stroke.
    void leg(double hipX, double sw) {
      final knee = Offset(hipX + sw * 3.2, -6.5 - (sw < 0 ? -sw * 1.2 : 0));
      final foot = Offset(hipX + sw * 5, sw < 0 ? -sw * 1.6 : 0);
      _charLine.strokeWidth = 2.3;
      c.drawPath(
        Path()
          ..moveTo(hipX, -12)
          ..lineTo(knee.dx, knee.dy)
          ..lineTo(foot.dx, foot.dy),
        _charLine,
      );
      c.drawOval(
        Rect.fromCenter(center: foot.translate(1, -.4), width: 4, height: 1.8),
        _char,
      );
    }

    leg(-1.3, s);
    leg(1.3, -s);

    c.save();
    c.translate(0, -bob);
    // Shorts and shirt.
    c.drawPath(
      _poly([
        -4.2,
        -16,
        4.2,
        -16,
        4.6,
        -11,
        .6,
        -11,
        0,
        -12.5,
        -.6,
        -11,
        -4.6,
        -11,
      ]),
      _char,
    );
    c.drawPath(_poly([-3.6, -27, 3.6, -27, 4.6, -15, -4.6, -15]), _char);
    // Arms swing opposite the legs.
    _charLine.strokeWidth = 2;
    for (final side in const [-1.0, 1.0]) {
      final sw = -s * side;
      c.drawPath(
        Path()
          ..moveTo(side * 3.4, -25.5)
          ..quadraticBezierTo(
            side * 4.6 + sw * 1.5,
            -21,
            side * 4 + sw * 3.5,
            -16.5,
          ),
        _charLine,
      );
    }
    // Neck and head: big, slightly wider than tall.
    c.drawRect(const Rect.fromLTWH(-1.2, -29.5, 2.4, 3), _char);
    c.drawPath(
      Path()
        ..moveTo(-6.5, -35)
        ..quadraticBezierTo(-7, -42.5, 0, -43)
        ..quadraticBezierTo(7.5, -43, 7.4, -35)
        ..quadraticBezierTo(7.4, -28.5, 1.5, -28.5)
        ..quadraticBezierTo(-6.2, -28.5, -6.5, -35)
        ..close(),
      _char,
    );
    // Hair: one swept tuft, up and back.
    c.drawPath(
      Path()
        ..moveTo(-6, -39.5)
        ..quadraticBezierTo(-5, -44, -1, -44.2)
        ..quadraticBezierTo(-3.5, -47, -6.5, -47.5)
        ..quadraticBezierTo(1, -48.5, 4, -44)
        ..quadraticBezierTo(6.5, -43, 7, -39)
        ..close(),
      _char,
    );
    // Eyes, blinking now and then.
    final blink = (t % 4.3) < .12 ? .15 : 1.0;
    for (final x in const [-1.3, 4.0]) {
      final r = Rect.fromCenter(
        center: Offset(x, -35.5),
        width: 2.5,
        height: 3 * blink,
      );
      c.drawOval(r.inflate(1.8), _eyeGlow);
      c.drawOval(r, _eyes);
    }
    c.restore();
    c.restore();
  }
}
