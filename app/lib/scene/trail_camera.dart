import 'dart:math';

/// The camera over the scene: up and down between the clock (y 0) and the
/// trail (y 1), sideways along the trail, and the zoom of the trail view.
///
/// Only motion lives here: how drags, flicks and springs move it. Where it
/// may go ([bounds]) and where it should be (glides, framings, the walk)
/// come from the scene.
///
/// Sideways it is thought of by the point of the trail in the middle of the
/// screen, x + w/2: the zoom is about the middle, so that point stays put.
class TrailCamera {
  TrailCamera(this.bounds);

  /// The range [x] may rest in right now, at the current zoom.
  final (double, double) Function() bounds;

  /// Screen size, set by the scene.
  double w = 390, h = 844;

  /// How far below the clock the trail view is. Long on purpose: going down
  /// to the woods is a short journey through the sky, past the clouds.
  double get trailTop => h * 3;

  // ---- up and down ----

  /// 0 = timer view, 1 = trail view.
  double y = 0, yTarget = 0, yVel = 0;
  double? _dragStartY;

  // ---- sideways ----

  /// The trail at the left edge of the screen, unzoomed.
  double x = 0, xVel = 0;
  bool _draggingX = false;
  double? _xTarget;

  /// Where the drag would have the camera if no edge held it back. The view
  /// follows this through the edges, so a finger trembling against an edge
  /// (pulling up at the woods, or past the end of the trail) does not
  /// shake it: only coming back past where the edge was moves it.
  double? _rawY, _rawX;

  // ---- zoom ----

  /// Zoom of the trail view (pinch): 1 = the designed size, below 1 shows
  /// more of the trail. Eases to 1 on the way up to the timer.
  double zoom = .8;
  static const zoomMin = .25, zoomMax = 1.15;

  /// The zoom as it is now, eased by how far down at the trail the view is.
  double get z => 1 + (zoom - 1) * y.clamp(0.0, 1.0);

  /// How quickly the camera eases to where it goes: a critically damped
  /// spring, so it starts and stops softly and never swings past.
  static const springW = 3.5;

  /// The screen got [k] times as wide: the trail did too.
  void resize(double k) {
    x *= k;
    _followOff = _followOff == null ? null : _followOff! * k;
    _followOffVel *= k;
  }

  // ---------------------------------------------------------------- input

  /// Pinch: multiply the zoom by [k]. Only on the trail.
  void zoomBy(double k) {
    if (y < .9) return;
    zoom = (zoom * k).clamp(zoomMin, zoomMax);
  }

  /// Vertical pan in screen dp.
  void panY(double dy) {
    _dragStartY ??= y;
    _rawY = (_rawY ?? y) - dy / trailTop;
    y = _rawY!.clamp(0.0, 1.0);
    yTarget = y;
    yVel = 0;
  }

  /// Sideways pan in screen dp. Only on the trail.
  void panX(double dx) {
    if (y < .9) return;
    final (lo, hi) = bounds();
    final give = w * .15 / z;
    if (!_draggingX || _rawX == null) {
      _rawX = _unstretch(x, lo, hi, give);
    }
    _draggingX = true;
    _xTarget = null;
    _rawX = _rawX! - dx / z;
    x = _stretch(_rawX!, lo, hi, give);
  }

  void endPan(double vx, double vy, {required bool vertical}) {
    if (vertical) {
      // Go the way you pulled: a flick, or a pull of more than ~a fifth of a screen.
      final moved = y - (_dragStartY ?? y);
      _dragStartY = null;
      _rawY = null;
      if (vy.abs() > 300) {
        yTarget = vy < 0 ? 1 : 0;
      } else if (moved.abs() * trailTop > h * .2) {
        yTarget = moved > 0 ? 1 : 0;
      } else {
        yTarget = y > .5 ? 1 : 0;
      }
      // Carry the finger's speed into the glide.
      final v = (-vy / trailTop).clamp(-.8, .8);
      yVel = (yTarget - y) * v > 0 ? v : 0;
    } else {
      _draggingX = false;
      _rawX = null;
      // Sideways only on the trail; from the timer view a flick does nothing.
      // The finger moved the woods at vx on screen: keep that speed.
      xVel = y >= .9 ? -vx / z : 0;
    }
  }

