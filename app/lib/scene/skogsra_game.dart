import 'dart:math';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart'
    show TextPainter, TextSpan, TextStyle, TextAlign, FontWeight;

import '../trail/trail_layout.dart';
import 'light_art.dart';
import 'light_kinds.dart';
import 'palette.dart';
import 'sign_art.dart';
import 'woods.dart';

/// The Main scene: sky with the clock on top, the trail in the woods below.
///
/// Boundary (docs/tech.md): entries in, taps out. Everything here is drawing,
/// camera and animation; it holds no app state of its own.
class SkogsraGame extends Game {
  SkogsraGame({List<TrailEntry> entries = const []})
    : _entries = List.of(entries);

  // ---- inputs from the app ----
  List<TrailEntry> _entries;
  String? filterTag;
  bool running = false;

  /// 0..1 of the session left, when running.
  double remaining = 1;
  String sessionLabel = '';
  String lengthLabel = '25:00';
  String timeLeftLabel = '';

  /// 0..1 while the stop button is held.
  double holdProgress = 0;

  /// Called when the clock is tapped while idle.
  VoidCallback? onPlay;

  final fps = ValueNotifier<double>(0);

  /// Off only to check surface light on its own.
  bool debugGlow = true;

  // ---- view ----
  double w = 390, h = 844;
  double get u => w / 390;

  /// How far below the clock the trail view is. Long on purpose: going down
  /// to the woods is a short journey through the sky, past the clouds.
  double get trailTop => h * 3;
  late WoodsGeometry geo;
  late TrailLayout layout;
  List<double> xs = [];

  // ---- camera ----
  /// 0 = timer view, 1 = trail view.
  double camY = 0, camYTarget = 0, camYVel = 0;
  double? _dragStartY;
  double camX = 0, camXVel = 0;
  bool _draggingX = false;
  double? _camXTarget;

  // ---- animation ----
  double t = 0, runT = 0;
  double charX = 0, charPhase = 0, charFace = 1;
  bool charWalking = false;
  _Placing? _placing;
  final _sparks = <_Spark>[];
  late final List<_Flake> _snow;
  late final List<_Cloud> _clouds;
  late final List<_Star> _stars;
  double _fpsAcc = 0;
  int _fpsFrames = 0;

  bool get locked => running || _placing != null;
  List<TrailEntry> get entries => _entries;

  @override
  Future<void> onLoad() async {
    final r = Random(3);
    _stars = List.generate(
      90,
      (_) => _Star(
        r.nextDouble(),
        pow(r.nextDouble(), 1.4) * .62,
        .5 + r.nextDouble() * 1.2,
        r.nextDouble() * 6,
      ),
    );
    // Clouds between the clock and the woods: what you pass on the way down.
    _clouds = List.generate(14, (i) {
      final py = .55 + r.nextDouble() * .45;
      final near = (py - .55) / .45;
      return _Cloud(
        x: r.nextDouble(),
        y: .74 + r.nextDouble() * (1 + 1.5 * py - .95),
        py: py,
        w: 130 + near * 230 + r.nextDouble() * 70,
        h: 16 + near * 22 + r.nextDouble() * 6,
        drift: 2 + r.nextDouble() * 5,
        alpha: .1 + near * .15,
        hump: .2 + r.nextDouble() * .45,
      );
    });
    _snow = List.generate(
      110,
      (_) => _Flake(
        r.nextDouble(),
        r.nextDouble(),
        .5 + r.nextDouble(),
        r.nextDouble() * 6,
      ),
    );
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    // Flame calls this on every rebuild of GameWidget, not only when the size
    // changes. Only a real change may touch the layout, and never resets a walk.
    if (_sized && size.x == w && size.y == h) return;
    final first = !_sized;
    final k = first ? 1.0 : size.x / w;
    _sized = true;
    w = size.x;
    h = size.y;
    geo = WoodsGeometry(w: w, h: h);
    layout = TrailLayout(spacing: w * 2, startX: w * .5);
    if (first) {
      _relayout(keepCamera: false);
      return;
    }
    xs = layout.positions(_entries);
    charX *= k;
    camX *= k;
    final p = _placing;
    if (p != null) {
      p.walkTo *= k;
      p.speed = null;
    }
  }

  bool _sized = false;

  // ---------------------------------------------------------------- entries

  void setEntries(List<TrailEntry> e) {
    _placing = null;
    _entries = List.of(e);
    _relayout(keepCamera: false);
  }

