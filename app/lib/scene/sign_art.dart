import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart'
    show
        Canvas,
        Color,
        Offset,
        Paint,
        PaintingStyle,
        Path,
        Rect,
        Size,
        StrokeCap;

import 'palette.dart';

/// The wooden board past each light (to its right): a marker that something got
/// finished here. No text (labels are long; Detail shows them). Dark wood on
/// two posts: a silhouette in the dark, faintly warmed by its own light.
///
/// Local coordinates: origin on the ground under the middle of the board,
/// dp (not object units), y up is negative.
class SignArt {
  SignArt._();

  /// Board size: a little different for each board ([seed]).
  static Size size(int seed, double u) {
    final r = Random(seed ^ 0x5bd1);
    return Size((48 + r.nextDouble() * 14) * u, (21 + r.nextDouble() * 5) * u);
  }

  /// Height of the bottom of the board above the ground.
  static double lift(double u) => 24 * u;

  /// [light]: colour of the light it stands by. [lit]: how much of it reaches
  /// the board, 0..1. [alpha]: fade while the light is being lit. [dim]: the
  /// tag filter is on and this receipt does not match.
  static void draw(
    Canvas c,
    double u, {
    required int seed,
    required Color light,
    required double lit,
    double alpha = 1,
    bool dim = false,
  }) {
    if (alpha <= 0) return;
    final r = Random(seed);
    final sz = size(seed, u);
    final bw = sz.width, bh = sz.height;
    final bottom = -lift(u);
    final top = bottom - bh;

    final fade = alpha < 1;
    if (fade) {
      c.saveLayer(
        Rect.fromLTRB(-bw, top - 10 * u, bw, 6 * u),
        Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
      );
    }

    // Wood: ink in the dark, warm brown where the light falls on it.
    final l = dim ? 0.0 : lit.clamp(0.0, 1.0);
    final tint = mixColor(const Color(0xFF8A6040), light, .3);
    final board = mixColor(Pal.objectInk, tint, l * .09);
    final post = mixColor(Pal.objectInk, tint, l * .05);
    final grain = mixColor(Pal.objectInk, tint, l * .035);

    // Posts: a little uneven, pointed, sunk into the ground.
    final paint = Paint()..color = post;
    final px = bw / 2 - 11 * u;
    for (final s in [-1.0, 1.0]) {
      final x = s * px + (r.nextDouble() - .5) * 2 * u;
      final pw = (2.1 + r.nextDouble() * .6) * u;
      final pt = top - (4 + r.nextDouble() * 4) * u;
      c.drawPath(
        Path()
          ..moveTo(x - pw, 4 * u)
          ..lineTo(x - pw * .9, pt + pw)
          ..lineTo(x, pt)
          ..lineTo(x + pw * .9, pt + pw)
          ..lineTo(x + pw, 4 * u)
          ..close(),
        paint,
      );
    }

    // The plank: slightly crooked, its corners a bit off.
    c.save();
    c.translate(0, (top + bottom) / 2);
    c.rotate((r.nextDouble() - .5) * .06);
    double j() => (r.nextDouble() - .5) * 2.4 * u;
    final hw = bw / 2, hh = bh / 2;
    final plank = Path()
      ..moveTo(-hw + 2 * u + j(), -hh + j() * .5)
      ..lineTo(hw - 1 * u + j(), -hh + j() * .5)
      ..lineTo(hw + j() * .5, -hh + 3 * u)
      ..lineTo(hw + j() * .5, hh - 2 * u)
      ..lineTo(hw - 3 * u + j(), hh + j() * .4)
      ..lineTo(-hw + 1 * u + j(), hh + j() * .4)
      ..lineTo(-hw + j() * .5, hh - 3 * u)
      ..lineTo(-hw + j() * .5, -hh + 2 * u)
      ..close();
    // The light is to the left (the board stands past it): the near end of
    // the plank catches more of it.
    c.drawPath(
      plank,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(hw, 0),
          Offset(-hw, 0),
          [
            mixColor(Pal.objectInk, tint, l * .03),
            board,
            mixColor(Pal.objectInk, tint, l * .12),
          ],
          [0, .55, 1],
        ),
    );

    // Two planks: a seam across the middle, and a line of grain on each.
    final g = Paint()
      ..color = grain
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8 * u
      ..strokeCap = StrokeCap.round;
    for (final y in [-hh * .45, 0.0, hh * .5]) {
      final x0 = -hw + (5 + r.nextDouble() * 10) * u;
      final x1 = hw - (5 + r.nextDouble() * 10) * u;
      c.drawPath(
        Path()
          ..moveTo(x0, y)
          ..quadraticBezierTo(
            (x0 + x1) / 2,
            y + (r.nextDouble() - .5) * 2 * u,
            x1,
            y,
          ),
        g,
      );
    }
    // Nails where the plank meets the posts.
    final nail = Paint()..color = mixColor(Pal.objectInk, light, l * .1);
    for (final s in [-1.0, 1.0]) {
      c.drawCircle(Offset(s * px, -hh + 4.5 * u), .9 * u, nail);
      c.drawCircle(Offset(s * px, hh - 4.5 * u), .9 * u, nail);
    }

    c.restore();
    if (fade) c.restore();
  }
}
