import 'dart:math';
import 'dart:ui';

/// What stands, now and then, on a hill far off: so the mountains are not
/// quite empty. A ruin and a castle on their rock, a chapel, a homestead on
/// a hilltop levelled for it.
enum LandmarkKind { ruin, castle, chapel, homestead }

/// A landmark as the scene draws it, in layer coordinates: the ground it
/// stands on (a rock, a levelled top) in the hill's own tones, lit where the
/// hill under it is, so it grows out of the hill without a seam; then the
/// building, its faces turned to the moon, and the windows with a light in
/// them.
class Landmark {
  const Landmark(
    this.kind,
    this.ground,
    this.groundLit,
    this.body,
    this.lit,
    this.windows,
  );

  final LandmarkKind kind;

  final Path ground, groundLit, body, lit;
  final List<Rect> windows;
}

/// Drawn in the language of the mountains: straight edges, flat faces, no
/// hairlines. Everything stands on [foot] (the ground under its middle) and
/// is measured in [s], about a third of its height. Shapes wind clockwise,
/// so they join under non-zero fill.
class LandmarkArt {
  LandmarkArt._();

  /// How wide a flat stretch the homestead needs, in units of s.
  static const terrace = 3.4;

  /// [hill] is the mountain it stands on and [moonSide] that mountain's lit
  /// face: the ground takes its light from them.
  static Landmark build(
    LandmarkKind k,
    Offset foot,
    double s,
    Random r, {
    required Path hill,
    required Path moonSide,
  }) {
    final b = _Builder(foot, s, r);
    switch (k) {
      case LandmarkKind.ruin:
        b.ruin();
      case LandmarkKind.castle:
        b.castle();
      case LandmarkKind.chapel:
        b.chapel();
      case LandmarkKind.homestead:
        b.homestead();
    }
    return b.done(k, hill, moonSide);
  }
}

class _Builder {
  _Builder(this.o, this.s, this.r);

  final Offset o;
  final double s;
  final Random r;
  final _ground = Path();
  final _body = Path();
  final _lit = Path();
  final _holes = Path();
  final _windows = <Rect>[];

  Offset _p(double x, double y) => o + Offset(x * s, y * s);

  void _poly(Path path, List<(double, double)> pts) =>
      path.addPolygon([for (final (x, y) in pts) _p(x, y)], true);

  /// From [x0] to [x1], from the ground (0) up to [top] (negative).
  void _rect(
    Path path,
    double x0,
    double top,
    double x1, [
    double bottom = 0,
  ]) => _poly(path, [(x0, top), (x1, top), (x1, bottom), (x0, bottom)]);

  /// The rock it stands on, reaching down into the hill: wider than the
  /// peak at first, then narrower than the slopes, so it shows as an
  /// outcrop and sinks into the mountain below.
  void _rock(double half) {
    final j = .1 + r.nextDouble() * .15;
    _poly(_ground, [
      (-half, -.05),
      (half, -.05),
      (half + .12, .45),
      (half + .05 + j, .8),
      (half + .45, 1.7),
      (-half - .45, 1.7),
      (-half - .1 - j, .9),
      (-half - .05, .4),
    ]);
  }

  /// A wall or tower from the ground up to [top], with battlements, its side
  /// towards the moon lit.
  void _tower(double x0, double x1, double top, {bool merlons = false}) {
    if (!merlons) {
      _rect(_body, x0, top, x1);
    } else {
      // Merlons and gaps across the top, a merlon at each end.
      final n = max(1, ((x1 - x0) / .22).round() ~/ 2) * 2 + 1;
      final mw = (x1 - x0) / n;
      final pts = <(double, double)>[(x0, 0)];
      for (var i = 0; i < n; i++) {
        final up = i.isEven ? top - .14 : top;
        pts
          ..add((x0 + i * mw, up))
          ..add((x0 + (i + 1) * mw, up));
      }
      pts.add((x1, 0));
      _poly(_body, pts);
    }
    _rect(_lit, x1 - (x1 - x0) * .3, top - .14, x1);
  }

  /// A pointed roof over [x0, x1] from [eave] up [height]; its moon side lit.
  void _spire(double x0, double x1, double eave, double height) {
    final m = (x0 + x1) / 2, e = (x1 - x0) * .12;
    _poly(_body, [(x0 - e, eave), (m, eave - height), (x1 + e, eave)]);
    _poly(_lit, [(m, eave - height), (x1 + e, eave), (m, eave)]);
  }

  /// A window with a light in it: [x], [y] its top left.
  void _window(double x, double y, double w, double h, double chance) {
    if (r.nextDouble() >= chance) return;
    final a = _p(x, y), b = _p(x + w, y + h);
    _windows.add(Rect.fromPoints(a, b));
  }

