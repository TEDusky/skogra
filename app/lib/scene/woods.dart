import 'dart:math';
import 'dart:ui';

/// What grows on a layer.
enum Growth {
  /// Faceted peaks, no trees (the ridge itself is the shape).
  mountains,

  /// Slender Alto-style spires.
  spires,

  /// Spires mixed with leafy crowns.
  mixed,

  /// Big spires and, now and then, an old broad tree.
  giants,

  /// Path: grass, small rocks, stumps.
  path,

  /// Foreground: curved grass clumps and boulders.
  foreground,
}

/// One silhouette layer of the woods.
///
/// Sizes are fractions of the view height (h) or multiples of the width unit (u).
class WoodsLayer {
  const WoodsLayer({
    required this.name,
    required this.px,
    required this.py,
    required this.depth,
    required this.albedo,
    required this.base,
    required this.amp,
    required this.growth,
    this.gap = const [0, 0],
    this.height = const [0, 0],
    this.mist = false,
    this.shrubs = 0,
    this.crown = .93,
  });

  final String name;

  /// Horizontal and vertical parallax (1 = moves with the path).
  final double px, py;

  /// 0 = sky colour, 1 = the darkest woods colour.
  final double depth;

  /// What colour the surface turns when light reaches it (multiplied by the
  /// light). Black = light does not reach this layer.
  final Color albedo;

  /// Ridge line, as a fraction of view height in the trail view.
  final double base, amp;
  final Growth growth;

  /// Gaps: for trees, multiples of the tree's own width (below 1 they
  /// overlap, which is what makes a forest read as one mass); for mountains
  /// and grass, width units. Heights: fractions of view height.
  final List<double> gap, height;

  /// Undergrowth along the foot of a tree layer, as a fraction of view
  /// height (0 = none). Hides trunks and the bare ground line.
  final double shrubs;

  /// For pines: the part of a tree's height that is crown. Below 1, the rest
  /// is bare trunk: low for close trees, so you stand among trunks.
  final double crown;

  /// A band of haze at its foot, to separate it from the layer in front.
  final bool mist;

  bool get lit => albedo != const Color(0xFF000000);
}

const _noLight = Color(0xFF000000);

const woodsLayers = <WoodsLayer>[
  WoodsLayer(
    name: 'far mountains',
    px: .05,
    py: .35,
    depth: .16,
    albedo: _noLight,
    base: .52,
    amp: .15,
    growth: Growth.mountains,
    gap: [70, 130],
    mist: true,
  ),
  WoodsLayer(
    name: 'near mountains',
    px: .11,
    py: .4,
    depth: .3,
    albedo: _noLight,
    base: .575,
    amp: .09,
    growth: Growth.mountains,
    gap: [50, 95],
    mist: true,
  ),
  WoodsLayer(
    name: 'far forest',
    px: .2,
    py: .46,
    depth: .42,
    albedo: Color(0xFF1F2D33),
    base: .6,
    amp: .014,
    growth: Growth.spires,
    gap: [.35, .7],
    height: [.035, .085],
    mist: true,
  ),
  WoodsLayer(
    name: 'mid forest',
    px: .34,
    py: .54,
    depth: .55,
    albedo: Color(0xFF3A5048),
    base: .64,
    amp: .014,
    growth: Growth.mixed,
    gap: [.2, .45],
    height: [.13, .28],
    shrubs: .012,
    mist: true,
  ),
  WoodsLayer(
    name: 'deep forest',
    px: .52,
    py: .64,
    depth: .69,
    albedo: Color(0xFF587058),
    base: .7,
    amp: .013,
    growth: Growth.spires,
    gap: [.18, .45],
    height: [.45, .8],
    shrubs: .02,
    crown: .66,
    mist: true,
  ),
  WoodsLayer(
    name: 'near forest',
    px: .8,
    py: .82,
    depth: .85,
    albedo: Color(0xFF8E9C66),
    base: .725,
    amp: .012,
    growth: Growth.giants,
    gap: [.7, 1.6],
    height: [.95, 1.2],
    shrubs: .032,
    crown: .48,
  ),
  pathLayer,
];

const pathLayer = WoodsLayer(
  name: 'path',
  px: 1,
  py: 1,
  depth: .93,
  albedo: Color(0xFFD8A878),
  base: .845,
  amp: .009,
  growth: Growth.path,
);

