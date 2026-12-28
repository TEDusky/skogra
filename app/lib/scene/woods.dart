import 'dart:math';
import 'dart:ui';

import 'landmark_art.dart';

/// What grows on a layer.
enum Growth {
  /// Big mountains, each its own shape with a face in the moonlight and
  /// snow on the high ones. Drawn by the scene from [WoodsGeometry.mountains],
  /// not from chunks.
  massif,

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

/// One mountain of a massif layer, in layer coordinates: the whole shape,
/// the face in the moonlight, its snow and the part of the snow in the
/// moonlight. Each is drawn in its own tone over the one before.
class Mountain {
  const Mountain({
    required this.x0,
    required this.x1,
    required this.height,
    required this.body,
    required this.lit,
    required this.snow,
    required this.snowLit,
    this.site,
  });

  /// Left and right foot.
  final double x0, x1;
  final double height;
  final Path body, lit, snow, snowLit;

  /// Now and then, something built on it: a castle, a chapel, a homestead.
  final Landmark? site;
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
    this.uniform = false,
    this.landmarks = 0,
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

  /// Trees all of one cut (no per-tree outline, droop or odd boughs): for
  /// the rows close up, where differences read as faults.
  final bool uniform;

  /// For mountains: how often one has something built on it (0 = never).
  final double landmarks;

