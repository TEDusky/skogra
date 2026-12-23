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
import 'wanderer_art.dart';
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

  /// Zoom of the trail view (pinch): 1 = the designed size, below 1 shows
  /// more of the trail. Eases to 1 on the way up to the timer.
  double zoom = .8;
  static const zoomMin = .25, zoomMax = 1.15;
  double get _z => 1 + (zoom - 1) * camY.clamp(0.0, 1.0);

  /// The point the woods are zoomed about: the middle of the path.
  Offset get _anchor =>
      Offset(w * .5, h * pathLayer.base + _layerDy(pathLayer));

  /// What of the woods is on screen, in unzoomed coordinates.
  Rect get _view {
    final a = _anchor, z = _z;
    return Rect.fromLTRB(
      a.dx - a.dx / z,
      a.dy - a.dy / z,
      a.dx + (w - a.dx) / z,
      a.dy + (h - a.dy) / z,
    );
  }

  Offset _toWorld(Offset p) => _anchor + (p - _anchor) / _z;

  /// Pinch: multiply the zoom by [k]. Only on the trail.
  void zoomBy(double k) {
    if (camY < .9) return;
    zoom = (zoom * k).clamp(zoomMin, zoomMax);
  }

  // ---- animation ----
  double t = 0, runT = 0;
  double charX = 0, charPhase = 0, charFace = 1;
  bool charWalking = false;

  /// 0 standing to 1 on the move (eases, so the gait settles), and the
  /// pace in the wanderer's own units a second.
  double charGo = 0, charSpeed = 0;

  /// How far the lantern is held up (0..1).
  double charRaise = 0;

  /// Turning goes at a steady pace from 1 (right) to -1 (left); the shown
  /// turn eases in and out of the side views.
  double _yawLin = 1;
  double get _yaw => sin(_yawLin * pi / 2);

  /// Standing, now and then it turns to look back at the last light.
  double _idleT = 0, _nextLook = 10;
  final _rnd = Random(11);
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
    // Far enough apart that even zoomed all the way out, with a light in the
    // middle of the screen, its neighbours (and their glow) are off it:
    // 3.2 screens at zoomMin .25, at least 2.6 with the jitter.
    layout = TrailLayout(spacing: w / zoomMin * .8, startX: w * .5);
    if (first) {
      _relayout(keepCamera: false);
      return;
    }
    xs = layout.positions(_entries);
    _levelGround();
    charX *= k;
    camX *= k;
    final p = _placing;
    if (p != null) {
      p.walkTo *= k;
      p.speed = null;
      p.camOff = p.camOff == null ? null : p.camOff! * k;
      p.camOffVel *= k;
    }
  }

  bool _sized = false;

  // ---------------------------------------------------------------- entries

  void setEntries(List<TrailEntry> e) {
    _placing = null;
    _entries = List.of(e);
    _relayout(keepCamera: false);
  }

  /// Dev: glide to the light [step] lights from the one nearest the middle
  /// of the screen (-1 the one before, 1 the one after).
  void jumpLight(int step) {
    if (xs.isEmpty || _placing != null) return;
    final mid = camX + w * .5;
    var near = 0;
    for (var i = 1; i < xs.length; i++) {
      if ((xs[i] - mid).abs() < (xs[near] - mid).abs()) near = i;
    }
    _glideTo((near + step).clamp(0, xs.length - 1));
  }

  /// Dev: glide to the next rare or extremely rare light after the middle
  /// of the screen, from the start again after the last one.
  void jumpRare() {
    if (_placing != null) return;
    final mid = camX + w * .5;
    final rares = [
      for (var i = 0; i < xs.length; i++)
        if (lightKindById[_entries[i].kindId]!.isRare) i,
    ];
    if (rares.isEmpty) return;
    _glideTo(
      rares.firstWhere((i) => xs[i] > mid + 1, orElse: () => rares.first),
    );
  }

  void _glideTo(int i) {
    camXVel = 0;
    _camXTarget = (xs[i] - w * .5).clamp(_camXMin, _camXMax);
  }

  void _relayout({required bool keepCamera}) {
    xs = layout.positions(_entries);
    _levelGround();
    charX = _restX(_entries.length);
    charRaise = 0;
    charFace = 1;
    if (!keepCamera) {
      camX = _homeCamX(xs.length - 1);
      camXVel = 0;
      _camXTarget = null;
    }
  }

  /// The path is level under each light, its board and where the wanderer
  /// stands, so nothing wide stands half in the air on a slope. Props on
  /// the path sit on the ground as it was when they were made: made again.
  void _levelGround() {
    final changed = geo.setFlats([
      for (var i = 0; i < xs.length; i++)
        (xs[i] - 160 * u, _standX(i) + 24 * u),
    ]);
    if (changed) {
      _giantCache.clear();
      _stoneCache.clear();
    }
  }

  double _restX(int n) => n == 0 ? w * .3 : _standX(n - 1);

  /// Where the character stands by light [i]: past its board, clear of it.
  double _standX(int i) =>
      _signX(i) +
      SignArt.size(_entries[i].id.hashCode, _fu).width / 2 +
      16 * _fu;

  /// How far the object of a light reaches to the right of it, in object
  /// units.
  static double _reach(String kindId) =>
      const {
        'tent': 72.0,
        'cairn': 18.0,
        'campfire': 27.0,
        'ice': 29.0,
        'jar': 17.0,
        // The lanterns hang high: the board stands partly under them.
        'lantern': -2.0,
        'hanging': -5.0,
        'mushrooms': 44.0,
        'moss': 40.0,
        'flowers': 32.0,
        'wisp': 30.0,
        'hollow': 50.0,
        'shrine': 24.0,
        'stone': 19.0,
        'candle': 22.0,
        'fireflies': 40.0,
        'lamp': 9.0,
      }[kindId] ??
      8.0;
  // ---- camera, sideways ----
  // Thought of by the point of the trail in the middle of the screen,
  // camX + w/2: the zoom is about the middle, so that point stays put.

  /// How quickly the camera eases to where it goes: a critically damped
  /// spring, so it starts and stops softly and never swings past.
  static const _camW = 3.5;

  /// The middle goes no further back than the first light (or the wanderer,
  /// before there is one)...
  double get _camXMin => (xs.isEmpty ? charX : min(xs.first, charX)) - w * .5;

  /// ...and no further on than a little of the empty path past the wanderer.
  double get _camXMax => charX + w * .2 / _z - w * .5;

  /// At rest: light [i] and the wanderer standing past it share the middle.
  double _homeCamX(int i) => (i < 0 ? charX : _restMid(i, charX)) - w * .5;

  /// The middle of light [i] (all of it: a tent is wide) and of the
  /// wanderer standing at [stand] past it. When that is wider than the
  /// screen, the wanderer stays on it.
  double _restMid(int i, double stand) {
    final left = xs[i] - max(0.0, _reach(_entries[i].kindId)) * _objScale;
    return max((left + stand + 8 * _fu) / 2, stand - w * .28 / _z);
  }

  /// The camera on the walk (always on, to the right): the wanderer a
  /// little behind the middle, so the way ahead shows. Towards the end it
  /// brakes evenly and stops where the wanderer stops, already framing the
  /// new light with the wanderer by it. Returns camX, and how fast it moves
  /// against the wanderer (1 = as fast, 0 = still).
  (double, double) _walkPath(_Placing p) {
    final lead = w * .06 / _z;
    final end = p.walkTo, rest = _restMid(p.index, end);
    // Braking from following (at x + lead) to standing (at rest) takes
    // 2 · (end - rest + lead) of the walk.
    final brake = 2 * (end - rest + lead), from = end - brake;
    var mid = charX + lead, speed = 1.0;
    if (charX > from) {
      final s = min(charX, end) - from;
      mid = from + lead + s - s * s / (2 * brake);
      speed = 1 - s / brake;
    }
    return (mid - w * .5, speed);
  }

  /// Keeps the camera on its walk path. Where the walk starts it is still
  /// framing the last light: a spring closes that gap, starting from the
  /// speed the camera had, so it eases onto the path without a jolt.
  void _followWalk(_Placing p, double dt) {
    final (path, k) = _walkPath(p);
    final v = p.pace * k;
    if (p.camOff == null) {
      // The first step: the camera is where it was; it eases off next frame.
      p.camOff = camX - path;
      p.camOffVel = camXVel - v;
      return;
    }
    p.camOffVel += (-_camW * _camW * p.camOff! - 2 * _camW * p.camOffVel) * dt;
    p.camOff = p.camOff! + p.camOffVel * dt;
    camX = path + p.camOff!;
    camXVel = v + p.camOffVel;
  }

  void _springCam(double target, double dt) {
    camXVel += (_camW * _camW * (target - camX) - 2 * _camW * camXVel) * dt;
    camX += camXVel * dt;
  }

  /// Adds a light: tag filter clears, camera goes down to the character, the
  /// character walks to the new spot and lights it.
  void place(TrailEntry e) {
    if (_placing != null) return;
    charRaise = 0;
    charFace = 1;
    _idleT = 0;
    filterTag = null;
    _entries.add(e);
    final from = charX;
    xs = layout.positions(_entries);
    _levelGround();
    _placing = _Placing(
      index: _entries.length - 1,
      walkTo: _standX(_entries.length - 1),
    );
    charX = from;
    _camXTarget = null;
  }

  // ---------------------------------------------------------------- input

  /// Vertical pan in screen dp.
  /// Where the drag would have the camera if no edge held it back. The view
  /// follows this through the edges, so a finger trembling against an edge
  /// (pulling up at the woods, or past the end of the trail) does not
  /// shake it: only coming back past where the edge was moves it.
  double? _rawY, _rawX;

  void panY(double dy) {
    if (locked) return;
    _dragStartY ??= camY;
    _rawY = (_rawY ?? camY) - dy / trailTop;
    camY = _rawY!.clamp(0.0, 1.0);
    camYTarget = camY;
    camYVel = 0;
  }

  void panX(double dx) {
    if (locked || camY < .9) return;
    final give = w * .15 / _z, lo = _camXMin, hi = _camXMax;
    if (!_draggingX || _rawX == null) {
      _rawX = _unstretch(camX, lo, hi, give);
    }
    _draggingX = true;
    _camXTarget = null;
    _rawX = _rawX! - dx / _z;
    camX = _stretch(_rawX!, lo, hi, give);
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

  void endPan(double vx, double vy, {required bool vertical}) {
    if (locked) return;
    if (vertical) {
      // Go the way you pulled: a flick, or a pull of more than ~a fifth of a screen.
      final moved = camY - (_dragStartY ?? camY);
      _dragStartY = null;
      _rawY = null;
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
      _rawX = null;
      // Sideways only on the trail; from the timer view a flick does nothing.
      // The finger moved the woods at vx on screen: keep that speed.
      camXVel = camY >= .9 ? -vx / _z : 0;
    }
  }

  Offset get clockCenter => Offset(w / 2, h * .47 - camY * trailTop * .95);
  double get clockR => min(w * .27, h * .15);

  bool hitsClock(Offset p) => (p - clockCenter).distance < clockR * 1.15;

  /// Index of the light at [p], or null. Tap area is at least 48 dp.
  int? lightAt(Offset p) {
    if (locked || camY < .9) return null;
    p = _toWorld(p);
    for (var i = 0; i < xs.length; i++) {
      final sx = xs[i] - camX;
      if ((sx - p.dx).abs() > 200 * u) continue;
      final k = lightKindById[_entries[i].kindId]!;
      final gy = _screenGround(xs[i]);
      final cy = gy + k.emitterY * _objScale * .6;
      if ((Offset(sx, cy) - p).distance < max(24.0, 34 * _fu)) return i;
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
    charGo += ((charWalking ? 1 : 0) - charGo) * min(1, dt * 7);
    _yawLin += (charFace - _yawLin).clamp(-dt * 6, dt * 6);
    if (_placing == null && _entries.isNotEmpty) {
      _idleT += dt;
      if (_idleT > _nextLook) {
        // Back at the light for a couple of seconds, then on again.
        charFace = -charFace;
        _idleT = 0;
        _nextLook = charFace < 0
            ? 2.2 + _rnd.nextDouble() * 1.6
            : 12 + _rnd.nextDouble() * 10;
      }
    }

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
        _springCam(_camXTarget!, dt);
        if ((_camXTarget! - camX).abs() < .5 && camXVel.abs() < 3) {
          camX = _camXTarget!;
          camXVel = 0;
          _camXTarget = null;
        }
      } else {
        final edge = camX.clamp(_camXMin, _camXMax);
        if (edge != camX) {
          // Past an edge (let go there, or flicked over it): a stiff spring
          // brings it back. However hard the flick, it goes out no further
          // than a drag could stretch it.
          const k = 8.0;
          final cap = w * .15 / _z * k;
          camXVel = camXVel.clamp(-cap, cap);
          camXVel += (k * k * (edge - camX) - 2 * k * camXVel) * dt;
          camX += camXVel * dt;
          if ((edge - camX).abs() < .5 && camXVel.abs() < 20) {
            camX = edge;
            camXVel = 0;
          }
        } else {
          camX += camXVel * dt;
          camXVel *= pow(.04, dt).toDouble();
          if (camXVel.abs() < 5) camXVel = 0;
        }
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
        // Back to the wanderer. While the woods are still below the screen
        // (coming down from the clock), or far away, just be there.
        final home = _homeCamX(p.index - 1);
        if (camY < .5 || (home - camX).abs() > 3 * w / _z) {
          camX = home;
          camXVel = 0;
        } else {
          _springCam(home, dt);
        }
        if (camY > .97 && p.time > .9) p.next(_Phase.walk);
      case _Phase.walk:
        // Unhurried: ~110 dp/s, but never longer than 7 s for a long gap.
        p.speed ??= () {
          final d = (p.walkTo - charX).abs();
          return d / (d / (110 * _fu)).clamp(1.0, 7.0);
        }();
        // Sets off gently: up to that pace over the first 0.6 s.
        final go = min(1.0, p.time / .6);
        p.pace = p.speed! * go * go * (3 - 2 * go);
        final step = p.pace * dt;
        final d = p.walkTo - charX;
        charFace = d >= 0 ? 1 : -1;
        charWalking = true;
        charSpeed = p.pace / _charScale;
        charPhase += dt * pi * WandererArt.cadence(charSpeed);
        if (d.abs() <= step) {
          charX = p.walkTo;
          charWalking = false;
          charFace = -1; // turns to the light
          p.next(_Phase.reach);
        } else {
          charX += step * d.sign;
        }
        _followWalk(p, dt);
      case _Phase.reach:
        // Turned to the light, it holds the lantern up towards it.
        _springCam(_homeCamX(p.index), dt);
        charRaise = _ease((p.time - .2) / .45);
        if (p.time > .75) {
          p.sparkFrom = _lanternWorld();
          p.next(_Phase.spark);
        }
      case _Phase.spark:
        // A flame leaves the lantern and flies over to the new light.
        _springCam(_homeCamX(p.index), dt);
        final s = _sparkAt(p);
        if (s != null) {
          final k = lightKindById[_entries[p.index].kindId]!;
          for (var n = 0; n < 2; n++) {
            _sparks.add(
              _Spark(
                s,
                Offset(_rnd.nextDouble() - .5, _rnd.nextDouble() - .2) * 14 * u,
                .3 + _rnd.nextDouble() * .3,
                k.color,
              ),
            );
          }
        }
        if (p.time > _sparkTime) p.next(_Phase.light);
      case _Phase.light:
        // Settles back to frame the new light with the wanderer by it.
        _springCam(_homeCamX(p.index), dt);
        if (p.time < dt * 1.5) _burst(p.index);
        charRaise = 1 - _ease((p.time - .25) / .6);
        p.reveal = min(1, p.time / 1.3);
        if (p.reveal >= 1) p.next(_Phase.settle);
      case _Phase.settle:
        // A moment looking at it, then it turns back to the way ahead.
        _springCam(_homeCamX(p.index), dt);
        charRaise = 0;
        if (p.time > 1.1) charFace = 1;
        if (p.time > 1.5) {
          _placing = null;
          _idleT = 0;
          _nextLook = 10 + _rnd.nextDouble() * 8;
          _camXTarget = _homeCamX(p.index); // the same spring carries on
        }
    }
  }

  static double _ease(double x) {
    x = x.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  /// How long the flame takes from the lantern to the new light.
  static const _sparkTime = .55;

  /// Where the flame is on its way to the new light (in the woods' own
  /// coordinates), or null when it is not flying.
  Offset? _sparkAt(_Placing p) {
    final from = p.sparkFrom;
    if (p.phase != _Phase.spark || from == null) return null;
    final k = lightKindById[_entries[p.index].kindId]!;
    final to = Offset(
      xs[p.index],
      geo.ground(xs[p.index]) + k.emitterY * _objScale,
    );
    // Over in an arc, slow to leave, quick to land, slowing into it.
    final mid = Offset.lerp(from, to, .5)!;
    final ctl = mid - Offset(0, 26 * u + (to - from).distance * .3);
    final q = _ease(p.time / _sparkTime);
    final a = Offset.lerp(from, ctl, q)!, b = Offset.lerp(ctl, to, q)!;
    return Offset.lerp(a, b, q);
  }

  /// The middle of the wanderer's lantern, in the woods' own coordinates.
  Offset _lanternWorld() {
    final l = WandererArt.lanternAt(
      charPhase,
      charGo,
      t,
      speed: charSpeed,
      yaw: _yaw,
      raise: charRaise,
    );
    return Offset(
      charX + l.dx * _charScale,
      geo.ground(charX) + 1.5 * u + l.dy * _charScale,
    );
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

  /// Size of the character and everything sized against it (lights, boards),
  /// relative to the woods.
  static const figure = 1.5;

  /// Unit for figure-sized things.
  double get _fu => u * figure;

  double get _objScale => 1.45 * _fu;

  /// The character on its own: sized against the trees (about a quarter of a
  /// near tree), not against the lights.
  static const charFigure = 1.8;
  double get _charScale => 1.45 * u * charFigure;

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

    final props = _propsInView();

    // Everything from here to the undergrowth is the zoomed woods.
    final a = _anchor;
    c.save();
    c.translate(a.dx, a.dy);
    c.scale(_z);
    c.translate(-a.dx, -a.dy);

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
    _vignette(c);
    _arrows(c);
  }

  List<_Visible> _visibleLights() {
    final out = <_Visible>[];
    // Bigger figures carry a little more light.
    final base = w * .3 * (1 + (figure - 1) * .5);
    for (var i = 0; i < xs.length; i++) {
      final sx = xs[i] - camX;
      if (sx < _view.left - w * .6 || sx > _view.right + w * .6) continue;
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
    final shift = camX * l.px;
    final v = _view;
    c.save();
    c.translate(-shift, _layerDy(l));
    for (final m in geo.mountains(l, shift + v.left, shift + v.right)) {
      c.drawPath(m.body, body);
      c.drawPath(m.lit, lit);
      c.drawPath(m.snow, snow);
      c.drawPath(m.snowLit, snowLit);
    }
    c.restore();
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

  final _stoneCache = <int, Path>{};
  final _giantCache = <int, Path>{};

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

  /// Where the board of light [i] stands: past the light, clear of it.
  double _signX(int i) {
    final e = _entries[i];
    return xs[i] +
        _reach(e.kindId) * _objScale +
        10 * _fu +
        SignArt.size(e.id.hashCode, _fu).width / 2;
  }

  /// The board of light [i] on screen.
  Rect _signRect(int i) {
    final e = _entries[i];
    final x = _signX(i);
    final sz = SignArt.size(e.id.hashCode, _fu);
    final bottom = _screenGround(x) - SignArt.lift(_fu);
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
    final l = WandererArt.lanternAt(
      charPhase,
      charGo,
      t,
      speed: charSpeed,
      yaw: _yaw,
      raise: charRaise,
    );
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
      WandererArt.draw(
        c,
        charPhase,
        charGo,
        t,
        speed: charSpeed,
        yaw: _yaw,
        raise: charRaise,
      );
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
    WandererArt.draw(
      c,
      charPhase,
      charGo,
      t,
      speed: charSpeed,
      yaw: _yaw,
      raise: charRaise,
      halo: true,
    );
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

enum _Phase { down, walk, reach, spark, light, settle }

class _Placing {
  _Placing({required this.index, required this.walkTo});
  final int index;
  double walkTo;
  _Phase phase = _Phase.down;
  double time = 0, reveal = 0;

  /// The pace of the walk, and how fast the wanderer goes right now.
  double? speed;
  double pace = 0;

  /// On the walk: how far the camera still is from its path, and how fast
  /// that is closing.
  double? camOff;
  double camOffVel = 0;

  /// Where the flame set off from the lantern.
  Offset? sparkFrom;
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