/// Foreground: very close, darkest, drawn over the character. Never lit.
const foregroundLayer = WoodsLayer(
  name: 'foreground',
  px: 1.35,
  py: 1.08,
  depth: 1,
  albedo: _noLight,
  base: .975,
  amp: .014,
  growth: Growth.foreground,
  gap: [140, 300],
  height: [.05, .1],
);

/// Undergrowth: the closest layer, rising from the bottom edge. Sparse, tall
/// grass and rocks that pass fastest, for depth. Never lit.
const undergrowthLayer = WoodsLayer(
  name: 'undergrowth',
  px: 1.75,
  py: 1.16,
  depth: 1,
  albedo: _noLight,
  base: 1.0,
  amp: .01,
  growth: Growth.foreground,
  gap: [90, 210],
  height: [.1, .17],
);

/// Generates and caches silhouette paths, one per layer chunk.
///
/// Coordinates are in layer space: x = screen x + camera x × parallax,
/// y = trail-view screen y. Every shape winds clockwise so they union under
/// non-zero fill.
class WoodsGeometry {
  WoodsGeometry({required this.w, required this.h, this.seed = 42});

  final double w, h;
  final int seed;

  double get u => w / 390;
  double get chunkW => 600 * u;

  final _cache = <int, Path>{};

  int _index(WoodsLayer l) {
    final i = woodsLayers.indexOf(l);
    if (i >= 0) return i;
    return l == undergrowthLayer ? 11 : 10;
  }

  /// Ridge height at layer-x [x]. Mountains are faceted (straight lines
  /// between peaks), everything else rolls gently.
  double ridge(WoodsLayer l, double x) {
    final i = _index(l);
    if (l.growth == Growth.mountains) return _peaks(l, i, x);
    final ph1 = i * 1.7 + 0.3, ph2 = i * 2.9 + 1.1;
    final s = u * 1.6;
    return h * l.base +
        h *
            l.amp *
            (sin(x / (97 * s) + ph1) +
                .6 * sin(x / (41 * s) + ph2) +
                .3 * sin(x / (211 * s) + ph1 * 2));
  }

  /// Ground height on the path at world x (the path has parallax 1).
  double ground(double x) => ridge(pathLayer, x);

  // Jittered grid of peaks and saddles, hashed so any x gives the same line.
  double _peaks(WoodsLayer l, int li, double x) {
    final step = (l.gap[0] + l.gap[1]) / 2 * u;
    final k = (x / step).floor();
    Offset pt(int j) {
      final jx = (_hash(li, j, 1) - .5) * step * .7;
      final high = j.isEven;
      final r = _hash(li, j, 2);
      // Every few peaks one stands out.
      final big = _hash(li, j, 3) > .78 ? 1.0 : .62;
      final y = high
          ? h * l.base - h * l.amp * (.45 + .55 * r) * big
          : h * l.base - h * l.amp * (.05 + .25 * r);
      return Offset(j * step + jx, y);
    }

    var j = k;
    if (pt(j).dx > x) {
      j--;
    } else if (pt(j + 1).dx <= x) {
      j++;
    }
    final b = pt(j), c = pt(j + 1);
    final t = ((x - b.dx) / (c.dx - b.dx)).clamp(0.0, 1.0);
    return b.dy + (c.dy - b.dy) * t;
  }

  double _hash(int a, int b, int c) {
    var x = (a * 73856093) ^ (b * 19349663) ^ (c * 83492791) ^ seed;
    x = (x ^ (x >> 13)) * 1274126177;
    x = x ^ (x >> 16);
    return (x & 0xFFFFFF) / 0xFFFFFF;
  }

  Path chunk(WoodsLayer l, int c) {
    final key = _index(l) * 100000 + c + 50000;
    return _cache.putIfAbsent(key, () => _build(l, c));
  }

  /// Visible chunk indices for a screen spanning layer-x [x0, x1].
  Iterable<int> chunksFor(double x0, double x1) sync* {
    final a = (x0 / chunkW).floor() - 1, b = (x1 / chunkW).floor() + 1;
    for (var c = a; c <= b; c++) {
      yield c;
    }
  }

