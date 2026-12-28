part of 'skogsra_game.dart';

/// The woods, zoomed about the middle of the path: the layers back to
/// front, the light on their surfaces, the lights with their boards, the
/// wanderer, sparks, snow and the undergrowth in front of it all.
extension _WoodsRender on SkogsraGame {
  void _woods(Canvas c, List<Color> sky) {
    final visible = _visibleLights();

    final props = _propsInView();

    // Everything from here to the undergrowth is the zoomed woods.
    final a = _anchor;
    c.save();
    c.translate(a.dx, a.dy);
    c.scale(_z);
    c.translate(-a.dx, -a.dy);

    _moon(c);

    // Unlit woods: each layer mixed from the horizon colour towards deep.
    for (var i = 0; i < woodsLayers.length; i++) {
      final l = woodsLayers[i];
      final paint = Paint()..color = mixColor(sky[2], Pal.deep, l.depth);
      if (l == pathLayer) {
        _fog(c, mixColor(sky[2], const Color(0xFFFFFFFF), .04), .9);
        _props(c, props, paint);
      }
      if (l.growth == Growth.massif) {
        _massif(c, l, sky[2]);
      } else {
        _layer(c, l, paint);
      }
      if (l.mist) _mist(c, l, sky[2]);
    }

    // Light on surfaces: albedo × light colour, added inside each light's reach.
    final lit = visible.where((v) => !v.dim && v.reach > 0).toList();
    final carried = _carriedLight();
    if (lit.isNotEmpty || carried != null) {
      final bounds = _view;
      c.saveLayer(bounds, Paint()..blendMode = BlendMode.plus);
      for (final l in woodsLayers) {
        if (l == pathLayer) {
          _fog(c, _fogAlbedo, .9);
          _props(c, props, Paint()..color = _propAlbedo);
        }
        if (l.lit) _layer(c, l, Paint()..color = l.albedo);
      }
      c.saveLayer(bounds, Paint()..blendMode = BlendMode.modulate);
      for (final v in lit) {
        _lightMap(c, v);
      }
      if (carried != null) {
        // The wanderer's own lantern: a small warm circle that walks along.
        final R = w * .16;
        c.drawCircle(
          carried,
          R,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = Gradient.radial(
              carried,
              R,
              [
                _scale(_carriedColor, .55),
                _scale(_carriedColor, .22),
                const Color(0x00000000),
              ],
              [0, .4, 1],
            ),
        );
      }
      c.restore();
      c.restore();
      for (final v in lit) {
        _rimWoods(c, v, props);
      }
    }

    if (debugGlow) _glows(c, visible);
    for (final v in visible) {
      final emis = v.dim
          ? mixColor(v.kind.color, Pal.objectInk, .8)
          : v.kind.color;
      void draw() {
        c.save();
        c.translate(v.sx, v.gy + 1);
        c.scale(_objScale);
        LightArt.draw(
          c,
          v.kind.id,
          t + v.sx * .001,
          emis,
          v.dim ? 1 : min(1, v.reveal * 1.6),
        );
        c.restore();
      }

      // Its own light catches the edges of the object that face it.
      final body = _bodyOf[v.kind.id];
      if (v.dim || body == null) {
        draw();
      } else {
        final p = Offset(
          v.sx + body.dx * _objScale,
          v.gy + body.dy * _objScale,
        );
        _rimmed(
          c,
          Rect.fromCenter(center: p, width: w * .9, height: w * .9),
          _rimOffset(p, v),
          v.kind.color,
          .85 * min(1.0, v.strength),
          draw,
        );
      }
    }

    _signs(c, visible);
    _character(c, lit);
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
    c.restore();
  }

  List<_Visible> _visibleLights() {
    final out = <_Visible>[];
    // Bigger figures carry a little more light.
    final base = w * .3 * (1 + (SkogsraGame.figure - 1) * .5);
    for (var i = 0; i < xs.length; i++) {
      final sx = xs[i] - camX;
      if (sx < _view.left - w * .6 || sx > _view.right + w * .6) continue;
      final k = lightKindById[_entries[i].kindId]!;
      final reveal = _revealOf(i);
      final fl = k.flicker * (.05 * sin(t * 9 + i) + .03 * sin(t * 23 + i * 2));
      final gy = _screenGround(xs[i]);
      final ease = 1 - pow(1 - reveal, 3).toDouble();
      // A short flare when lit, then it settles; a breath after, and a
      // little brighter while it is read.
      final flare = reveal < 1 ? 1 + .35 * sin(reveal * pi) : 1.0;
      final boost = _boostOf(i);
      out.add(
        _Visible(
          index: i,
          kind: k,
          sx: sx,
          gy: gy,
          ey: gy + k.emitterY * _objScale,
          reach: base * k.reach * ease * (1 + fl) * (1 + (boost - 1) * .3),
          strength: ease * flare * (1 + fl * 2) * boost,
          reveal: reveal,
          dim: !tagMatches(_entries[i].tag, filterTag),
        ),
      );
    }
    return out;
  }