  /// Past [lo] or [hi] the view gives less and less, never more than [give].
  static double _stretch(double x, double lo, double hi, double give) {
    if (x < lo) return lo - give * (lo - x) / (give + lo - x);
    if (x > hi) return hi + give * (x - hi) / (give + x - hi);
    return x;
  }

  /// The drag that [_stretch] turns into [x].
  static double _unstretch(double x, double lo, double hi, double give) {
    double back(double d) => give * d / max(1e-6, give - min(d, give * .99));
    if (x < lo) return lo - back(lo - x);
    if (x > hi) return hi + back(x - hi);
    return x;
  }

  // ------------------------------------------------------------- sideways

  /// Be at [target] now, still.
  void jumpTo(double target) {
    x = target;
    xVel = 0;
    _xTarget = null;
  }

  /// Glide from standing to [target] (kept within the bounds).
  void glideTo(double target) {
    xVel = 0;
    final (lo, hi) = bounds();
    _xTarget = target.clamp(lo, hi);
  }

  /// Ease on to [target] from the way it is moving now.
  void settleTo(double target) => _xTarget = target;

  /// Where it is gliding to, or where it is.
  double get xGoal => _xTarget ?? x;

  /// Forget where it was gliding to.
  void stopGlide() => _xTarget = null;

  /// One step of the spring towards [target].
  void spring(double target, double dt) {
    xVel += (springW * springW * (target - x) - 2 * springW * xVel) * dt;
    x += xVel * dt;
  }

  /// Following a path that moves (the walk): how far the camera still is
  /// from it, and how fast that is closing.
  double? _followOff;
  double _followOffVel = 0;

  /// The next [follow] starts from where the camera is.
  void startFollow() {
    _followOff = null;
    _followOffVel = 0;
  }

  /// Keeps the camera on [path], which moves at [v]. Where following starts
  /// the camera is elsewhere: a spring closes that gap, starting from the
  /// speed the camera had, so it eases onto the path without a jolt.
  void follow(double path, double v, double dt) {
    if (_followOff == null) {
      // The first step: the camera is where it was; it eases off next frame.
      _followOff = x - path;
      _followOffVel = xVel - v;
      return;
    }
    _followOffVel +=
        (-springW * springW * _followOff! - 2 * springW * _followOffVel) * dt;
    _followOff = _followOff! + _followOffVel * dt;
    x = path + _followOff!;
    xVel = v + _followOffVel;
  }

  // ---------------------------------------------------------------- update

  /// Up and down: a slightly overdamped spring to the stop it is going to,
  /// no bounce. Down to the woods is a journey (~1.2 s); back up to the
  /// clock is quick (~0.45 s). Not while a finger holds it.
  void updateY(double dt) {
    if (_dragStartY != null) return;
    final k = yTarget < y ? 110.0 : 16.5;
    final damp = 2.3 * sqrt(k);
    yVel += (k * (yTarget - y) - damp * yVel) * dt;
    y += yVel * dt;
    if (y < 0 || y > 1) {
      y = y.clamp(0.0, 1.0);
      yVel = 0;
    }
  }

  /// Sideways, when the scene does not steer it: a glide, or a flick
  /// running out, or the way back from past an edge. Not while a finger
  /// holds it.
  void updateX(double dt) {
    if (_draggingX) return;
    if (_xTarget != null) {
      spring(_xTarget!, dt);
      if ((_xTarget! - x).abs() < .5 && xVel.abs() < 3) {
        x = _xTarget!;
        xVel = 0;
        _xTarget = null;
      }
      return;
    }
    final (lo, hi) = bounds();
    final edge = x.clamp(lo, hi);
    if (edge != x) {
      // Past an edge (let go there, or flicked over it): a stiff spring
      // brings it back. However hard the flick, it goes out no further
      // than a drag could stretch it.
      const k = 8.0;
      final cap = w * .15 / z * k;
      xVel = xVel.clamp(-cap, cap);
      xVel += (k * k * (edge - x) - 2 * k * xVel) * dt;
      x += xVel * dt;
      if ((edge - x).abs() < .5 && xVel.abs() < 20) {
        x = edge;
        xVel = 0;
      }
    } else {
      x += xVel * dt;
      xVel *= pow(.04, dt).toDouble();
      if (xVel.abs() < 5) xVel = 0;
    }
  }
}