  Path _build(WoodsLayer l, int c) {
    final p = Path();
    final x0 = c * chunkW, x1 = (c + 1) * chunkW + 2;
    final r = Random(seed * 7919 + _index(l) * 104729 + c);

    // Ground body, clockwise: along the ridge, down, back along the bottom.
    final stepX = (l.growth == Growth.mountains ? 4 : 6) * u;
    p.moveTo(x0, ridge(l, x0));
    for (var x = x0; x <= x1; x += stepX) {
      p.lineTo(x, ridge(l, x));
    }
    p.lineTo(x1, ridge(l, x1));
    p.lineTo(x1, h * 2.4);
    p.lineTo(x0, h * 2.4);
    p.close();

    double gap() => (l.gap[0] + r.nextDouble() * (l.gap[1] - l.gap[0])) * u;
    double height() =>
        h * (l.height[0] + r.nextDouble() * (l.height[1] - l.height[0]));

    switch (l.growth) {
      case Growth.mountains:
        // A few spires along the near mountain ridge, tiny with distance.
        if (l == woodsLayers[1]) {
          var x = x0 + r.nextDouble() * 40 * u;
          while (x < x1) {
            if (r.nextDouble() < .55) {
              final th = h * (.012 + r.nextDouble() * .02);
              _spire(p, x, ridge(l, x) + 2 * u, th, th * .3, r);
            }
            x += (4 + r.nextDouble() * 10) * u;
          }
        }
      case Growth.spires:
        _forest(p, l, x0, x1, r, crowns: 0, old: 0);
      case Growth.mixed:
        _forest(p, l, x0, x1, r, crowns: .3, old: 0);
      case Growth.giants:
        _forest(p, l, x0, x1, r, crowns: 0, old: 0);
      case Growth.path:
        var x = x0;
        while (x < x1) {
          final y = ridge(l, x);
          final th = (2.5 + r.nextDouble() * 5) * u;
          _blade(p, x, y + 1, th, (r.nextDouble() - .5) * th * .9, 1.1 * u);
          x += (4 + r.nextDouble() * 16) * u;
        }
        var rx = x0 + r.nextDouble() * 300 * u;
        while (rx < x1) {
          final y = ridge(l, rx) + 2 * u;
          if (r.nextBool()) {
            _rock(p, rx, y, (5 + r.nextDouble() * 7) * u, r);
          } else {
            _stump(p, rx, y, (6 + r.nextDouble() * 5) * u, r);
          }
          rx += (180 + r.nextDouble() * 320) * u;
        }
      case Growth.foreground:
        var x = x0;
        while (x < x1) {
          final y = ridge(l, x) + 2 * u;
          final th = (6 + r.nextDouble() * 14) * u;
          _blade(p, x, y, th, (r.nextDouble() - .5) * th * 1.1, 1.8 * u);
          x += (3 + r.nextDouble() * 8) * u;
        }
        var fx = x0 + r.nextDouble() * 160 * u;
        while (fx < x1) {
          final y = ridge(l, fx) + 6 * u;
          if (r.nextDouble() < .45) {
            _rock(p, fx, y, (18 + r.nextDouble() * 22) * u, r);
          } else {
            _clump(p, fx, y, height(), r);
          }
          fx += gap();
        }
    }
    return p;
  }

  /// Smooth value noise in 0..1, the same for any x (so chunks join up).
  double _noise(int li, double x) {
    final i = x.floor();
    final f = x - i;
    final s = f * f * (3 - 2 * f);
    final a = _hash(li, i, 7), b = _hash(li, i + 1, 7);
    return a + (b - a) * s;
  }