  void _layer(Canvas c, WoodsLayer l, Paint paint) {
    final shift = camX * l.px;
    c.save();
    c.translate(-shift, _layerDy(l));
    final v = _view;
    for (final ch in geo.chunksFor(shift + v.left, shift + v.right)) {
      c.drawPath(geo.chunk(l, ch), paint);
    }
    c.restore();
  }

  /// What the fog turns to in the light: it glows where a lantern stands.
  static const _fogAlbedo = Color(0xFF6E6A5C);

  /// Dense fog where the near forest used to be: a bank lying on the deep
  /// forest's foot down to the path, with slow wisps drifting on top of it.
  void _fog(Canvas c, Color col, double k) {
    final top = h * woodsLayers.last.base + _layerDy(woodsLayers.last);
    final foot = h * pathLayer.base + _layerDy(pathLayer);
    final v = _view;
    c.drawRect(
      Rect.fromLTRB(v.left, top - h * .2, v.right, foot + h * .02),
      Paint()
        ..shader = Gradient.linear(
          Offset(0, top - h * .2),
          Offset(0, foot + h * .02),
          [
            col.withValues(alpha: 0),
            col.withValues(alpha: k * .4),
            col.withValues(alpha: k * .88),
            col.withValues(alpha: k * .92),
          ],
          [0, .38, .6, 1],
        ),
    );
    // Wisps: soft ovals at the near forest's parallax, drifting with the wind.
    const px = .8, step = 260.0;
    final shift = camX * px - t * 6;
    final i0 = ((shift + v.left) / step).floor() - 1;
    final i1 = ((shift + v.right) / step).ceil() + 1;
    for (var i = i0; i <= i1; i++) {
      final r = Random(i * 7919 + 13);
      final x = i * step + r.nextDouble() * step - shift;
      final rw = step * (.7 + r.nextDouble() * .6);
      final rh = h * (.035 + r.nextDouble() * .03);
      final y =
          top +
          (foot - top) * (-.35 + r.nextDouble() * .6) +
          sin(t * .2 + i) * h * .006;
      final a = k * (.35 + r.nextDouble() * .3);
      c.save();
      c.translate(x, y);
      c.scale(rw / rh, 1);
      c.drawCircle(
        Offset.zero,
        rh,
        Paint()
          ..shader = Gradient.radial(
            Offset.zero,
            rh,
            [
              col.withValues(alpha: a),
              col.withValues(alpha: a * .5),
              col.withValues(alpha: 0),
            ],
            [0, .5, 1],
          ),
      );
      c.restore();
    }
  }

  /// A massif layer: each mountain in turn, back to front, its body in the
  /// layer's shade, then the face in the moonlight and its snow, lighter.
  void _massif(Canvas c, WoodsLayer l, Color horizon) {
    // Lighter than the horizon for the moonlit snow, darker for the rest.
    Color tone(double d) => d >= 0
        ? mixColor(horizon, Pal.deep, d)
        : mixColor(horizon, const Color(0xFFFFFFFF), -d);
    final body = Paint()..color = tone(l.depth + .05);
    // What the moon lights turns cold and blue; the shadow keeps the night.
    final lit = Paint()..color = mixColor(tone(l.depth - .06), Pal.moon, .16);
    final snow = Paint()..color = mixColor(tone(-.02), Pal.moon, .18);
    final snowLit = Paint()..color = mixColor(tone(-.1), Pal.moon, .42);
    // Walls turned to the moon catch a little more of it than rock does,
    // so a building on a lit slope keeps its edge.
    final siteLit = Paint()
      ..color = mixColor(tone(l.depth - .14), Pal.moon, .24);
    final shift = camX * l.px;
    final v = _view;
    c.save();
    c.translate(-shift, _layerDy(l));
    for (final m in geo.mountains(l, shift + v.left, shift + v.right)) {
      c.drawPath(m.body, body);
      c.drawPath(m.lit, lit);
      c.drawPath(m.snow, snow);
      c.drawPath(m.snowLit, snowLit);
      final site = m.site;
      if (site != null) {
        c
          ..drawPath(site.ground, body)
          ..drawPath(site.groundLit, lit)
          ..drawPath(site.body, body)
          ..drawPath(site.lit, siteLit);
        _windows(c, site.windows);
      }
    }
    c.restore();
  }

