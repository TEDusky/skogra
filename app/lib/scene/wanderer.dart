import 'dart:math';
import 'dart:ui';

import 'wanderer_art.dart';

/// The wanderer on the trail: where it is and what it is doing. How it
/// looks is [WandererArt]; when it walks and lights a light is the scene's.
class Wanderer {
  /// [rnd] is the scene's: one stream of chance for the whole scene, so a
  /// run plays out the same every time.
  Wanderer(this._rnd);

  final Random _rnd;

  /// Where it stands on the trail, in the woods' own coordinates.
  double x = 0;

  /// Where it is in its stride: one step is π.
  double phase = 0;

  /// Which way it means to face: 1 right (the way ahead), -1 left.
  double face = 1;
  bool walking = false;

  /// 0 standing to 1 on the move (eases, so the gait settles), and the
  /// pace in the wanderer's own units a second.
  double go = 0, speed = 0;

  /// How far the lantern is held up (0..1).
  double raise = 0;

  /// Turning goes at a steady pace from 1 (right) to -1 (left); the shown
  /// turn eases in and out of the side views.
  double _yawLin = 1;
  double get yaw => sin(_yawLin * pi / 2);

  /// Standing, now and then it turns to look back at the last light.
  double _idleT = 0, _nextLook = 10;

  /// [idle]: standing by its light with nothing to do, so it may look back.
  void update(double dt, {required bool idle}) {
    go += ((walking ? 1 : 0) - go) * min(1, dt * 7);
    _yawLin += (face - _yawLin).clamp(-dt * 6, dt * 6);
    if (!idle) return;
    _idleT += dt;
    if (_idleT > _nextLook) {
      // Back at the light for a couple of seconds, then on again.
      face = -face;
      _idleT = 0;
      _nextLook = face < 0
          ? 2.2 + _rnd.nextDouble() * 1.6
          : 12 + _rnd.nextDouble() * 10;
    }
  }

  /// Standing at [at], lantern down, facing the way ahead.
  void standAt(double at) {
    x = at;
    raise = 0;
    face = 1;
  }

  /// About to set off to a new light: facing the way ahead, lantern down.
  void setOff() {
    raise = 0;
    face = 1;
    _idleT = 0;
  }

  /// Done lighting: a while before it looks back again.
  void rest() {
    _idleT = 0;
    _nextLook = 10 + _rnd.nextDouble() * 8;
  }

  /// One step of the walk to [to] at [pace] dp a second, drawn at [scale] dp
  /// a unit. True once it is there: it stands.
  bool walkTo(double to, double pace, double scale, double dt) {
    final step = pace * dt;
    final d = to - x;
    face = d >= 0 ? 1 : -1;
    walking = true;
    speed = pace / scale;
    phase += dt * pi * WandererArt.cadence(speed);
    if (d.abs() <= step) {
      x = to;
      walking = false;
      return true;
    }
    x += step * d.sign;
    return false;
  }

  /// The middle of its lantern, in its own units from its feet.
  Offset lantern(double t) =>
      WandererArt.lanternAt(phase, go, t, speed: speed, yaw: yaw, raise: raise);

  /// Draws it at its feet, in its own units.
  void draw(Canvas c, double t, {bool halo = false}) => WandererArt.draw(
    c,
    phase,
    go,
    t,
    speed: speed,
    yaw: yaw,
    raise: raise,
    halo: halo,
  );
}