  void _relayout({required bool keepCamera}) {
    xs = layout.positions(_entries);
    charX = _restX(_entries.length);
    if (!keepCamera) camX = _camXFor(charX);
  }

  double _restX(int n) =>
      n == 0 ? w * .3 : xs[n - 1] + _standOff(_entries[n - 1].kindId);

  /// Where the character stands past a light: clear of the object.
  double _standOff(String kindId) =>
      (const {
                'cabin': 30.0,
                'tent': 36.0,
                'campfire': 18.0,
                'lantern': 10.0,
                'mushrooms': 22.0,
                'moss': 25.0,
                'shrine': 24.0,
                'stone': 19.0,
                'candle': 17.0,
                'fireflies': 16.0,
                'lamp': 9.0,
              }[kindId] ??
              8.0) *
          _objScale +
      16 * u;
  double get _camXMax => max(0.0, charX + w * .3 - w);
  double _camXFor(double x) =>
      (x - w * .62).clamp(0.0, max(0.0, x + w * .3 - w));

  /// Adds a light: tag filter clears, camera goes down to the character, the
  /// character walks to the new spot and lights it.
  void place(TrailEntry e) {
    if (_placing != null) return;
    filterTag = null;
    _entries.add(e);
    final from = charX;
    xs = layout.positions(_entries);
    _placing = _Placing(
      index: _entries.length - 1,
      walkTo: xs.last + _standOff(e.kindId),
    );
    charX = from;
    _camXTarget = _camXFor(charX);
  }

  // ---------------------------------------------------------------- input

  /// Vertical pan in screen dp.
  void panY(double dy) {
    if (locked) return;
    _dragStartY ??= camY;
    camY = (camY - dy / trailTop).clamp(0.0, 1.0);
    camYTarget = camY;
    camYVel = 0;
  }

  void panX(double dx) {
    if (locked || camY < .9) return;
    _draggingX = true;
    _camXTarget = null;
    camX = (camX - dx).clamp(-w * .1, _camXMax + w * .1);
  }

  void endPan(double vx, double vy, {required bool vertical}) {
    if (locked) return;
    if (vertical) {
      // Go the way you pulled: a flick, or a pull of more than ~a fifth of a screen.
      final moved = camY - (_dragStartY ?? camY);
      _dragStartY = null;
      if (vy.abs() > 300) {
        camYTarget = vy < 0 ? 1 : 0;
      } else if (moved.abs() * trailTop > h * .2) {
        camYTarget = moved > 0 ? 1 : 0;
      } else {
        camYTarget = camY > .5 ? 1 : 0;
      }
      // Carry the finger's speed into the glide.
      final v = (-vy / trailTop).clamp(-.8, .8);
      camYVel = (camYTarget - camY) * v > 0 ? v : 0;
    } else {
      _draggingX = false;
      // Sideways only on the trail; from the timer view a flick does nothing.
      camXVel = camY >= .9 ? -vx : 0;
    }
  }

  Offset get clockCenter => Offset(w / 2, h * .47 - camY * trailTop * .95);
  double get clockR => min(w * .27, h * .15);

  bool hitsClock(Offset p) => (p - clockCenter).distance < clockR * 1.15;

  /// Index of the light at [p], or null. Tap area is at least 48 dp.
  int? lightAt(Offset p) {
    if (locked || camY < .9) return null;
    for (var i = 0; i < xs.length; i++) {
      final sx = xs[i] - camX;
      if ((sx - p.dx).abs() > 200 * u) continue;
      final k = lightKindById[_entries[i].kindId]!;
      final gy = _screenGround(xs[i]);
      final cy = gy + k.emitterY * _objScale * .6;
      if ((Offset(sx, cy) - p).distance < max(24.0, 34 * u)) return i;
      if (_signRect(i).inflate(6 * u).contains(p)) return i;
    }
    return null;
  }

  // ---------------------------------------------------------------- update

