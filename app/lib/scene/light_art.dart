import 'dart:math';
import 'dart:ui';

import 'nature_art.dart';
import 'pilgrim_art.dart';
import 'palette.dart';

/// Light objects, drawn in code (the wanderer is in wanderer_art.dart).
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
    if (PilgrimArt.ids.contains(id)) {
      PilgrimArt.draw(c, id, t, emis, a, hot);
      return;
    }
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

      case 'fireflies':
        NatureArt.fireflies(c, t, emis, a);

      case 'mushrooms':
        NatureArt.mushrooms(c, t, emis, a);

      case 'moss':
        NatureArt.moss(c, t, emis, a);

      case 'flowers':
        NatureArt.flowers(c, t, emis, a);

      case 'wisp':
        NatureArt.wisp(c, t, emis, a);

      case 'hollow':
        NatureArt.hollow(c, t, emis, a);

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
    }
  }
}
