import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'spruce_shapes.dart';
import 'svg_path.dart';

/// What grows on a layer.
enum Growth {
  /// Faceted peaks, no trees (the ridge itself is the shape).
  mountains,

  /// Rolling hills: the ridge itself is the shape, gentler than mountains.
  hills,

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
    this.mistA = .22,
    this.shrubs = 0,
    this.crown = .93,
    this.clearings = 0,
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

  /// How thick that haze is at its densest.
  final double mistA;

  /// Where the grove noise is below this, no trees: a clearing through
  /// which the hills behind show (0 = an unbroken forest).
  final double clearings;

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
    name: 'far hills',
    px: .2,
    py: .46,
    depth: .4,
    albedo: _noLight,
    base: .6,
    amp: .032,
    growth: Growth.hills,
    mist: true,
  ),
  WoodsLayer(
    name: 'near hills',
    px: .34,
    py: .54,
    depth: .55,
    albedo: _noLight,
    base: .655,
    amp: .026,
    growth: Growth.hills,
    mist: true,
    mistA: .3,
  ),
  WoodsLayer(
    name: 'low hills',
    px: .52,
    py: .64,
    depth: .69,
    albedo: Color(0xFF3A4A3E),
    base: .71,
    amp: .018,
    growth: Growth.hills,
    mist: true,
  ),
  pathLayer,
];

