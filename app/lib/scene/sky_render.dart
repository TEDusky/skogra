part of 'skogsra_game.dart';

/// What is drawn in screen space, unzoomed: the sky, its stars and clouds,
/// the clock (the moon of this sky), and the vignette and arrows on top.
extension _SkyRender on SkogsraGame {
  /// Flat Alto-like clouds: a long base with a hump on top, pale against the
  /// sky. Each has its own vertical parallax, so on the way down they pass at
  /// different speeds.
  void _cloudsDraw(Canvas c, List<Color> sky) {
    final paint = Paint();
    // The horizon colour: the same aerial-perspective rule as the far layers.
    final tint = mixColor(sky[2], const Color(0xFFFFFFFF), .06);
    for (final cl in _clouds) {
      final y = cl.y * h - camY * trailTop * cl.py;
      final cw = cl.w * u, ch = cl.h * u;
      if (y < -ch * 2 || y > h + ch) continue;
      final span = w + cw * 2;
      final x =
          ((cl.x * span + t * cl.drift * u - camX * .03 * cl.py) % span +
                  span) %
              span -
          cw;
      paint.color = tint.withValues(
        alpha: (cl.alpha * 2.4 * (1 - runT * .4)).clamp(0.0, 1.0),
      );
      // Flat, faceted, flat-bottomed: a long low hexagon with a shorter one
      // on top. One path, so the overlap is not doubled.
      final bh = ch * .45, hh = ch * .5, hw = cw * .45;
      final hx = x + cw * cl.hump * .9;
      c.drawPath(
        Path()
          ..moveTo(x, y)
          ..lineTo(x + bh * 1.4, y - bh)
          ..lineTo(x + cw - bh * 1.8, y - bh)
          ..lineTo(x + cw, y)
          ..close()
          ..moveTo(hx, y - bh + 1)
          ..lineTo(hx + hh * 1.1, y - bh - hh)
          ..lineTo(hx + hw - hh * 1.3, y - bh - hh)
          ..lineTo(hx + hw, y - bh + 1)
          ..close(),
        paint,
      );
    }
  }

  void _sky(Canvas c, List<Color> sky) {
    final horizonY = h * woodsLayers[0].base + _layerDy(woodsLayers[0]);
    final topY = -camY * trailTop * .3;
    c.drawRect(
      Offset.zero & Size(w, h),
      Paint()
        ..shader = Gradient.linear(
          Offset(0, topY),
          Offset(0, horizonY),
          [sky[0], sky[1], sky[2]],
          [0, .55, 1],
        ),
    );
    final starP = Paint();
    final starA = .35 + runT * .5;
    for (final s in _stars) {
      final x = ((s.x * w * 1.5 - camX * .02) % w + w) % w;
      final y = s.y * h - camY * trailTop * .25;
      if (y > horizonY) continue;
      starP.color = Pal.star.withValues(
        alpha: (starA * (.55 + .45 * sin(t * 1.2 + s.tw))).clamp(0, 1),
      );
      c.drawCircle(Offset(x, y), s.size * .7 * u, starP);
    }
  }

  /// Where the moon is (in the zoomed woods) and its radius. Each night has
  /// its own place for it, always on the right, over the mountains.
  (Offset, double) _moonPlace() {
    final n = Pal.night;
    final r = w * n.moonR;
    // Rises on the way down: from just under the bottom of the timer view,
    // wherever it hangs over the trail.
    final rest = h * n.moonAt.dy, under = h + r * 1.3;
    return (Offset(w * n.moonAt.dx, under + (rest - under) * camY), r);
  }

  /// The moon, over the far mountains on the right, where their lit faces
  /// look: flat, with a few darker seas, and a cold glow. The furthest
  /// thing there is: it does not move sideways, and up and down less than
  /// the mountains. Drawn with the woods (zoomed with them), behind the
  /// mountains, which may cover it.
  void _moon(Canvas c) {
    final (m, r) = _moonPlace();
    if (m.dy - r * 9 > _view.bottom) return;
    c.drawCircle(
      m,
      r * 9,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = Gradient.radial(
          m,
          r * 9,
          [
            Pal.moon.withValues(alpha: .13),
            Pal.moon.withValues(alpha: .04),
            const Color(0x00000000),
          ],
          [0, .3, 1],
        ),
    );
    c.drawCircle(
      m,
      r * 2,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = Gradient.radial(m, r * 2, [
          Pal.moonDisc.withValues(alpha: .22),
          const Color(0x00000000),
        ]),
    );
    final disc = Path()..addOval(Rect.fromCircle(center: m, radius: r));
    c.drawPath(disc, Paint()..color = Pal.moonDisc);
    c.save();
    c.clipPath(disc);
    final sea = Paint()..color = Pal.moonSea;
    for (final s in _moonSeas) {
      c.drawPath(
        Path()..addPolygon([
          for (final (x, y) in s) m + Offset(x * r, y * r),
        ], true),
        sea,
      );
    }
    c.restore();
  }

