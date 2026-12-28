import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'skogsra_game.dart';

/// The scene, and what fingers do to it: pan with an axis lock, fling,
/// pinch to zoom, tap, and hold the clock to stop a session.
///
/// Raw pointers, not gesture detectors: the axis is picked from the first
/// 8 dp of a drag, and a second finger turns any drag into a pinch.
class SceneTouches extends StatefulWidget {
  const SceneTouches({
    super.key,
    required this.game,
    required this.onStart,
    required this.onStop,
    required this.onLight,
    this.onMoon,
  });

  final SkogsraGame game;

  /// The clock was tapped in the timer view, with no session running.
  final VoidCallback onStart;

  /// The clock was held for a second while a session runs.
  final VoidCallback onStop;

  /// The light with this index was tapped, or its words over it.
  final ValueChanged<int> onLight;

  /// The moon was tapped, on the trail with nothing going on.
  final VoidCallback? onMoon;

  @override
  State<SceneTouches> createState() => _SceneTouchesState();
}

class _SceneTouchesState extends State<SceneTouches> {
  SkogsraGame get game => widget.game;

  final _tracker = VelocityTracker.withKind(PointerDeviceKind.touch);
  Offset? _down;
  DateTime? _downAt;
  bool? _vertical;

  // Pinch: fingers on the screen, and the gap between two of them.
  final _fingers = <int, Offset>{};
  bool _pinching = false;
  double? _gap;

  // Hold to stop.
  Timer? _holdTimer;
  DateTime? _holdStart;

  double _fingerGap() {
    final p = _fingers.values.take(2).toList();
    return (p[0] - p[1]).distance;
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _onDown(PointerDownEvent e) {
    _fingers[e.pointer] = e.localPosition;
    if (_fingers.length >= 2) {
      // A second finger: pinch to zoom. Whatever the first one was doing
      // (pan, hold) stops.
      if (!_pinching && _vertical != null) {
        game.endPan(0, 0, vertical: _vertical!);
      }
      _pinching = true;
      _vertical = null;
      _gap = _fingerGap();
      _endHold();
      return;
    }
    _down = e.localPosition;
    _downAt = DateTime.now();
    _vertical = null;
    _tracker.addPosition(e.timeStamp, e.localPosition);
    if (game.running && game.hitsClock(e.localPosition)) {
      _holdStart = DateTime.now();
      _holdTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
        final p = DateTime.now().difference(_holdStart!).inMilliseconds / 1000;
        game.holdProgress = p.clamp(0, 1);
        if (p >= 1) {
          _holdTimer?.cancel();
          widget.onStop();
        }
      });
    }
  }

  void _onMove(PointerMoveEvent e) {
    _fingers[e.pointer] = e.localPosition;
    if (_pinching) {
      if (_fingers.length >= 2) {
        final g = _fingerGap();
        if (_gap != null && _gap! > 0) game.zoomBy(g / _gap!);
        _gap = g;
      }
      return;
    }
    _tracker.addPosition(e.timeStamp, e.localPosition);
    final d = e.localPosition - (_down ?? e.localPosition);
    if (_vertical == null && d.distance > 8) {
      _vertical = d.dy.abs() > d.dx.abs();
    }
    if (_vertical == true) game.panY(e.delta.dy);
    if (_vertical == false) game.panX(e.delta.dx);
  }

  void _onUp(PointerUpEvent e) {
    _fingers.remove(e.pointer);
    if (_pinching) {
      // The pinch ends when the last finger lifts; no tap, no fling.
      if (_fingers.isEmpty) {
        _pinching = false;
        _down = null;
      } else {
        _gap = null;
      }
      return;
    }
    _endHold();
    final v = _tracker.getVelocity().pixelsPerSecond;
    if (_vertical != null) {
      game.endPan(v.dx, v.dy, vertical: _vertical!);
    } else if (_downAt != null &&
        DateTime.now().difference(_downAt!).inMilliseconds < 350) {
      _tap(e.localPosition);
    }
    _down = null;
  }

  void _onCancel(PointerCancelEvent e) {
    // The system took the touch (e.g. a gesture from the screen edge): a
    // pan in progress ends where it is, or the camera would stay held.
    _fingers.remove(e.pointer);
    if (!_pinching && _vertical != null) {
      game.endPan(0, 0, vertical: _vertical!);
    }
    _vertical = null;
    _down = null;
    if (_fingers.isEmpty) _pinching = false;
    _endHold();
  }

  void _endHold() {
    _holdTimer?.cancel();
    _holdStart = null;
    if (game.running) game.holdProgress = 0;
  }

  void _tap(Offset p) {
    if (!game.locked && game.hitsClock(p) && game.camY < .3) {
      HapticFeedback.selectionClick();
      widget.onStart();
      return;
    }
    final i = game.lightAt(p) ?? game.wordsAt(p);
    if (i != null) {
      widget.onLight(i);
      return;
    }
    // Anywhere else, the words of a light being read go.
    game.read(null);
    if (!game.locked && game.hitsMoon(p)) {
      HapticFeedback.selectionClick();
      widget.onMoon?.call();
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _onDown,
    onPointerMove: _onMove,
    onPointerUp: _onUp,
    onPointerCancel: _onCancel,
    child: GameWidget(game: game),
  );
}