const pathLayer = WoodsLayer(
  name: 'path',
  px: 1,
  py: 1,
  depth: .93,
  albedo: Color(0xFFB8A487),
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
        break;
      case Growth.hills:
        break;
      case Growth.spires:
        _forest(p, l, x0, x1, r, crowns: 0, old: 0);
      case Growth.mixed:
        _forest(p, l, x0, x1, r, crowns: 0, old: 0);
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

  /// A big spruce standing right by the path, rooted on it, so the character
  /// walks among trees, not in front of a backdrop. [x] is world x.
  /// A big spruce rooted on the path at world [x]: the crown high on a bare
  /// trunk, roots flaring into the ground.
  Path giant(double x, int seed) {
    final r = Random(seed);
    final p = Path();
    final y = ground(x) + 3 * u;
    final th = h * (1.0 + r.nextDouble() * .2);
    final tk = th * .02;
    _spruce(p, x, y, th, r, crown: .5 + r.nextDouble() * .1, trunk: tk);
    // Roots flaring into the ground. Clockwise: up, across, down.
    p
      ..moveTo(x - tk * 3.2, y)
      ..quadraticBezierTo(x - tk * 1.1, y - tk * .6, x - tk * .9, y - tk * 4)
      ..lineTo(x + tk * .9, y - tk * 4)
      ..quadraticBezierTo(x + tk * 1.1, y - tk * .6, x + tk * 3.4, y)
      ..close();
    return p;
  }

  /// A stone or a stump on the path at world [x]. Placed by the scene, which
  /// keeps them clear of the lights.
  Path pathStone(double x, int seed) {
    final r = Random(seed);
    final p = Path();
    final y = ground(x) + 2 * u;
    if (r.nextDouble() < .75) {
      _rock(p, x, y, (2.5 + r.nextDouble() * r.nextDouble() * 9) * u, r);
    } else {
      _stump(p, x, y, (6 + r.nextDouble() * 5) * u, r);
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
    p0 = p;
    _codeForest(p, l, x0, x1, r, li, crowns: crowns, old: old);
    _shrubs(p, l, x0, x1, r);
    _floor(p, l, x0, x1, r);
  }

  void _codeForest(
    Path p,
    WoodsLayer l,
    double x0,
    double x1,
    Random r,
    int li, {
    required double crowns,
    required double old,
  }) {
    final hMin = l.height[0], hMax = l.height[1];
    // Start a little before the chunk so its left edge is covered too.
    var prevK = -1.0;
    var x = x0 - r.nextDouble() * h * hMax * .1;
    while (x < x1) {
      final grove =
          _noise(li, x / (240 * u)) * .6 + _noise(li + 20, x / (90 * u)) * .4;
      if (grove < l.clearings) {
        x += 10 * u;
        prevK = -1;
        continue;
      }
      var k = (.1 + .6 * grove + .3 * r.nextDouble()).clamp(0.0, 1.0);
      // Neighbours of the same height merge into one shape: keep them apart.
      if ((k - prevK).abs() < .2) {
        k = k >= prevK ? k + .2 : k - .2;
        if (k > 1 || k < 0) k = k > 1 ? prevK - .2 : prevK + .2;
        k = k.clamp(0.0, 1.0);
      }
      prevK = k;
      final th = h * (hMin + (hMax - hMin) * k);
      final y = ridge(l, x) + 3 * u;
      var tw = 0.0;
      final roll = r.nextDouble();
      if (roll < old) {
        final oh = h * (.45 + r.nextDouble() * .15);
        _oldTree(p, x, y, oh, r);
        tw = oh * .5;
      } else if (roll < old + crowns) {
        _crown(p, x, y, th * .8, th * .55, r);
        tw = th * .55;
      } else if (_odd(l, x, y, th, r, out: (v) => tw = v)) {
        // Drawn by _odd: a dead snag or a young spruce.
      } else {
        // Close trees are stouter: thicker trunks, broader crowns.
        final stout = l.crown < .75 ? 1.6 : (l.crown < .85 ? 1.25 : 1.0);
        // Each tree its own crown: some branch almost to the ground, some lift
        // theirs higher.
        final crown = l.crown < .9
            ? (l.crown * (.85 + r.nextDouble() * .35)).clamp(.4, .94)
            : l.crown;
        tw =
            th *
            l.crown *
            (.24 + r.nextDouble() * .06) *
            (stout > 1.2 ? 1.9 : 1.5) *
            (.95 + r.nextDouble() * .3);
        final half = _spruce(
          p,
          x,
          y,
          th,
          r,
          crown: crown,
          trunk: th * (.016 + r.nextDouble() * .006) * stout,
        );
        // Spacing in the same measure as before: tw was about 1.7 half-widths.
        tw = half * 1.7;
      }
      x += tw * (l.gap[0] + r.nextDouble() * (l.gap[1] - l.gap[0]));
    }
  }

  /// Scale of things on the forest floor per layer (1 = the nearest).
  static const _floorScale = {'deep forest': .62};

  /// Not every tree is a full-grown spruce: about one in six is a dead snag
  /// or a young spruce. Returns false to draw a spruce instead.
  bool _odd(
    WoodsLayer l,
    double x,
    double y,
    double th,
    Random r, {
    required void Function(double) out,
  }) {
    if (!_floorScale.containsKey(l.name)) return false;
    final v = r.nextDouble();
    final tw =
        th * (.016 + r.nextDouble() * .006) * (l.crown < .75 ? 1.6 : 1.25);
    if (v < .07) {
      final sh = th * (.45 + r.nextDouble() * .35);
      _snag(p0!, x, y, sh, max(tw, 1.2 * u), r);
      out(sh * .22);
      return true;
    }
    if (v < .16) {
      final yh = th * (.28 + r.nextDouble() * .2);
      _spruce(p0!, x, y, yh, r);
      out(yh * .3);
      return true;
    }
    return false;
  }

  // The path being built, for _odd (set by _codeForest).
  Path? p0;

  /// A dead tree: broken off, a few bare branches reaching up. Clockwise.
  void _snag(Path p, double x, double y, double h, double tw, Random r) {
    final lean = (r.nextDouble() - .5) * h * .06;
    final top = y - h;
    p
      ..moveTo(x - tw * 1.8, y + 4 * u)
      ..lineTo(x - tw, y - h * .03)
      ..lineTo(x - tw * .6 + lean, top + h * .06)
      ..lineTo(x - tw * .2 + lean, top - h * .03)
      ..lineTo(x + tw * .1 + lean, top + h * .04)
      ..lineTo(x + tw * .4 + lean, top)
      ..lineTo(x + tw * .65 + lean, top + h * .08)
      ..lineTo(x + tw, y - h * .03)
      ..lineTo(x + tw * 1.8, y + 4 * u)
      ..close();
    final n = 3 + r.nextInt(3);
    for (var i = 0; i < n; i++) {
      final by = top + h * (.12 + r.nextDouble() * .6);
      final side = i.isEven ? 1.0 : -1.0;
      // Short, stout stubs: long thin ones read as blades across the trees.
      final len = min(h * (.04 + r.nextDouble() * .05), tw * 5);
      final th = tw * .45;
      final a = Offset(x + side * tw * .2, by + th);
      final b = Offset(x + side * tw * .2, by - th);
      final tip = Offset(
        x + side * (tw + len),
        by - len * (.5 + r.nextDouble() * .5),
      );
      if (side > 0) {
        p
          ..moveTo(b.dx, b.dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(a.dx, a.dy)
          ..close();
      } else {
        p
          ..moveTo(a.dx, a.dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(b.dx, b.dy)
          ..close();
      }
    }
  }

  /// The forest floor: bushes, fallen logs, fern clumps and stumps between
  /// the trees, so the forest grows out of the ground instead of standing on
  /// a line.
  void _floor(Path p, WoodsLayer l, double x0, double x1, Random r) {
    final k = _floorScale[l.name];
    if (k == null) return;
    var x = x0 - 40 * u * k;
    while (x < x1 + 40 * u * k) {
      final y = ridge(l, x) + 3 * u;
      final v = r.nextDouble();
      if (v < .5) {
        // A bush: a few overlapping rounded masses.
        final n = 3 + r.nextInt(4);
        for (var i = 0; i < n; i++) {
          final bw = (14 + r.nextDouble() * 22) * u * k;
          final bh = bw * (.55 + r.nextDouble() * .3);
          final bx =
              x + (i - n / 2) * bw * .45 + (r.nextDouble() - .5) * 6 * u * k;
          p.addOval(
            Rect.fromCenter(
              center: Offset(bx, y - bh * .35),
              width: bw,
              height: bh,
            ),
          );
        }
      } else if (v < .65) {
        // A fallen log, a little tilted, broken at one end.
        final len = (60 + r.nextDouble() * 70) * u * k;
        final th = (5 + r.nextDouble() * 4) * u * k;
        final tilt = (r.nextDouble() - .5) * th * 1.2;
        p
          ..moveTo(x, y - th * .2)
          ..lineTo(x + th * .2, y - th + tilt * .1)
          ..lineTo(x + len - th, y - th - tilt)
          ..lineTo(x + len - th * .4, y - th * 1.5 - tilt)
          ..lineTo(x + len, y - th * .7 - tilt)
          ..lineTo(x + len - th * .3, y + 2 * u - tilt * .5)
          ..lineTo(x + th * .2, y + 2 * u)
          ..close();
        x += len * .6;
      } else if (v < .9) {
        // A fern clump: blades fanning out and arching over.
        final fh = (16 + r.nextDouble() * 18) * u * k;
        final n = 7 + r.nextInt(5);
        for (var i = 0; i < n; i++) {
          final t = i / (n - 1) - .5;
          _blade(
            p,
            x + t * fh * .3,
            y,
            fh * (1 - t.abs() * .5),
            t * fh * 1.6,
            (1.2 + r.nextDouble()) * u * k,
          );
        }
      } else {
        _stump(p, x, y, (6 + r.nextDouble() * 6) * u * k, r);
      }
      x += (30 + r.nextDouble() * 90) * u * k;
    }
  }

  void _shrubs(Path p, WoodsLayer l, double x0, double x1, Random r) {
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

  /// The spruce silhouettes, each scaled to height 1 with the foot of its
  /// trunk at (0, 0). Parsed once.
  /// Each as drawn and mirrored, both wound clockwise like every other shape
  /// in a layer (a mirrored copy wound the other way would cancel a
  /// neighbour where they overlap and punch a hole), and its aspect.
  static final List<(Path, Path, double)> _spruces = [
    for (final d in spruceSvgPaths) _normalised(parseSvgContours(d)),
  ];

  static (Path, Path, double) _normalised(List<List<Offset>> cs) {
    // The shapes have no holes: every contour is a solid piece.
    final cw = [
      for (final c in cs) contourArea(c) > 0 ? c : c.reversed.toList(),
    ];
    final pts = cw.expand((c) => c);
    final x0 = pts.map((o) => o.dx).reduce(min);
    final x1 = pts.map((o) => o.dx).reduce(max);
    final y0 = pts.map((o) => o.dy).reduce(min);
    final y1 = pts.map((o) => o.dy).reduce(max);
    final k = 1 / (y1 - y0), mid = (x0 + x1) / 2;
    Offset norm(Offset o) => Offset((o.dx - mid) * k, (o.dy - y1) * k);
    final mirrored = [for (final c in cw) c.reversed.toList()];
    return (
      contoursToPath(cw, norm),
      contoursToPath(mirrored, (o) {
        final n = norm(o);
        return Offset(-n.dx, n.dy);
      }),
      (x1 - x0) / (y1 - y0),
    );
  }

  /// A spruce from the silhouettes: one of the shapes, mirrored or not, a
  /// little wider or narrower. [crown] below 1 lifts the crown onto a bare
  /// trunk of half-width [trunk]. Returns the crown's half-width.
  double _spruce(
    Path p,
    double x,
    double y,
    double h,
    Random r, {
    double crown = 1,
    double? trunk,
  }) {
    final (asDrawn, mirrored, aspect) = _spruces[r.nextInt(_spruces.length)];
    final shape = r.nextBool() ? asDrawn : mirrored;
    final ch = h * crown;
    final sx = ch * (.85 + r.nextDouble() * .3);
    // The crown's own short trunk stands on top of the bare one.
    final foot = y - (h - ch);
    final m = Float64List(16)
      ..[0] = sx
      ..[5] = ch
      ..[10] = 1
      ..[12] = x
      ..[13] = foot
      ..[15] = 1;
    p.addPath(shape, Offset.zero, matrix4: m);
    if (crown < 1) {
      final tw = trunk ?? ch * .02;
      // Clockwise: up the left side, across the top, down the right.
      p
        ..moveTo(x - tw * 1.7, y + 4 * u)
        ..lineTo(x - tw, y - h * .015)
        ..lineTo(x - tw * .7, foot - ch * .12)
        ..lineTo(x + tw * .7, foot - ch * .12)
        ..lineTo(x + tw, y - h * .015)
        ..lineTo(x + tw * 1.7, y + 4 * u)
        ..close();
    }
    return sx * aspect / 2;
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