  void _clock(Canvas c) {
    final cc = clockCenter, r = clockR;
    if (cc.dy < -r * 2) return;
    // Risen for a moment: smaller, about its middle.
    final lift = _askT;
    if (lift > 0) {
      c.save();
      c.translate(cc.dx, cc.dy);
      c.scale(_clockScale);
      c.translate(-cc.dx, -cc.dy);
    }
    // Halo: the clock is the moon of this sky.
    c.drawCircle(
      cc,
      r * 3,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = Gradient.radial(
          cc,
          r * 3,
          [
            Pal.halo.withValues(alpha: .18),
            Pal.halo.withValues(alpha: .06),
            const Color(0x00000000),
          ],
          [.3, .55, 1],
        ),
    );
    final ui = Paint()..color = Pal.ui;
    final stroke = Paint()
      ..color = Pal.ui
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    stroke.strokeWidth = 2 * u;
    for (var i = 0; i < 28; i++) {
      final a = i / 28 * pi * 2;
      final d = Offset(cos(a), sin(a));
      c.drawLine(cc + d * (r + 15 * u), cc + d * (r + 23 * u), stroke);
    }
    stroke.strokeWidth = 6 * u;
    c.drawCircle(cc, r, stroke);

    if (holdProgress > 0) {
      c.drawArc(
        Rect.fromCircle(center: cc, radius: r),
        -pi / 2,
        pi * 2 * holdProgress,
        false,
        Paint()
          ..color = Pal.hold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * u
          ..strokeCap = StrokeCap.round,
      );
    }

    final fade = runT;
    // Play: gone while running, and while a moment is open (confirm and
    // note leave the ring empty: the box is spent).
    final play = (1 - fade) * (1 - lift);
    if (play > .01) {
      final s = r * .34;
      ui.color = Pal.ui.withValues(alpha: play);
      c.drawPath(
        Path()
          ..moveTo(cc.dx - s * .55, cc.dy - s)
          ..lineTo(cc.dx + s, cc.dy)
          ..lineTo(cc.dx - s * .55, cc.dy + s)
          ..close(),
        ui,
      );
    }
    if (fade > .01) {
      // Empties as a clock's hand goes: from 12, clockwise. What is left
      // runs from the hand on round to 12.
      ui.color = Pal.ui.withValues(alpha: fade);
      c.drawArc(
        Rect.fromCircle(center: cc, radius: r - 11 * u),
        -pi / 2 + pi * 2 * (1 - remaining),
        pi * 2 * remaining,
        true,
        ui,
      );
    }
    if (lift > 0) c.restore();

    // Arming: the length being set, in place of play.
    if (_dialT > .01) {
      _text(
        c,
        '$_dialShown',
        cc - Offset(0, 5 * u),
        34 * u,
        Pal.ui,
        FontWeight.w400,
        0,
        alpha: _dialT,
      );
      _text(
        c,
        'MIN',
        cc + Offset(0, 21 * u),
        10 * u,
        Pal.uiDim,
        FontWeight.w600,
        1.6,
        alpha: _dialT,
      );
    }

    // Below the clock; a moment open over the sky says it for itself.
    final labels = 1 - lift;
    if (labels < .01) return;
    if (!running) {
      _text(
        c,
        'SESSION',
        Offset(cc.dx, cc.dy + r + 44 * u),
        11 * u,
        Pal.uiDim,
        FontWeight.w600,
        1.6,
        alpha: labels,
      );
      _text(
        c,
        lengthLabel,
        Offset(cc.dx, cc.dy + r + 62 * u),
        16 * u,
        Pal.ui,
        FontWeight.w400,
        .5,
        alpha: labels,
      );
      return;
    }
    // Running: the tag where "session" was, what it is for, time left.
    var y = cc.dy + r + 37 * u;
    y += _line(
      c,
      (sessionTag ?? 'focus').toUpperCase(),
      y,
      11 * u,
      Pal.uiDim,
      FontWeight.w600,
      1.6,
      alpha: labels,
    );
    final it = sessionIntention;
    if (it != null) {
      y += 6 * u;
      y += _line(
        c,
        it,
        y,
        15 * u,
        Pal.ui,
        FontWeight.w400,
        .2,
        alpha: labels,
        maxLines: 2,
      );
    }
    _line(
      c,
      timeLeftLabel,
      y + 6 * u,
      16 * u,
      Pal.ui,
      FontWeight.w400,
      .5,
      alpha: labels,
    );
  }