  void ruin() {
    _rock(.95);
    // The keep, broken off: a ragged top, and an empty window the sky
    // shows through.
    _poly(_body, [
      (-.58, 0),
      (-.58, -.95),
      (-.45, -1.12),
      (-.32, -1.0),
      (-.18, -1.32),
      (-.03, -1.16),
      (.1, -1.24),
      (.12, 0),
    ]);
    _poly(_holes, [
      (-.4, -.56),
      (-.4, -.82),
      (-.33, -.92),
      (-.26, -.82),
      (-.26, -.56),
    ]);
    // A wall running down to the right, its top broken in steps.
    _poly(_body, [
      (.1, 0),
      (.1, -.62),
      (.27, -.5),
      (.38, -.56),
      (.58, -.33),
      (.74, -.4),
      (.88, -.15),
      (.98, 0),
    ]);
    _rect(_lit, -.04, -1.3, .12);
    _rect(_lit, .7, -.42, .98);
  }

  void castle() {
    _rock(1.05);
    _tower(-1.0, 1.0, -.44, merlons: true);
    _tower(-1.1, -.78, -.8);
    _spire(-1.1, -.78, -.8, .42);
    _tower(-.52, .2, -1.16, merlons: true);
    _tower(.28, .6, -1.55);
    _spire(.28, .6, -1.55, .66);
    _window(-.24, -.92, .11, .17, .7);
    _window(.39, -1.28, .09, .15, .5);
    _window(-.98, -.62, .08, .12, .3);
  }

  void chapel() {
    _rock(.85);
    // A tower with a sharp spire, the nave and its roof, a round end.
    _tower(-.82, -.46, -1.06);
    _spire(-.82, -.46, -1.06, .82);
    _rect(_body, -.46, -.5, .42);
    _poly(_body, [(-.48, -.5), (-.42, -.8), (.3, -.8), (.48, -.5)]);
    _poly(_body, [(.42, 0), (.42, -.44), (.56, -.4), (.66, -.24), (.68, 0)]);
    _poly(_lit, [(.3, -.8), (.48, -.5), (.38, -.5)]);
    _poly(_lit, [(.56, -.4), (.66, -.24), (.68, 0), (.58, 0)]);
    _window(-.04, -.38, .09, .15, .45);
    _window(-.68, -.84, .08, .13, .3);
  }

  void homestead() {
    // Level ground under it all, so no gap shows on the flattened top.
    _rect(_ground, -1.6, 0, 1.6, .5);
    // The house, its gable end towards us, a chimney.
    _rect(_body, -1.4, -.44, -.52);
    _poly(_body, [(-1.5, -.44), (-.96, -.95), (-.42, -.44)]);
    _rect(_body, -.74, -.98, -.62, -.6);
    _poly(_lit, [(-.96, -.95), (-.42, -.44), (-.96, -.44)]);
    _rect(_lit, -.66, -.44, -.52);
    _window(-1.12, -.34, .14, .14, .85);
    // The barn beside it, long side on, under a low roof.
    _rect(_body, -.3, -.36, .78);
    _poly(_body, [(-.38, -.36), (-.24, -.7), (.72, -.7), (.86, -.36)]);
    _poly(_lit, [(.72, -.7), (.86, -.36), (.7, -.36)]);
    _window(.12, -.26, .12, .11, .35);
    // A spruce by the barn.
    _poly(_body, [(.98, -.1), (1.2, -.95), (1.42, -.1)]);
    _poly(_body, [(1.04, -.55), (1.2, -1.25), (1.36, -.55)]);
    _rect(_body, 1.16, -.12, 1.24);
    _poly(_lit, [(1.2, -1.25), (1.36, -.55), (1.2, -.55)]);
    _poly(_lit, [(1.2, -.95), (1.42, -.1), (1.2, -.1)]);
  }

  Landmark done(LandmarkKind kind, Path hill, Path moonSide) {
    final body = _holes.getBounds().isEmpty
        ? _body
        : Path.combine(PathOperation.difference, _body, _holes);
    // Only what is there catches the moon: the lit faces kept to the shape.
    final lit = Path.combine(PathOperation.intersect, _lit, body);
    // The ground is lit where the hill under it is, and where it stands out
    // past the hill on the moon's side; the rest keeps the hill's shadow.
    // Its dark part is cut around the lit one, not laid under it, so no
    // dark edge shows through.
    final big = 100 * s;
    final moonward = Path()
      ..addRect(Rect.fromLTRB(o.dx, o.dy - big, o.dx + big, o.dy + big));
    final groundLit = Path.combine(
      PathOperation.union,
      Path.combine(PathOperation.intersect, _ground, moonSide),
      Path.combine(
        PathOperation.intersect,
        Path.combine(PathOperation.difference, _ground, hill),
        moonward,
      ),
    );
    final ground = Path.combine(PathOperation.difference, _ground, groundLit);
    return Landmark(kind, ground, groundLit, body, lit, _windows);
  }
}