  @override
  void update(double dt) {
    dt = min(dt, 1 / 20);
    t += dt;
    _fpsAcc += dt;
    _fpsFrames++;
    if (_fpsAcc > .5) {
      fps.value = _fpsFrames / _fpsAcc;
      _fpsAcc = 0;
      _fpsFrames = 0;
    }

    runT += ((running ? 1 : 0) - runT) * min(1, dt * 1.4);

    if (running) camYTarget = 0;
    // Slightly overdamped spring, no bounce. Down to the woods is a journey
    // (~1.2 s); back up to the clock is quick (~0.45 s).
    if (_dragStartY == null) {
      final k = camYTarget < camY ? 110.0 : 16.5;
      final damp = 2.3 * sqrt(k);
      camYVel += (k * (camYTarget - camY) - damp * camYVel) * dt;
      camY += camYVel * dt;
      if (camY < 0 || camY > 1) {
        camY = camY.clamp(0.0, 1.0);
        camYVel = 0;
      }
    }

    final p = _placing;
    if (p != null) {
      _updatePlacing(p, dt);
    } else if (!_draggingX) {
      if (_camXTarget != null) {
        camX += (_camXTarget! - camX) * min(1, dt * 3);
        if ((_camXTarget! - camX).abs() < .5) _camXTarget = null;
      } else {
        camX += camXVel * dt;
        camXVel *= pow(.04, dt).toDouble();
        if (camXVel.abs() < 5) camXVel = 0;
        final lo = 0.0, hi = _camXMax;
        if (camX < lo) camX += (lo - camX) * min(1, dt * 10);
        if (camX > hi) camX += (hi - camX) * min(1, dt * 10);
      }
    }

    for (final s in _sparks) {
      s.age += dt;
      s.p += s.v * dt;
      s.v = Offset(s.v.dx * .97, s.v.dy - 10 * dt);
    }
    _sparks.removeWhere((s) => s.age > s.life);
  }

  void _updatePlacing(_Placing p, double dt) {
    p.time += dt;
    switch (p.phase) {
      case _Phase.down:
        camYTarget = 1;
        camX += (_camXFor(charX) - camX) * min(1, dt * 4);
        if (camY > .97 && p.time > .9) p.next(_Phase.walk);
      case _Phase.walk:
        // Unhurried: ~110 dp/s, but never longer than 4.5 s for a long gap.
        p.speed ??= () {
          final d = (p.walkTo - charX).abs();
          return d / (d / (110 * u)).clamp(1.0, 4.5);
        }();
        final step = p.speed! * dt;
        final d = p.walkTo - charX;
        charFace = d >= 0 ? 1 : -1;
        charWalking = true;
        charPhase += dt * min(20.0, p.speed! / (7 * u));
        if (d.abs() <= step) {
          charX = p.walkTo;
          charWalking = false;
          charFace = -1; // turns to the light
          p.next(_Phase.light);
        } else {
          charX += step * d.sign;
        }
        camX += (_camXFor(charX) - camX) * min(1, dt * 3);
      case _Phase.light:
        if (p.time < dt * 1.5) _burst(p.index);
        p.reveal = min(1, p.time / 1.3);
        if (p.reveal >= 1) p.next(_Phase.settle);
      case _Phase.settle:
        if (p.time > .5) {
          charFace = 1;
          _placing = null;
          _camXTarget = _camXFor(charX);
        }
    }
  }

  void _burst(int i) {
    final k = lightKindById[_entries[i].kindId]!;
    final c = Offset(xs[i], geo.ground(xs[i]) + k.emitterY * _objScale);
    final r = Random(i);
    for (var n = 0; n < 26; n++) {
      final a = -pi / 2 + (r.nextDouble() - .5) * 2.4;
      final v = (20 + r.nextDouble() * 60) * u;
      _sparks.add(
        _Spark(
          c,
          Offset(cos(a) * v, sin(a) * v),
          .8 + r.nextDouble() * 1.2,
          k.color,
        ),
      );
    }
  }

  double _revealOf(int i) {
    final p = _placing;
    if (p == null || i != p.index) return 1;
    return p.phase.index < _Phase.light.index ? 0 : p.reveal;
  }

  // ---------------------------------------------------------------- render

  double get _objScale => 1.45 * u;

  /// Vertical offset of a layer from its trail-view position.
  double _layerDy(WoodsLayer l) => (1 - camY) * trailTop * l.py;

  double _screenGround(double x) => geo.ground(x) + _layerDy(pathLayer);