  /// Windows far off: a small warm light each, breathing a little, with a
  /// faint glow. Someone lives there.
  void _windows(Canvas c, List<Rect> windows) {
    for (final r in windows) {
      final k = .78 + .14 * sin(t * .9 + r.left * .37);
      c.drawCircle(
        r.center,
        r.longestSide * 3.2,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(r.center, r.longestSide * 3.2, [
            Pal.window.withValues(alpha: .2 * k),
            const Color(0x00000000),
          ]),
      );
      c.drawRect(r, Paint()..color = Pal.window.withValues(alpha: k));
    }
  }

  /// A soft band of haze at the foot of a far layer, so the layers separate.
  void _mist(Canvas c, WoodsLayer l, Color horizon) {
    // Fog lying in the forest: thin up in the crowns, thickest among the
    // trunks, gone just below the foot. The next layer stands out of it.
    final y = h * l.base + _layerDy(l);
    c.drawRect(
      Rect.fromLTRB(_view.left, y - h * .24, _view.right, y + h * .08),
      Paint()
        ..shader = Gradient.linear(
          Offset(0, y - h * .24),
          Offset(0, y + h * .08),
          [
            horizon.withValues(alpha: 0),
            horizon.withValues(alpha: l.mistA * .45),
            horizon.withValues(alpha: l.mistA),
            horizon.withValues(alpha: 0),
          ],
          [0, .5, .8, 1],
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
    final pool = Offset(v.sx, v.gy + 3 * u);
    c.save();
    c.translate(pool.dx, pool.dy);
    c.scale(1, .22);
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

  // ------------------------------------------------- props on the path

  /// What the props and stumps turn to in the light.
  static const _propAlbedo = Color(0xFF8E9C66);

  /// What stands on the path itself, in world coordinates: now and then a big
  /// spruce, kept clear of the lights and their boards, and props and stumps.
  /// The only trees in the scene.
  List<Path> _propsInView() {
    final out = <Path>[];
    final v = _view;
    final step = w * 1.3;
    final a = ((camX + v.left - w * .5) / step).floor(),
        b = ((camX + v.right + w * .5) / step).ceil();
    for (var k = a; k <= b; k++) {
      final r = Random(k * 7919 + 3);
      if (r.nextDouble() > .5) continue;
      final x = (k + .5) * step + (r.nextDouble() - .5) * step * .5;
      if (x < w * .15) continue;
      if (!_clearOfLights(x, 200 * u, 100 * u)) continue;
      out.add(_giantCache.putIfAbsent(k, () => geo.giant(x, k * 31 + 7)));
    }
    // Stones and stumps along the path, small ones often, so the ground is a
    // place, not a line. None under a light or its board.
    final sStep = 120 * u;
    final sa = ((camX + v.left - w * .2) / sStep).floor();
    final sb = ((camX + v.right + w * .2) / sStep).ceil();
    for (var k = sa; k <= sb; k++) {
      final r = Random(k * 104729 + 11);
      if (r.nextDouble() > .7) continue;
      final x = (k + r.nextDouble()) * sStep;
      if (!_clearOfLights(x, 130 * u, 20 * u)) continue;
      out.add(_stoneCache.putIfAbsent(k, () => geo.pathStone(x, k * 17 + 5)));
    }
    return out;
  }

  /// Whether world [x] is clear of every light: from [before] left of the
  /// light to [after] right of where the character stands past its board.
  bool _clearOfLights(double x, double before, double after) {
    for (var i = 0; i < xs.length; i++) {
      final d = x - xs[i];
      if (d <= -before || d > 700 * u) continue;
      if (x < _standX(i) + after) return false;
    }
    return true;
  }

  void _props(Canvas c, List<Path> props, Paint paint) {
    if (props.isEmpty) return;
    c.save();
    c.translate(-camX, _layerDy(pathLayer));
    for (final g in props) {
      c.drawPath(g, paint);
    }
    c.restore();
  }

  // ------------------------------------------------------------ rim light

  /// Width of the lit edge on a silhouette.
  double get _rimW => 1.6 * u;

  /// Where light comes from, as the shift of the occluding copy: away from
  /// the light, so the edge facing it stays.
  Offset _rimOffset(Offset p, _Visible v) {
    final d = p - Offset(v.sx, v.ey);
    final len = d.distance;
    if (len < 1) return Offset(0, _rimW);
    return d / len * _rimW;
  }

  /// Draws [draw], then the edges of the same shape that face the light, in
  /// [col] at [a]: the shape, minus itself shifted by [off].
  void _rimmed(
    Canvas c,
    Rect bounds,
    Offset off,
    Color col,
    double a,
    void Function() draw,
  ) {
    draw();
    if (a < .02) return;
    c.saveLayer(
      bounds,
      Paint()
        ..colorFilter = ColorFilter.mode(
          _rimColor(col).withValues(alpha: a.clamp(0.0, 1.0)),
          BlendMode.srcIn,
        ),
    );
    draw();
    c.saveLayer(bounds, Paint()..blendMode = BlendMode.dstOut);
    c.translate(off.dx, off.dy);
    draw();
    c.restore();
    c.restore();
  }

  Color _rimColor(Color col) => mixColor(col, const Color(0xFFFFF4E0), .3);

  /// The strongest light on point [p]: how much, and from which light.
  (double, _Visible?) _lightOn(Offset p, List<_Visible> lit) {
    var best = 0.0;
    _Visible? from;
    for (final v in lit) {
      final d = (p - Offset(v.sx, v.ey)).distance;
      final fall = (1 - d / (v.reach * 1.8)).clamp(0.0, 1.0);
      final a = min(1.0, v.strength) * fall;
      if (a > best) {
        best = a;
        from = v;
      }
    }
    return (best, from);
  }

  /// Where on each light object its own light falls from: the middle of the
  /// part that is not the light (post, trunk, stump), in object units.
  static const _bodyOf = {
    'lantern': Offset(-14, -55),
    'hanging': Offset(-38, -70),
    'candle': Offset(0, -12),
    'cairn': Offset(0, -14),
    'campfire': Offset(0, -3),
    'ice': Offset(-2, -2),
    'jar': Offset(0, -3),
    'lamp': Offset(0, -30),
    'torch': Offset(0, -20),
    'shrine': Offset(0, -15),
    'stone': Offset(0, -20),
  };

  /// The trees by the path and the path itself catch light
  /// on their edges near a light: trees on the side facing it, the ground
  /// along its top.
  void _rimWoods(Canvas c, _Visible v, List<Path> props) {
    final center = Offset(v.sx, v.ey);
    final R = v.reach;
    final rect = Rect.fromCircle(center: center, radius: R).intersect(_view);
    if (rect.isEmpty) return;
    final col = _rimColor(v.kind.color);
    final ink = Paint()..color = const Color(0xFF000000);
    final t = _rimW;

    void edges(void Function() draw, Offset off) {
      c.saveLayer(
        rect,
        Paint()..colorFilter = ColorFilter.mode(col, BlendMode.srcIn),
      );
      draw();
      c.saveLayer(rect, Paint()..blendMode = BlendMode.dstOut);
      c.translate(off.dx, off.dy);
      draw();
      c.restore();
      c.restore();
    }

    void sides(void Function() draw) {
      for (final s in const [-1.0, 1.0]) {
        c.save();
        c.clipRect(
          s < 0
              ? Rect.fromLTRB(rect.left, rect.top, center.dx, rect.bottom)
              : Rect.fromLTRB(center.dx, rect.top, rect.right, rect.bottom),
        );
        edges(draw, Offset(s * t, t * .3));
        c.restore();
      }
    }

    c.saveLayer(rect, Paint());
    sides(() => _props(c, props, ink));
    edges(() => _layer(c, pathLayer, ink), Offset(0, t * 1.2));
    // Fades with distance from the light.
    c.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = Gradient.radial(
          center,
          R,
          [
            _scale(const Color(0xFFFFFFFF), .95 * min(1.0, v.strength)),
            _scale(const Color(0xFFFFFFFF), .45 * min(1.0, v.strength)),
            const Color(0x00FFFFFF),
          ],
          [0, .45, 1],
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

  void _signs(Canvas c, List<_Visible> vis) {
    for (final v in vis) {
      final e = _entries[v.index];
      final board = _signRect(v.index);
      if (board.right < _view.left - 10 || board.left > _view.right + 10) {
        continue;
      }
      var lit = 0.0;
      if (v.reach > 0) {
        final d = (board.center - Offset(v.sx, v.ey)).distance;
        final fall = (1 - d / (v.reach * 1.3)).clamp(0.0, 1.0);
        lit = min(1.0, v.strength) * (.45 + .55 * fall);
      }
      void draw() {
        c.save();
        c.translate(board.center.dx, _screenGround(_signX(v.index)) + 1);
        SignArt.draw(
          c,
          _fu,
          seed: e.id.hashCode,
          light: v.kind.color,
          lit: lit,
          alpha: v.dim ? 1 : min(1, v.reveal * 1.6),
          dim: v.dim,
        );
        c.restore();
      }

      if (v.dim || v.reach <= 0) {
        draw();
      } else {
        _rimmed(
          c,
          board.inflate(board.width),
          _rimOffset(board.center, v),
          v.kind.color,
          lit,
          draw,
        );
      }
    }
  }

  static const _carriedColor = Color(0xFFFFB662);

  /// Where the wanderer's lantern is on screen, or null when off screen.
  Offset? _carriedLight() {
    final sx = charX - camX;
    if (sx < _view.left - w * .3 || sx > _view.right + w * .3) return null;
    final l = _wanderer.lantern(t);
    return Offset(
      sx + l.dx * _charScale,
      _screenGround(charX) + 1.5 * u + l.dy * _charScale,
    );
  }

  void _character(Canvas c, List<_Visible> lit) {
    final sx = charX - camX;
    if (sx < _view.left - 40 || sx > _view.right + 40) return;
    final gy = _screenGround(charX) + 1.5 * u;
    void draw() {
      c.save();
      c.translate(sx, gy);
      c.scale(_charScale);
      _wanderer.draw(c, t);
      c.restore();
    }

    // The nearest light outlines the side of the wanderer facing it.
    final body = Offset(sx, gy - 24 * _charScale);
    final (a, from) = _lightOn(body, lit);
    if (from == null) {
      draw();
    } else {
      _rimmed(
        c,
        Rect.fromCenter(
          center: body,
          width: 80 * _charScale,
          height: 80 * _charScale,
        ),
        _rimOffset(body, from),
        from.kind.color,
        min(1.0, a * 2.2),
        draw,
      );
    }
    // The glow of its own lantern, once, on top.
    c.save();
    c.translate(sx, gy);
    c.scale(_charScale);
    _wanderer.draw(c, t, halo: true);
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
    // The flame on its way from the lantern to the new light.
    final pl = _placing;
    final f = pl == null ? null : _sparkAt(pl);
    if (f != null) {
      final k = lightKindById[_entries[pl!.index].kindId]!;
      final at = Offset(f.dx - camX, f.dy + dy);
      p.shader = Gradient.radial(at, 11 * u, [
        k.color.withValues(alpha: .75),
        k.color.withValues(alpha: 0),
      ]);
      c.drawCircle(at, 11 * u, p);
      p
        ..shader = null
        ..color = const Color(0xFFFFF4D6);
      c.drawCircle(at, 2.2 * u, p);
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
      // Flakes fall in screen space, whatever the zoom: same size, everywhere.
      final q = _toWorld(Offset(x, y));
      var a = .16 + .12 * f.depth;
      var col = Pal.snow;
      // Flakes catch the light near a source.
      for (final v in vis) {
        if (v.dim) continue;
        final d = (q - Offset(v.sx, v.ey)).distance;
        if (d < v.reach * 1.2) {
          final k = (1 - d / (v.reach * 1.2)) * v.strength.clamp(0, 1);
          a = max(a, .16 + .75 * k);
          col = mixColor(Pal.snow, v.kind.color, .55 * k);
        }
      }
      p.color = col.withValues(alpha: a.clamp(0, 1));
      c.drawCircle(q, (.6 + f.depth * .9) * u / _z, p);
    }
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

class _Flake {
  _Flake(this.x, this.y, this.depth, this.ph);
  final double x, y, depth, ph;
}