  /// A forest, not a row of trees: trees overlap (gap is a fraction of their
  /// own width), heights follow groves (smooth noise: taller stands, lower
  /// dips), and undergrowth covers the foot of the layer.
  void _forest(
    Path p,
    WoodsLayer l,
    double x0,
    double x1,
    Random r, {
    required double crowns,
    required double old,
  }) {
    final li = _index(l);
    final hMin = l.height[0], hMax = l.height[1];
    // Start a little before the chunk so its left edge is covered too.
    var x = x0 - r.nextDouble() * h * hMax * .1;
    while (x < x1) {
      final grove =
          _noise(li, x / (240 * u)) * .6 + _noise(li + 20, x / (90 * u)) * .4;
      final k = (.1 + .6 * grove + .3 * r.nextDouble()).clamp(0.0, 1.0);
      final th = h * (hMin + (hMax - hMin) * k);
      final y = ridge(l, x) + 3 * u;
      double tw;
      final roll = r.nextDouble();
      if (roll < old) {
        final oh = h * (.45 + r.nextDouble() * .15);
        _oldTree(p, x, y, oh, r);
        tw = oh * .5;
      } else if (roll < old + crowns) {
        _crown(p, x, y, th * .8, th * .55, r);
        tw = th * .55;
      } else {
        // Close trees are stouter: thicker trunks, broader crowns.
        final stout = l.crown < .55 ? 1.6 : (l.crown < .8 ? 1.25 : 1.0);
        tw =
            th *
            l.crown *
            (.21 + r.nextDouble() * .07) *
            (stout > 1.5 ? 1.3 : (stout > 1.2 ? 1.5 : 1.15));
        _spire(
          p,
          x,
          y,
          th,
          tw,
          r,
          crown: l.crown,
          trunk: l.crown < .8
              ? th * (.016 + r.nextDouble() * .006) * stout
              : null,
        );
      }
      x += tw * (l.gap[0] + r.nextDouble() * (l.gap[1] - l.gap[0]));
    }
    if (l.shrubs > 0) {
      final s = h * l.shrubs;
      var sx = x0 - s;
      while (sx < x1 + s) {
        final ss = s * (.7 + r.nextDouble() * .6);
        final sy = ridge(l, sx) + ss * .35;
        p.addOval(
          Rect.fromCenter(
            center: Offset(sx, sy),
            width: ss * 2.4,
            height: ss * 1.5,
          ),
        );
        sx += ss * (1.1 + r.nextDouble() * .9);
      }
    }
  }

  /// Slender spire, Alto-like: a tall narrow cone with a slightly ragged edge
  /// and a small lean. Clockwise: tip, right edge down, trunk, left edge up.
  /// [crown]: the part of the height that is crown (tall forest pines have a
  /// long bare trunk below it). [trunk]: half-width of the trunk.
  void _spire(
    Path p,
    double x,
    double y,
    double h,
    double w,
    Random r, {
    double crown = .93,
    double? trunk,
  }) {
    final lean = (r.nextDouble() - .5) * w * .3;
    final crownBottom = y - h * (1 - crown);
    final top = y - h;
    final cl = h * crown;
    // Big trees are tiered like spruces: each whorl of branches juts out and
    // droops, then the outline steps back in. Each side has its own lengths,
    // so a tree is never a clean cone (stacked cones read as pencils).
    final tiered = h > 60 * u;
    final n = tiered ? 6 + r.nextInt(4) : 6 + r.nextInt(5);
    List<Offset> side(double s) {
      final pts = <Offset>[];
      for (var i = 1; i <= n; i++) {
        final t = i / n;
        final cy = top + (crownBottom - top) * t;
        final cx = x + lean * (1 - t);
        if (tiered) {
          final hw = w * .5 * pow(t, .8) * (.7 + r.nextDouble() * .45);
          final step = cl / n;
          final tipY = cy + step * (.25 + r.nextDouble() * .2);
          pts.add(Offset(cx + s * hw, tipY));
          if (i < n) {
            pts.add(
              Offset(
                cx + s * hw * (.55 + r.nextDouble() * .15),
                tipY + step * .08,
              ),
            );
          }
        } else {
          var hw = w * .5 * pow(t, 1.05);
          // Alternating: branch tips out, between them a bit in.
          hw *= i.isOdd ? 1.0 : .8 + r.nextDouble() * .1;
          pts.add(Offset(cx + s * hw, cy + (i.isOdd ? h * .012 : 0)));
        }
      }
      return pts;
    }

    final right = side(1), left = side(-1);
    p.moveTo(x + lean, top);
    for (final o in right) {
      p.lineTo(o.dx, o.dy);
    }
    final tw = trunk ?? max(w * .07, .8 * u);
    final flare = trunk == null ? 2.6 : 1.7;
    // A raised crown gets a ragged underside (drooping branch tips), not a
    // flat cut.
    // Tiered crowns already droop at the bottom; an extra underside would
    // cross their whorls and punch holes (non-zero fill).
    final raised = crown < .8 && !tiered;
    if (raised) {
      p.lineTo(x + w * .3, crownBottom - cl * .09);
      p.lineTo(x + w * .24, crownBottom - cl * .02);
      p.lineTo(x + w * .12, crownBottom - cl * .1);
    }
    // The trunk tapers a little towards the crown.
    p.lineTo(x + tw * .7, crownBottom);
    p.lineTo(x + tw, y - h * .015);
    p.lineTo(x + tw * flare, y + 4 * u);
    p.lineTo(x - tw * flare, y + 4 * u);
    p.lineTo(x - tw, y - h * .015);
    p.lineTo(x - tw * .7, crownBottom);
    if (raised) {
      p.lineTo(x - w * .12, crownBottom - cl * .1);
      p.lineTo(x - w * .24, crownBottom - cl * .02);
      p.lineTo(x - w * .3, crownBottom - cl * .09);
    }
    for (final o in left.reversed) {
      p.lineTo(o.dx, o.dy);
    }
    p.close();
    // A long bare trunk gets a few dead branch stubs, up and out.
    if (crown < .55) {
      final stubs = 1 + r.nextInt(2);
      for (var s = 0; s < stubs; s++) {
        final sy =
            crownBottom + (y - crownBottom) * (.08 + r.nextDouble() * .5);
        final side = r.nextBool() ? 1.0 : -1.0;
        final len = tw * (1.2 + r.nextDouble() * 1.3);
        final th = tw * .3;
        final a = Offset(x + side * tw * .3, sy + th);
        final b = Offset(x + side * tw * .3, sy - th);
        final tip = Offset(x + side * (tw * .7 + len), sy - len * .45);
        if (side > 0) {
          p.moveTo(b.dx, b.dy);
          p.lineTo(tip.dx, tip.dy);
          p.lineTo(a.dx, a.dy);
        } else {
          p.moveTo(a.dx, a.dy);
          p.lineTo(tip.dx, tip.dy);
          p.lineTo(b.dx, b.dy);
        }
        p.close();
      }
    }
  }