  @override
  void render(Canvas c) {
    final sky = skyAt(runT);
    _sky(c, sky);
    _cloudsDraw(c, sky);
    _clock(c);

    final visible = _visibleLights();

    // Unlit woods: each layer mixed from the horizon colour towards deep.
    for (var i = 0; i < woodsLayers.length; i++) {
      final l = woodsLayers[i];
      _layer(c, l, Paint()..color = mixColor(sky[2], Pal.deep, l.depth));
      if (l.mist) _mist(c, l, sky[2]);
    }

    // Light on surfaces: albedo × light colour, added inside each light's reach.
    if (visible.any((v) => !v.dim && v.reach > 0)) {
      final bounds = Offset.zero & Size(w, h);
      c.saveLayer(bounds, Paint()..blendMode = BlendMode.plus);
      for (final l in woodsLayers) {
        if (l.lit) _layer(c, l, Paint()..color = l.albedo);
      }
      c.saveLayer(bounds, Paint()..blendMode = BlendMode.modulate);
      for (final v in visible) {
        if (v.dim || v.reach <= 0) continue;
        _lightMap(c, v);
      }
      c.restore();
      c.restore();
    }

    if (debugGlow) _glows(c, visible);
    for (final v in visible) {
      c.save();
      c.translate(v.sx, v.gy + 1);
      c.scale(_objScale);
      final emis = v.dim
          ? mixColor(v.kind.color, Pal.objectInk, .8)
          : v.kind.color;
      LightArt.draw(
        c,
        v.kind.id,
        t + v.sx * .001,
        emis,
        v.dim ? 1 : min(1, v.reveal * 1.6),
      );
      c.restore();
    }

    _signs(c, visible);
    _character(c);
    _sparksDraw(c);
    _layer(
      c,
      foregroundLayer,
      Paint()..color = mixColor(Pal.deep, const Color(0xFF000000), .35),
    );
    _snowDraw(c, visible);
    // Closest of all: in front of the snow too.
    _layer(
      c,
      undergrowthLayer,
      Paint()..color = mixColor(Pal.deep, const Color(0xFF000000), .6),
    );
    _vignette(c);
    _arrows(c);
  }

  List<_Visible> _visibleLights() {
    final out = <_Visible>[];
    final base = w * .3;
    for (var i = 0; i < xs.length; i++) {
      final sx = xs[i] - camX;
      if (sx < -w * .6 || sx > w * 1.6) continue;
      final k = lightKindById[_entries[i].kindId]!;
      final reveal = _revealOf(i);
      final fl = k.flicker * (.05 * sin(t * 9 + i) + .03 * sin(t * 23 + i * 2));
      final gy = _screenGround(xs[i]);
      final ease = 1 - pow(1 - reveal, 3).toDouble();
      // A short flare when lit, then it settles.
      final flare = reveal < 1 ? 1 + .35 * sin(reveal * pi) : 1.0;
      out.add(
        _Visible(
          index: i,
          kind: k,
          sx: sx,
          gy: gy,
          ey: gy + k.emitterY * _objScale,
          reach: base * k.reach * ease * (1 + fl),
          strength: ease * flare * (1 + fl * 2),
          reveal: reveal,
          dim: filterTag != null && _entries[i].tag != filterTag,
        ),
      );
    }
    return out;
  }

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

  void _clock(Canvas c) {
    final cc = clockCenter, r = clockR;
    if (cc.dy < -r * 2) return;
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
    if (fade < .99) {
      final s = r * .34;
      ui.color = Pal.ui.withValues(alpha: 1 - fade);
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
      ui.color = Pal.ui.withValues(alpha: fade);
      c.drawArc(
        Rect.fromCircle(center: cc, radius: r - 11 * u),
        -pi / 2,
        pi * 2 * remaining,
        true,
        ui,
      );
    }

    final top = running ? sessionLabel.toUpperCase() : 'SESSION';
    final bottom = running ? timeLeftLabel : lengthLabel;
    _text(
      c,
      top,
      Offset(cc.dx, cc.dy + r + 44 * u),
      11 * u,
      Pal.uiDim,
      FontWeight.w600,
      1.6,
    );
    _text(
      c,
      bottom,
      Offset(cc.dx, cc.dy + r + 62 * u),
      16 * u,
      Pal.ui,
      FontWeight.w400,
      .5,
    );
  }

  final _textCache = <String, TextPainter>{};

  void _text(
    Canvas c,
    String s,
    Offset center,
    double size,
    Color color,
    FontWeight wt,
    double spacing,
  ) {
    if (s.isEmpty) return;
    final key = '$s|$size|${color.toARGB32()}|${wt.value}';
    final tp = _textCache.putIfAbsent(key, () {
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
      )..layout();
    });
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _layer(Canvas c, WoodsLayer l, Paint paint) {
    final shift = camX * l.px;
    c.save();
    c.translate(-shift, _layerDy(l));
    for (final ch in geo.chunksFor(shift, shift + w)) {
      c.drawPath(geo.chunk(l, ch), paint);
    }
    c.restore();
  }

