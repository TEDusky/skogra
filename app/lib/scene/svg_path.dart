import 'dart:ui';

/// SVG path data (the `d` attribute) as contours of cubic segments.
///
/// Each contour is [p0, c1, c2, p1, c1, c2, p2, ...]: lines and quadratics
/// are turned into cubics, so a contour reversed is still a valid contour
/// (the same shape, wound the other way).
///
/// Supports M, L, H, V, C, S, Q, T and Z, absolute and relative. Arcs are
/// not supported (the tree shapes do not use them).
List<List<Offset>> parseSvgContours(String d) {
  final tokens = RegExp(
    r'[MmLlHhVvCcSsQqTtZz]|[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?',
  ).allMatches(d).map((m) => m.group(0)!).toList();
  final out = <List<Offset>>[];
  List<Offset>? cur;
  var i = 0;
  var cmd = 'M';
  var x = 0.0, y = 0.0, sx = 0.0, sy = 0.0;
  // Last control point, for S (cubic) and T (quadratic).
  var cx = 0.0, cy = 0.0, qx = 0.0, qy = 0.0;
  var prev = '';
  bool isCmd(String t) => RegExp(r'^[A-Za-z]$').hasMatch(t);
  double n() => double.parse(tokens[i++]);

  void cubic(double x1, double y1, double x2, double y2, double ex, double ey) {
    cur!.addAll([Offset(x1, y1), Offset(x2, y2), Offset(ex, ey)]);
  }

  void line(double ex, double ey) => cubic(x, y, ex, ey, ex, ey);

  void quad(double qcx, double qcy, double ex, double ey) => cubic(
    x + (qcx - x) * 2 / 3,
    y + (qcy - y) * 2 / 3,
    ex + (qcx - ex) * 2 / 3,
    ey + (qcy - ey) * 2 / 3,
    ex,
    ey,
  );

  while (i < tokens.length) {
    if (isCmd(tokens[i])) cmd = tokens[i++];
    final up = cmd.toUpperCase();
    final rel = cmd != up;
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    switch (up) {
      case 'M':
        x = ox + n();
        y = oy + n();
        sx = x;
        sy = y;
        cur = [Offset(x, y)];
        out.add(cur);
        // Further pairs after a moveto are linetos.
        cmd = rel ? 'l' : 'L';
      case 'L':
        final ex = ox + n(), ey = oy + n();
        line(ex, ey);
        x = ex;
        y = ey;
      case 'H':
        final ex = ox + n();
        line(ex, y);
        x = ex;
      case 'V':
        final ey = oy + n();
        line(x, ey);
        y = ey;
      case 'C' || 'S':
        double x1, y1;
        if (up == 'C') {
          x1 = ox + n();
          y1 = oy + n();
        } else {
          final smooth = prev == 'C' || prev == 'S';
          x1 = smooth ? 2 * x - cx : x;
          y1 = smooth ? 2 * y - cy : y;
        }
        cx = ox + n();
        cy = oy + n();
        final ex = ox + n(), ey = oy + n();
        cubic(x1, y1, cx, cy, ex, ey);
        x = ex;
        y = ey;
      case 'Q' || 'T':
        if (up == 'Q') {
          qx = ox + n();
          qy = oy + n();
        } else {
          final smooth = prev == 'Q' || prev == 'T';
          qx = smooth ? 2 * x - qx : x;
          qy = smooth ? 2 * y - qy : y;
        }
        final ex = ox + n(), ey = oy + n();
        quad(qx, qy, ex, ey);
        x = ex;
        y = ey;
      case 'Z':
        if (x != sx || y != sy) line(sx, sy);
        x = sx;
        y = sy;
      default:
        throw FormatException('Unsupported SVG path command $cmd');
    }
    prev = up;
  }
  return out.where((c) => c.length > 3).toList();
}

/// Twice the signed area of a contour's control polygon: positive when it
/// winds clockwise on screen (y down).
double contourArea(List<Offset> c) {
  var a = 0.0;
  for (var i = 0; i < c.length; i++) {
    final p = c[i], q = c[(i + 1) % c.length];
    a += p.dx * q.dy - q.dx * p.dy;
  }
  return a;
}

/// A path from contours, every point mapped through [map].
Path contoursToPath(List<List<Offset>> cs, Offset Function(Offset) map) {
  final p = Path();
  for (final c in cs) {
    final s = map(c[0]);
    p.moveTo(s.dx, s.dy);
    for (var i = 1; i + 2 < c.length; i += 3) {
      final a = map(c[i]), b = map(c[i + 1]), e = map(c[i + 2]);
      p.cubicTo(a.dx, a.dy, b.dx, b.dy, e.dx, e.dy);
    }
    p.close();
  }
  return p;
}

/// A cheaper path from contours: straight lines through the segment ends
/// only. Small shapes (a tree a few dozen pixels tall) look the same, and
/// lines cost far less to fill than curves.
Path contoursToPolygon(List<List<Offset>> cs, Offset Function(Offset) map) {
  final p = Path();
  for (final c in cs) {
    final s = map(c[0]);
    p.moveTo(s.dx, s.dy);
    for (var i = 3; i < c.length; i += 3) {
      final e = map(c[i]);
      p.lineTo(e.dx, e.dy);
    }
    p.close();
  }
  return p;
}
