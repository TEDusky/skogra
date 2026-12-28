part of 'skogsra_game.dart';

/// Lighting a new light: down to the trail, the walk to the new spot, the
/// lantern held up, the flame flying over, the light coming up, a moment
/// looking at it.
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

  /// Where the flame set off from the lantern.
  Offset? sparkFrom;
  void next(_Phase p) {
    phase = p;
    time = 0;
  }
}

class _Spark {
  _Spark(this.p, this.v, this.life, this.color);
  Offset p, v;
  double age = 0;
  final double life;
  final Color color;
}

double _ease(double x) {
  x = x.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// How long the flame takes from the lantern to the new light.
const _sparkTime = .55;

extension _PlacingSteps on SkogsraGame {
  void _updatePlacing(_Placing p, double dt) {
    p.time += dt;
    switch (p.phase) {
      case _Phase.down:
        _cam.yTarget = 1;
        // Back to the wanderer. While the woods are still below the screen
        // (coming down from the clock), or far away, just be there.
        final home = _homeCamX(p.index - 1);
        if (camY < .5 || (home - camX).abs() > 3 * w / _z) {
          _cam.jumpTo(home);
        } else {
          _cam.spring(home, dt);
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
        if (_wanderer.walkTo(p.walkTo, p.pace, _charScale, dt)) {
          _wanderer.face = -1; // turns to the light
          p.next(_Phase.reach);
        }
        _followWalk(p, dt);
      case _Phase.reach:
        // Turned to the light, it holds the lantern up towards it.
        _cam.spring(_homeCamX(p.index), dt);
        _wanderer.raise = _ease((p.time - .2) / .45);
        if (p.time > .75) {
          p.sparkFrom = _lanternWorld();
          p.next(_Phase.spark);
        }
      case _Phase.spark:
        // A flame leaves the lantern and flies over to the new light.
        _cam.spring(_homeCamX(p.index), dt);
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
        _cam.spring(_homeCamX(p.index), dt);
        if (p.time < dt * 1.5) _burst(p.index);
        _wanderer.raise = 1 - _ease((p.time - .25) / .6);
        p.reveal = min(1, p.time / 1.3);
        if (p.reveal >= 1) p.next(_Phase.settle);
      case _Phase.settle:
        // A moment looking at it, then it turns back to the way ahead.
        _cam.spring(_homeCamX(p.index), dt);
        _wanderer.raise = 0;
        if (p.time > 1.1) _wanderer.face = 1;
        if (p.time > 1.5) {
          _placing = null;
          // The new light breathes once: it is there to tap.
          _pulseId = _entries[p.index].id;
          _pulseT = 0;
          _wanderer.rest();
          _cam.settleTo(_homeCamX(p.index)); // the same spring carries on
        }
    }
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
  /// framing the last light: the camera eases onto the path without a jolt.
  void _followWalk(_Placing p, double dt) {
    final (path, k) = _walkPath(p);
    _cam.follow(path, p.pace * k, dt);
  }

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
    final l = _wanderer.lantern(t);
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

  /// How far light [i] is lit: 1, but for the one being lit.
  double _revealOf(int i) {
    final p = _placing;
    if (p == null || i != p.index) return 1;
    return p.phase.index < _Phase.light.index ? 0 : p.reveal;
  }
}