  /// A soft band of haze at the foot of a far layer, so the layers separate.
  void _mist(Canvas c, WoodsLayer l, Color horizon) {
    final y = h * l.base + _layerDy(l);
    c.drawRect(
      Rect.fromLTRB(0, y - h * .02, w, y + h * .09),
      Paint()
        ..shader = Gradient.linear(
          Offset(0, y - h * .02),
          Offset(0, y + h * .09),
          [
            horizon.withValues(alpha: 0),
            horizon.withValues(alpha: .13),
            horizon.withValues(alpha: 0),
          ],
          [0, .45, 1],
        ),
    );
  }

  /// Light map for one light: its colour, falling off with distance.
  void _lightMap(Canvas c, _Visible v) {
    final center = Offset(v.sx, v.ey);
    final R = v.reach;
    final col = v.kind.color;
    final k = v.strength.clamp(0.0, 1.4);
    c.drawCircle(
      center,
      R,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = Gradient.radial(
          center,
          R,
          [
            _scale(col, 1.0 * k),
            _scale(col, .8 * k),
            _scale(col, .42 * k),
            const Color(0x00000000),
          ],
          [0, .25, .6, 1],
        ),
    );
    // A pool on the ground below the light: wide and flat, so the path
    // shows where the light falls.
    final pool = Offset(v.sx, v.gy + 6 * u);
    c.save();
    c.translate(pool.dx, pool.dy);
    c.scale(1, .3);
    c.drawCircle(
      Offset.zero,
      R * 1.05,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = Gradient.radial(
          Offset.zero,
          R * 1.05,
          [_scale(col, .9 * k), _scale(col, .35 * k), const Color(0x00000000)],
          [0, .5, 1],
        ),
    );
    c.restore();
  }

  /// [col] at alpha [a] (premultiplied light strength).
  Color _scale(Color col, double a) => col.withValues(alpha: a.clamp(0.0, 1.0));

  void _glows(Canvas c, List<_Visible> vis) {
    for (final v in vis) {
      if (v.dim || v.strength <= 0) continue;
      final center = Offset(v.sx, v.ey);
      final col = v.kind.color;
      final s = v.strength;
      // Haze in the air around the light.
      final R = v.reach * 1.25;
      c.drawCircle(
        center,
        R,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(
            center,
            R,
            [
              col.withValues(alpha: (.30 * s).clamp(0, 1)),
              col.withValues(alpha: (.09 * s).clamp(0, 1)),
              col.withValues(alpha: 0),
            ],
            [0, .35, 1],
          ),
      );
      // Rays, slowly turning, like the lamps in the reference.
      if (v.kind.rays > 0) {
        final rayP = Paint()..blendMode = BlendMode.plus;
        for (var i = 0; i < v.kind.rays; i++) {
          final a = i / v.kind.rays * pi * 2 + t * .06 + v.index;
          final len = R * (.75 + .25 * sin(t * .7 + i * 2.1));
          final wid = .07 + .03 * sin(t * .5 + i);
          final tip = center + Offset(cos(a), sin(a)) * len;
          rayP.shader = Gradient.linear(center, tip, [
            col.withValues(alpha: (.16 * s).clamp(0, 1)),
            col.withValues(alpha: 0),
          ]);
          c.drawPath(
            Path()
              ..moveTo(center.dx, center.dy)
              ..lineTo(
                center.dx + cos(a - wid) * len,
                center.dy + sin(a - wid) * len,
              )
              ..lineTo(
                center.dx + cos(a + wid) * len,
                center.dy + sin(a + wid) * len,
              )
              ..close(),
            rayP,
          );
        }
      }
      // Hot core.
      final core = 9 * u * (.8 + .2 * s);
      c.drawCircle(
        center,
        core,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(center, core, [
            const Color(0xFFFFF6E0).withValues(alpha: (.55 * s).clamp(0, 1)),
            col.withValues(alpha: 0),
          ]),
      );
    }
  }

  /// Where the board of light [i] stands: before the light, clear of it.
  double _signX(int i) {
    final e = _entries[i];
    // How far the object reaches to the left of its light, in object units.
    const left = {'lantern': 28.0, 'campfire': 26.0, 'tent': 34.0};
    final objHalf = left[e.kindId] != null
        ? left[e.kindId]! * _objScale
        : _standOff(e.kindId) - 16 * u;
    return xs[i] - objHalf - 10 * u - SignArt.size(e.id.hashCode, u).width / 2;
  }