  bool get lit => albedo != const Color(0xFF000000);
}

const _noLight = Color(0xFF000000);

const woodsLayers = <WoodsLayer>[
  // Big mountains, far off: they hardly move, and the tall ones keep snow.
  WoodsLayer(
    name: 'far mountains',
    px: .04,
    py: .35,
    depth: .2,
    albedo: _noLight,
    base: .63,
    amp: 0,
    growth: Growth.massif,
    gap: [300, 420],
    height: [.3, .42],
    mist: true,
    mistA: .3,
  ),
  WoodsLayer(
    name: 'near mountains',
    px: .09,
    py: .42,
    depth: .34,
    albedo: _noLight,
    base: .655,
    amp: 0,
    growth: Growth.massif,
    gap: [170, 260],
    landmarks: .2,
    height: [.12, .2],
    mist: true,
  ),
  // A band of small spruces at the foot of the mountains, close together.
  WoodsLayer(
    name: 'far forest',
    px: .2,
    py: .48,
    depth: .46,
    albedo: _noLight,
    base: .655,
    amp: .01,
    growth: Growth.spires,
    gap: [.3, .6],
    height: [.045, .09],
    crown: .95,
    mist: true,
  ),
  // The forest by the trail: tall spruces, their trunks standing in the fog.
  WoodsLayer(
    name: 'forest',
    px: .42,
    py: .6,
    depth: .66,
    albedo: Color(0xFF3A4A3E),
    base: .715,
    amp: .014,
    growth: Growth.spires,
    gap: [.4, .85],
    height: [.14, .3],
    shrubs: .012,
    crown: .84,
    mist: true,
    mistA: .3,
  ),
  // A few big spruces between the forest and the path, closer to the
  // wanderer: bare trunks rising out of the fog, far apart so they frame the
  // forest behind instead of hiding it.
  WoodsLayer(
    name: 'near forest',
    px: .62,
    py: .75,
    depth: .78,
    albedo: Color(0xFF5A6848),
    base: .775,
    amp: .012,
    growth: Growth.spires,
    gap: [.9, 2.2],
    height: [.32, .55],
    clearings: .3,
    crown: .72,
    uniform: true,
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

  /// Ridge height at layer-x [x]: the ground rolls gently.
  double ridge(WoodsLayer l, double x) {
    final i = _index(l);
    final ph1 = i * 1.7 + 0.3, ph2 = i * 2.9 + 1.1;
    final s = u * 1.6;
    return h * l.base +
        h *
            l.amp *
            (sin(x / (97 * s) + ph1) +
                .6 * sin(x / (41 * s) + ph2) +
                .3 * sin(x / (211 * s) + ph1 * 2));
  }

  /// Ground height on the path at world x (the path has parallax 1): its
  /// gentle roll, but level where a light stands (see [setFlats]).
  double ground(double x) {
    final g = ridge(pathLayer, x);
    if (_flats.isEmpty) return g;
    final e = _flatEase;
    // The first level stretch whose easing has not ended before x.
    var lo = 0, hi = _flats.length;
    while (lo < hi) {
      final m = (lo + hi) >> 1;
      if (_flats[m].$2 + e < x) {
        lo = m + 1;
      } else {
        hi = m;
      }
    }
    if (lo == _flats.length) return g;
    final (a, b, level) = _flats[lo];
    if (x < a - e) return g;
    final d = x < a ? a - x : (x > b ? x - b : 0.0);
    final t = (1 - d / e).clamp(0.0, 1.0);
    return g + (level - g) * t * t * (3 - 2 * t);
  }

  /// Level stretches of the path, (from, to, height), in order and apart.
  List<(double, double, double)> _flats = const [];

  /// How far the ground takes to ease from a level stretch back to its roll.
  double get _flatEase => 140 * u;

  /// Makes the path level over each stretch (from, to) of world x, sorted
  /// and apart: where a light, its board and the wanderer stand, so nothing
  /// wide stands half in the air on a slope. Each at the mean height of the
  /// ground it replaces, easing back into the roll on either side. Returns
  /// whether anything changed (the path is then rebuilt).
  bool setFlats(List<(double, double)> stretches) {
    final next = [
      for (final (a, b) in stretches)
        (
          a,
          b,
          (ridge(pathLayer, a) +
                  ridge(pathLayer, (a + b) / 2) +
                  ridge(pathLayer, b)) /
              3,
        ),
    ];
    if (next.length == _flats.length) {
      var same = true;
      for (var i = 0; i < next.length && same; i++) {
        same = next[i].$1 == _flats[i].$1 && next[i].$2 == _flats[i].$2;
      }
      if (same) return false;
    }
    _flats = next;
    final pi = _index(pathLayer);
    _cache.removeWhere((key, _) => key ~/ 100000 == pi);
    return true;
  }

  double _hash(int a, int b, int c) {
    var x = (a * 73856093) ^ (b * 19349663) ^ (c * 83492791) ^ seed;
    x = (x ^ (x >> 13)) * 1274126177;
    x = x ^ (x >> 16);
    return (x & 0xFFFFFF) / 0xFFFFFF;
  }

  final _mountainCache = <int, Mountain>{};

  /// The mountains of a massif layer that reach into layer-x [x0, x1], back
  /// to front: the tall ones stand behind, the lower ones in front of them.
  List<Mountain> mountains(WoodsLayer l, double x0, double x1) {
    final li = _index(l);
    final step = (l.gap[0] + l.gap[1]) / 2 * u;
    // The widest a mountain can be on either side of its peak.
    final reach = h * l.height[1] * 1.3 * 2;
    final a = ((x0 - reach) / step).floor(), b = ((x1 + reach) / step).ceil();
    final out = <Mountain>[];
    for (var k = a; k <= b; k++) {
      final m = _mountainCache.putIfAbsent(
        li * 100000 + k + 50000,
        () => _mountain(l, li, k, step),
      );
      if (m.x1 >= x0 && m.x0 <= x1) out.add(m);
    }
    out.sort((p, q) => q.height.compareTo(p.height));
    return out;
  }

  /// One mountain: steep near the peak, easing out towards the foot, each
  /// side its own length. The moon is to the right: the right flank down
  /// from the peak to a jagged crease is its lit face. A high one has snow
  /// with a ragged lower edge.
  Mountain _mountain(WoodsLayer l, int li, int k, double step) {
    final r = Random(seed * 31 + li * 7919 + k * 104729);
    final x = k * step + (r.nextDouble() - .5) * step * .6;
    var mh = h * (l.height[0] + r.nextDouble() * (l.height[1] - l.height[0]));
    // Now and then one towers over the rest.
    if (r.nextDouble() > .75) mh *= 1.3;
    // Now and then, something built on it. Its own dice: the mountain is
    // as it would be without, only never so low that the forest in front
    // hides what is on top.
    final kind = _landmark(l, li, k);
    if (kind != null) mh = max(mh, h * .24);
    final base = h * l.base;
    final top = Offset(x, base - mh);

    // Points from the peak down one side: x moving out, y only down.
    List<Offset> side(double s) {
      final sw = mh * (1.2 + r.nextDouble() * .7);
      final n = 6 + r.nextInt(3);
      final pts = <Offset>[top];
      for (var i = 1; i <= n; i++) {
        final t = i / n;
        final fx = t + (r.nextDouble() - .5) * .6 / n;
        final fy = pow(t, .85) + (r.nextDouble() - .5) * .5 / n;
        var y = top.dy + mh * 1.15 * fy;
        if (y < pts.last.dy + 1) y = pts.last.dy + 1;
        pts.add(Offset(x + s * sw * fx, y));
      }
      return pts;
    }

    final right = side(1), left = side(-1);

    // Something built on it: a castle, a ruin or a chapel on its rock on
    // the peak; a homestead on the hilltop, cut flat for it.
    final unit = h * .032;
    Offset? foot;
    if (kind == LandmarkKind.homestead) {
      final half = unit * LandmarkArt.terrace / 2;
      for (final (pts, s) in [(right, 1.0), (left, -1.0)]) {
        for (var i = 1; i < pts.length; i++) {
          pts[i] = pts[i].translate(s * half, 0);
        }
        pts.insert(1, top.translate(s * half, .5));
      }
      foot = top;
    } else if (kind != null) {
      foot = top.translate(0, unit * .35);
    }

    // Where a side passes height [y] (the sides only go down).
    double xAt(List<Offset> pts, double y) {
      for (var i = 1; i < pts.length; i++) {
        if (pts[i].dy >= y) {
          final a = pts[i - 1], b = pts[i];
          return a.dx + (b.dx - a.dx) * (y - a.dy) / (b.dy - a.dy);
        }
      }
      return pts.last.dx;
    }

    // Clockwise: peak, down the right, along the bottom, up the left.
    final body = Path()..moveTo(top.dx, top.dy);
    for (final o in right.skip(1)) {
      body.lineTo(o.dx, o.dy);
    }
    body
      ..lineTo(right.last.dx, h * 2.4)
      ..lineTo(left.last.dx, h * 2.4);
    for (final o in left.reversed) {
      body.lineTo(o.dx, o.dy);
    }
    body.close();

    // The lit face: down the right ridge, then back up a jagged crease.
    final ly = top.dy + mh * (.55 + r.nextDouble() * .3);
    final lx = xAt(right, ly);
    final creaseFoot = Offset(x + (lx - x) * (.1 + r.nextDouble() * .25), ly);
    final lit = Path()..moveTo(top.dx, top.dy);
    for (final o in right.skip(1).where((o) => o.dy < ly)) {
      lit.lineTo(o.dx, o.dy);
    }
    lit
      ..lineTo(lx, ly)
      ..lineTo(creaseFoot.dx, creaseFoot.dy);
    const creaseN = 4;
    for (var j = creaseN - 1; j > 0; j--) {
      final f = j / creaseN;
      final cx = x + (creaseFoot.dx - x) * f;
      final cy = top.dy + (ly - top.dy) * f;
      // The crease wanders a little either way, never out of the face.
      lit.lineTo(cx + (r.nextDouble() - .5) * mh * .08 * f, cy);
    }
    lit.close();
    // Spurs: ridges running down from a shoulder towards us, their sides
    // to the moon lit too. A thin sliver below a point of each side.
    for (final (pts, s) in [(left, -1.0), (right, 1.0)]) {
      for (var i = 2; i < pts.length - 2; i++) {
        if (r.nextDouble() > .35) continue;
        final a = pts[i];
        final len = mh * (.18 + r.nextDouble() * .2);
        // Towards the middle of the mountain and down.
        final inward = -s * len * (.25 + r.nextDouble() * .25);
        final b = Offset(a.dx + inward, a.dy + len);
        final c = Offset(a.dx + inward - s * len * .12, a.dy + len * .8);
        // Clockwise either side, like the face it may overlap.
        final (p, q) = s > 0 ? (b, c) : (c, b);
        lit
          ..moveTo(a.dx, a.dy)
          ..lineTo(p.dx, p.dy)
          ..lineTo(q.dx, q.dy)
          ..close();
      }
    }

    // Snow above a ragged line on the high ones.
    final snowF = ((mh / h - .24) * 1.6).clamp(0.0, .34);
    final snow = Path();
    if (snowF > .04) {
      final sy = top.dy + mh * snowF;
      final rx = xAt(right, sy), lx2 = xAt(left, sy);
      snow.moveTo(top.dx, top.dy);
      for (final o in right.skip(1).where((o) => o.dy < sy)) {
        snow.lineTo(o.dx, o.dy);
      }
      snow.lineTo(rx, sy);
      // Irregular: teeth of different widths, most short, now and then a
      // long tongue of snow down a gully.
      var f = 0.0, down = true;
      while (true) {
        f += .04 + r.nextDouble() * .11;
        if (f >= 1) break;
        final dy = down
            ? mh *
                  (r.nextDouble() < .25
                      ? .1 + r.nextDouble() * .12
                      : .02 + r.nextDouble() * .05)
            : mh * r.nextDouble() * .015;
        snow.lineTo(rx + (lx2 - rx) * f, sy + dy);
        down = !down;
      }
      snow.lineTo(lx2, sy);
      for (final o in left.skip(1).where((o) => o.dy < sy).toList().reversed) {
        snow.lineTo(o.dx, o.dy);
      }
      snow.close();
    }
    final snowLit = snowF > .04
        ? Path.combine(PathOperation.intersect, snow, lit)
        : Path();
    return Mountain(
      x0: left.last.dx,
      x1: right.last.dx,
      height: mh,
      body: body,
      lit: lit,
      snow: snow,
      snowLit: snowLit,
      site: kind == null
          ? null
          : LandmarkArt.build(
              kind,
              foot!,
              unit,
              Random(seed * 13 + li * 389 + k * 7907),
              hill: body,
              moonSide: lit,
            ),
    );
  }

  /// Whether mountain [k] of [l] has something built on it, and what. Never
  /// two side by side. The first hill past the start always has a castle,
  /// so the first look at the woods already has something in it; the rest
  /// come by chance, a dozen lights or so apart.
  LandmarkKind? _landmark(WoodsLayer l, int li, int k) {
    if (l.landmarks == 0) return null;
    if (k == 1) return LandmarkKind.castle;
    bool has(int k) => k == 1 || _hash(li, k, 4471) < l.landmarks;
    if (k == 2 || !has(k) || has(k - 1)) return null;
    final roll = _hash(li, k, 9311);
    return roll < .32
        ? LandmarkKind.ruin
        : roll < .56
        ? LandmarkKind.castle
        : roll < .78
        ? LandmarkKind.chapel
        : LandmarkKind.homestead;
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
    // The path is level where the lights stand.
    double top(double x) => l == pathLayer ? ground(x) : ridge(l, x);
    final stepX = 6 * u;
    p.moveTo(x0, top(x0));
    for (var x = x0; x <= x1; x += stepX) {
      p.lineTo(x, top(x));
    }
    p.lineTo(x1, top(x1));
    p.lineTo(x1, h * 2.4);
    p.lineTo(x0, h * 2.4);
    p.close();

    double gap() => (l.gap[0] + r.nextDouble() * (l.gap[1] - l.gap[0])) * u;
    double height() =>
        h * (l.height[0] + r.nextDouble() * (l.height[1] - l.height[0]));

    switch (l.growth) {
      case Growth.massif:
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
          final y = ground(x);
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

  /// A big spruce rooted on the path at world [x]: the crown high on a bare
  /// trunk, roots flaring into the ground.
  Path giant(double x, int seed) {
    final r = Random(seed);
    final p = Path();
    final th = h * (1.0 + r.nextDouble() * .2);
    final tk = th * .02;
    // Rooted at the lowest ground under the roots, so on a slope the
    // downhill side does not stand in the air (the path, drawn over it,
    // hides what is below the ground uphill).
    final y =
        [ground(x - tk * 3.2), ground(x), ground(x + tk * 3.4)].reduce(max) +
        3 * u;
    // Out in the open by the path a spruce keeps its boughs almost to the
    // ground (only in the dense forest do the trunks stand bare), and a tall
    // old one is slim.
    _spruce(
      p,
      x,
      y,
      th,
      r,
      crown: .87 + r.nextDouble() * .07,
      trunk: tk,
      slim: .72,
      vary: false,
    );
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
    final rock = r.nextDouble() < .75;
    final s = rock
        ? (2.5 + r.nextDouble() * r.nextDouble() * 9) * u
        : (6 + r.nextDouble() * 5) * u;
    // Sat on the lowest ground under it, like the big trees.
    final y = [ground(x - s), ground(x), ground(x + s)].reduce(max) + 2 * u;
    if (rock) {
      _rock(p, x, y, s, r);
    } else {
      _stump(p, x, y, s, r);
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
          vary: !l.uniform,
        );
        // Spacing in the same measure as before: tw was about 1.7 half-widths.
        tw = half * 1.7;
      }
      x += tw * (l.gap[0] + r.nextDouble() * (l.gap[1] - l.gap[0]));
    }
  }

  /// Scale of things on the forest floor per layer (1 = the nearest).
  static const _floorScale = {'forest': .62};

  /// Not every tree is a full-grown spruce: about one in ten is a young one.
  /// Returns false to draw a full-grown spruce instead.
  bool _odd(
    WoodsLayer l,
    double x,
    double y,
    double th,
    Random r, {
    required void Function(double) out,
  }) {
    if (!_floorScale.containsKey(l.name)) return false;
    if (r.nextDouble() < .1) {
      final yh = th * (.28 + r.nextDouble() * .2);
      _spruce(p0!, x, y, yh, r);
      out(yh * .3);
      return true;
    }
    return false;
  }

  // The path being built, for _odd (set by _codeForest).
  Path? p0;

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

  /// A spruce in the same language as the mountains: straight edges, a sharp
  /// tip, and tiers of branches cut as a sawtooth whose teeth droop a little.
  /// Each side has its own branch lengths and the tip leans a little. With
  /// [vary], further back, each tree also gets its own outline (a little
  /// slimmer or fuller), width, droop and lean, and now and then a short or a
  /// long bough. Close up the trees stay [vary] = false: all of one cut, so
  /// the front rows read as one forest. [crown] below 1 lifts the crown onto
  /// a bare trunk of half-width [trunk]. [slim] narrows the whole crown.
  /// Clockwise. Returns the crown's half-width.
  double _spruce(
    Path p,
    double x,
    double y,
    double h,
    Random r, {
    double crown = 1,
    double? trunk,
    double slim = 1,
    bool vary = true,
  }) {
    final ch = h * crown;
    final top = y - h;
    // The crown ends a little above where the trunk comes out of it.
    final cb = y - (h - ch) - ch * .04;
    final hw = ch * ((vary ? .17 : .18) + r.nextDouble() * .07) * slim;
    // More tiers on bigger trees: every tier about the same size on screen.
    final n =
        (ch / (13 * u)).round().clamp(5, 26) +
        (vary ? r.nextInt(3) - 1 : r.nextInt(2));
    final step = (cb - top) / n;
    final lean = (r.nextDouble() - .5) * hw * (vary ? .4 : .25);
    // The tree's own character: below 1 it fills out a little faster under
    // the tip, above 1 it widens more slowly. Kept near 1: further out the
    // trees turn into blobs or needles.
    final form = vary ? .84 + r.nextDouble() * .24 : .92;
    final droop = vary ? .75 + r.nextDouble() * .4 : 1.0;
    final notch = vary ? .52 + r.nextDouble() * .14 : .5;
    final big = ch > 220 * u;

    // One side, from just below the tip down: each tier's branch tip, out
    // and drooping, then back in and a little up under it.
    List<Offset> side(double s) {
      final pts = <Offset>[];
      for (var i = 1; i <= n; i++) {
        final t = i / n;
        final ty = top + step * i;
        final cx = x + lean * (1 - t);
        // Widest about four fifths down, then the boughs get shorter again:
        // the crown rounds off at the bottom instead of ending in a skirt.
        // A crown high on a bare trunk rounds off more. Close up only the two
        // lowest tiers are shorter.
        final taper = !vary
            ? (i == n ? .68 : (i == n - 1 ? .86 : 1.0))
            : t < .76
            ? 1.0
            : 1 - (crown < .9 ? .48 : .36) * pow((t - .76) / .24, 1.4);
        // Now and then a short bough or a long one.
        final v = vary ? r.nextDouble() : .5;
        final odd = v < .1 ? .72 : (v > .94 ? 1.1 : 1.0);
        final bw =
            hw * pow(t, form) * taper * (.78 + r.nextDouble() * .34) * odd;
        final tip = Offset(
          cx + s * bw,
          ty + step * (.2 + r.nextDouble() * .2) * droop,
        );
        if (big && i > 2) {
          // On a big tree the long edge of each tier gets a small tooth of
          // its own, so it does not read as one ruler line.
          final m = Offset.lerp(pts.last, tip, .55)!;
          pts
            ..add(Offset(m.dx + s * bw * .03, m.dy + step * .09))
            ..add(Offset(m.dx - s * bw * .01, m.dy + step * .04));
        }
        pts.add(tip);
        if (i < n) {
          pts.add(
            Offset(
              cx + s * bw * (notch + r.nextDouble() * .18),
              ty + step * (.02 + r.nextDouble() * .1),
            ),
          );
        }
      }
      return pts;
    }

    final right = side(1), left = side(-1);
    final tw = trunk ?? max(ch * .022, .8 * u);
    p.moveTo(x + lean, top);
    for (final o in right) {
      p.lineTo(o.dx, o.dy);
    }
    // Under the lowest tier up and in to the trunk (the boughs hang from it),
    // down the trunk, and up the other side.
    p
      ..lineTo(x + tw, cb - step * .9)
      ..lineTo(x + tw * 1.15, y - h * .015)
      ..lineTo(x + tw * 1.7, y + 4 * u)
      ..lineTo(x - tw * 1.7, y + 4 * u)
      ..lineTo(x - tw * 1.15, y - h * .015)
      ..lineTo(x - tw, cb - step * .9);
    for (final o in left.reversed) {
      p.lineTo(o.dx, o.dy);
    }
    p.close();
    return hw;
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