  /// Leafy crown: an irregular blob on a tapered, forked trunk.
  void _crown(Path p, double x, double y, double h, double w, Random r) {
    final tw = w * .06;
    // Trunk with a fork (clockwise).
    p.moveTo(x - tw, y + 4 * u);
    p.lineTo(x - tw * .6, y - h * .55);
    p.lineTo(x - w * .22, y - h * .78);
    p.lineTo(x - w * .19, y - h * .8);
    p.lineTo(x, y - h * .62);
    p.lineTo(x + w * .2, y - h * .82);
    p.lineTo(x + w * .23, y - h * .8);
    p.lineTo(x + tw * .6, y - h * .5);
    p.lineTo(x + tw, y + 4 * u);
    p.close();
    _blob(
      p,
      Offset(x + (r.nextDouble() - .5) * w * .1, y - h * .7),
      w * .5,
      h * .34,
      h * .26,
      r,
    );
  }

  /// Irregular leafy mass, flatter underneath. Clockwise.
  void _blob(
    Path p,
    Offset c,
    double rx,
    double ryTop,
    double ryBottom,
    Random r,
  ) {
    final ph1 = r.nextDouble() * 6,
        ph2 = r.nextDouble() * 6,
        ph3 = r.nextDouble() * 6;
    const n = 96;
    for (var i = 0; i <= n; i++) {
      final a = i / n * pi * 2 - pi / 2;
      // Large lobes, plus a small ragged edge so it reads as leaves.
      final k =
          1 +
          .1 * sin(3 * a + ph1) +
          .07 * sin(5 * a + ph2) +
          .05 * sin(9 * a + ph3) +
          .025 * sin(23 * a + ph1 * 3) +
          .015 * sin(41 * a + ph2 * 2);
      final ry = sin(a) > 0 ? ryBottom : ryTop;
      final o = c + Offset(cos(a) * rx * k, sin(a) * ry * k);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    p.close();
  }

  /// An old broad tree: flared roots, a bent trunk, two big limbs and a wide,
  /// heavy crown. Stays below the sky so it never crosses the clock.
  void _oldTree(Path p, double x, double y, double ht, Random r) {
    final tw = ht * (.05 + r.nextDouble() * .015);
    final bend = (r.nextDouble() - .5) * tw * 1.5;
    final top = y - ht * .62;
    final left = <Offset>[], right = <Offset>[];
    const n = 8;
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      final yy = y + (top - y) * t;
      final cx = x + bend * sin(t * pi * .9);
      final flare = t < .15 ? pow(1 - t / .15, 2) * tw * 1.1 : 0.0;
      final half = tw * .5 * (1 - t * .35) + flare;
      left.add(Offset(cx - half, yy));
      right.add(Offset(cx + half, yy));
    }
    // Clockwise: up the left side, down the right.
    p.moveTo(left.first.dx - tw * .2, y + 4 * u);
    for (final o in left) {
      p.lineTo(o.dx, o.dy);
    }
    for (final o in right.reversed) {
      p.lineTo(o.dx, o.dy);
    }
    p.lineTo(right.first.dx + tw * .2, y + 4 * u);
    p.close();
    // Two limbs, up and out.
    final tc = Offset(x + bend * sin(pi * .9), top);
    for (final side in const [-1.0, 1.0]) {
      final base = Offset(tc.dx, top + ht * .12);
      final tip = Offset(
        tc.dx + side * ht * (.2 + r.nextDouble() * .08),
        top - ht * (.12 + r.nextDouble() * .08),
      );
      final th = tw * .28;
      final a = Offset(base.dx, base.dy + th),
          b = Offset(base.dx, base.dy - th);
      if (side > 0) {
        p.moveTo(b.dx, b.dy);
        p.lineTo(tip.dx, tip.dy);
        p.lineTo(a.dx, a.dy);
      } else {
        p.moveTo(a.dx, a.dy);
        p.lineTo(tip.dx, tip.dy);
        p.lineTo(b.dx, b.dy);
      }
      p.close();
    }
    // Crown: a few overlapping masses.
    final cw = ht * (.42 + r.nextDouble() * .12);
    final cy = top - ht * .18;
    _blob(p, Offset(tc.dx, cy - ht * .06), cw * .5, ht * .2, ht * .14, r);
    _blob(
      p,
      Offset(tc.dx - cw * .4, cy + ht * .03),
      cw * .33,
      ht * .13,
      ht * .1,
      r,
    );
    _blob(
      p,
      Offset(tc.dx + cw * .42, cy + ht * .02),
      cw * .3,
      ht * .12,
      ht * .1,
      r,
    );
  }