  /// The board of light [i] on screen.
  Rect _signRect(int i) {
    final e = _entries[i];
    final x = _signX(i);
    final sz = SignArt.size(e.id.hashCode, u);
    final bottom = _screenGround(x) - SignArt.lift(u);
    return Rect.fromLTWH(
      x - camX - sz.width / 2,
      bottom - sz.height,
      sz.width,
      sz.height,
    );
  }

  void _signs(Canvas c, List<_Visible> vis) {
    for (final v in vis) {
      final e = _entries[v.index];
      final board = _signRect(v.index);
      if (board.right < -10 || board.left > w + 10) continue;
      var lit = 0.0;
      if (v.reach > 0) {
        final d = (board.center - Offset(v.sx, v.ey)).distance;
        final fall = (1 - d / (v.reach * 1.3)).clamp(0.0, 1.0);
        lit = min(1.0, v.strength) * (.45 + .55 * fall);
      }
      c.save();
      c.translate(board.center.dx, _screenGround(_signX(v.index)) + 1);
      SignArt.draw(
        c,
        u,
        seed: e.id.hashCode,
        light: v.kind.color,
        lit: lit,
        alpha: v.dim ? 1 : min(1, v.reveal * 1.6),
        dim: v.dim,
      );
      c.restore();
    }
  }

  void _character(Canvas c) {
    final sx = charX - camX;
    if (sx < -40 || sx > w + 40) return;
    c.save();
    c.translate(sx, _screenGround(charX) + 1.5 * u);
    c.scale(_objScale);
    LightArt.character(c, charPhase, charWalking, t, face: charFace);
    c.restore();
  }

  void _sparksDraw(Canvas c) {
    final p = Paint()..blendMode = BlendMode.plus;
    final dy = _layerDy(pathLayer);
    for (final s in _sparks) {
      final a = (1 - s.age / s.life).clamp(0.0, 1.0);
      p.color = s.color.withValues(alpha: a);
      c.drawCircle(Offset(s.p.dx - camX, s.p.dy + dy), 1.3 * u, p);
    }
  }

  void _snowDraw(Canvas c, List<_Visible> vis) {
    final p = Paint();
    for (final f in _snow) {
      final x =
          ((f.x * w * 1.2 -
                          camX * (.6 + f.depth * .5) +
                          sin(t * .6 + f.ph) * 8 * u) %
                      (w + 20) +
                  w +
                  20) %
              (w + 20) -
          10;
      final y =
          ((f.y * h +
                          t * (10 + 14 * f.depth) * u -
                          camY * trailTop * f.depth * .8) %
                      (h + 10) +
                  h +
                  10) %
              (h + 10) -
          5;
      var a = .16 + .12 * f.depth;
      var col = Pal.snow;
      // Flakes catch the light near a source.
      for (final v in vis) {
        if (v.dim) continue;
        final d = (Offset(x, y) - Offset(v.sx, v.ey)).distance;
        if (d < v.reach * 1.2) {
          final k = (1 - d / (v.reach * 1.2)) * v.strength.clamp(0, 1);
          a = max(a, .16 + .75 * k);
          col = mixColor(Pal.snow, v.kind.color, .55 * k);
        }
      }
      p.color = col.withValues(alpha: a.clamp(0, 1));
      c.drawCircle(Offset(x, y), (.6 + f.depth * .9) * u, p);
    }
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
    final a = (1 - runT) * (_placing == null ? 1 : 0);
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
      final y = h - 34 * u + bob;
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

  @override
  Color backgroundColor() => Pal.skyIdle[0];
}

enum _Phase { down, walk, light, settle }

class _Placing {
  _Placing({required this.index, required this.walkTo});
  final int index;
  double walkTo;
  _Phase phase = _Phase.down;
  double time = 0, reveal = 0;
  double? speed;
  void next(_Phase p) {
    phase = p;
    time = 0;
  }
}

class _Visible {
  _Visible({
    required this.index,
    required this.kind,
    required this.sx,
    required this.gy,
    required this.ey,
    required this.reach,
    required this.strength,
    required this.reveal,
    required this.dim,
  });
  final int index;
  final LightKind kind;
  final double sx, gy, ey, reach, strength, reveal;
  final bool dim;
}

class _Spark {
  _Spark(this.p, this.v, this.life, this.color);
  Offset p, v;
  double age = 0;
  final double life;
  final Color color;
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

class _Flake {
  _Flake(this.x, this.y, this.depth, this.ph);
  final double x, y, depth, ph;
}