  /// [s] centred on [center], on one line.
  void _text(
    Canvas c,
    String s,
    Offset center,
    double size,
    Color color,
    FontWeight wt,
    double spacing, {
    double alpha = 1,
  }) {
    if (s.isEmpty) return;
    final tp = _painter(s, size, color, wt, spacing);
    _paintFaded(c, tp, center - Offset(tp.width / 2, tp.height / 2), alpha);
  }

  /// [s] centred on the screen from [top] down, in at most [maxLines]
  /// lines no wider than most of the screen. Returns how tall it is.
  double _line(
    Canvas c,
    String s,
    double top,
    double size,
    Color color,
    FontWeight wt,
    double spacing, {
    double alpha = 1,
    int maxLines = 1,
  }) {
    if (s.isEmpty) return 0;
    final tp = _painter(
      s,
      size,
      color,
      wt,
      spacing,
      maxLines: maxLines,
      maxWidth: w * .8,
    );
    _paintFaded(c, tp, Offset(w / 2 - tp.width / 2, top), alpha);
    return tp.height;
  }

  TextPainter _painter(
    String s,
    double size,
    Color color,
    FontWeight wt,
    double spacing, {
    int? maxLines,
    double maxWidth = double.infinity,
  }) {
    final key =
        '$s|$size|${color.toARGB32()}|${wt.value}|$spacing|$maxLines|$maxWidth';
    return _textCache.putIfAbsent(key, () {
      if (_textCache.length > 64) _textCache.clear();
      return TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: 'Karla',
            fontSize: size,
            color: color,
            fontWeight: wt,
            letterSpacing: spacing,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: maxLines,
        ellipsis: maxLines == null ? null : '…',
      )..layout(maxWidth: maxWidth);
    });
  }

  /// Paints [tp] at [at], at [alpha] of its own colour.
  void _paintFaded(Canvas c, TextPainter tp, Offset at, double alpha) {
    if (alpha >= .999) {
      tp.paint(c, at);
      return;
    }
    c.saveLayer(
      (at & tp.size).inflate(2),
      Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
    );
    tp.paint(c, at);
    c.restore();
  }

  void _vignette(Canvas c) {
    final center = Offset(w / 2, h * .45);
    c.drawRect(
      Offset.zero & Size(w, h),
      Paint()
        ..shader = Gradient.radial(
          center,
          h * .78,
          [
            const Color(0x00000000),
            const Color(0x00000000),
            const Color(0x59020810),
          ],
          [0, .55, 1],
        ),
    );
  }

  void _arrows(Canvas c) {
    final a = (1 - runT) * (_placing == null ? 1 : 0) * (1 - _askT);
    if (a < .02) return;
    final bob = sin(t * 2) * 3 * u;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * u
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final down = (1 - camY).clamp(0.0, 1.0) * a;
    if (down > .02) {
      p.color = Pal.uiDim.withValues(alpha: down * .8);
      final y = h - bottomInset - 34 * u + bob;
      c.drawPath(
        Path()
          ..moveTo(w / 2 - 8 * u, y - 4 * u)
          ..lineTo(w / 2, y + 4 * u)
          ..lineTo(w / 2 + 8 * u, y - 4 * u),
        p,
      );
    }
    final up = camY.clamp(0.0, 1.0) * a;
    if (up > .02) {
      p.color = Pal.uiDim.withValues(alpha: up * .8);
      final y = 58 * u - bob;
      c.drawPath(
        Path()
          ..moveTo(w / 2 - 8 * u, y + 4 * u)
          ..lineTo(w / 2, y - 4 * u)
          ..lineTo(w / 2 + 8 * u, y + 4 * u),
        p,
      );
    }
  }
}

class _Star {
  _Star(this.x, this.y, this.size, this.tw);
  final double x, y, size, tw;
}

class _Cloud {
  _Cloud({
    required this.x,
    required this.y,
    required this.py,
    required this.w,
    required this.h,
    required this.drift,
    required this.alpha,
    required this.hump,
  });
  final double x, y, py, w, h, drift, alpha, hump;
}

/// The moon's seas, on a disc of radius 1: a few flat facets, as the
/// mountains are cut.
const _moonSeas = <List<(double, double)>>[
  // A wide one running off the left edge, so they read as the face of the
  // moon and not as stones laid on it.
  [
    (-1.1, -.34),
    (-.74, -.66),
    (-.36, -.72),
    (-.04, -.54),
    (.06, -.26),
    (-.14, -.02),
    (-.2, .28),
    (-.5, .5),
    (-.82, .42),
    (-1.1, .16),
  ],
  [(.2, -.38), (.5, -.44), (.72, -.18), (.64, .12), (.38, .22), (.16, .02)],
  [(-.02, .44), (.28, .38), (.38, .6), (.14, .76), (-.06, .64)],
];