  /// A curved grass blade.
  void _blade(Path p, double x, double y, double h, double lean, double w) {
    p.moveTo(x - w, y);
    p.quadraticBezierTo(x - w * .3 + lean * .3, y - h * .6, x + lean, y - h);
    p.quadraticBezierTo(x + w * .3 + lean * .3, y - h * .6, x + w, y);
    p.close();
  }

  /// A clump of long, curving grass (foreground).
  void _clump(Path p, double x, double y, double h, Random r) {
    final n = 6 + r.nextInt(5);
    for (var i = 0; i < n; i++) {
      final t = i / (n - 1) - .5;
      final len = h * (.55 + r.nextDouble() * .45) * (1 - t.abs() * .5);
      final lean = t * h * 1.3 + (r.nextDouble() - .5) * h * .2;
      _blade(p, x + t * h * .25, y, len, lean, h * .035 + u);
    }
  }

  /// A faceted rock, flat-ish bottom.
  void _rock(Path p, double x, double y, double s, Random r) {
    final n = 5 + r.nextInt(3);
    p.moveTo(x - s, y + 2 * u);
    for (var i = 0; i <= n; i++) {
      final a = pi + i / n * pi; // left, over the top, right
      final k = .75 + r.nextDouble() * .3;
      p.lineTo(x + cos(a) * s * k, y + sin(a) * s * .62 * k);
    }
    p.lineTo(x + s, y + 2 * u);
    p.close();
  }

  /// A cut stump with a root on each side.
  void _stump(Path p, double x, double y, double s, Random r) {
    final tilt = (r.nextDouble() - .5) * s * .3;
    p.moveTo(x - s * 1.1, y + 2 * u);
    p.lineTo(x - s * .5, y - s * .2);
    p.lineTo(x - s * .45, y - s * 1.1 + tilt);
    p.lineTo(x + s * .45, y - s * 1.1 - tilt);
    p.lineTo(x + s * .5, y - s * .2);
    p.lineTo(x + s * 1.2, y + 2 * u);
    p.close();
  }
}
