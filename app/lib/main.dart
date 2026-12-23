import 'dart:async';
import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'scene/light_kinds.dart';
import 'scene/palette.dart';
import 'scene/skogsra_game.dart';
import 'trail/demo.dart';
import 'trail/light_picker.dart';
import 'trail/trail_layout.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Portrait only: the trail is laid out for a tall screen. (Also set in
  // AndroidManifest.xml and Info.plist, so it holds before Flutter starts.)
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const SkogsraApp());
}

class SkogsraApp extends StatelessWidget {
  const SkogsraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Skogsra',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'Karla',
        scaffoldBackgroundColor: Pal.skyIdle[0],
      ),
      home: const MainScreen(),
    );
  }
}

/// Slice 1: the scene art test. Real session logic comes in slice 2;
/// here the clock just runs, and a dev panel drives the trail.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key, this.initialLights = 10});

  final int initialLights;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late final SkogsraGame game;
  late LightPicker picker;

  /// Dev: the kind of the next light (null = picked as in the app).
  String? nextKind;
  int day = 0;
  bool showDev = true;

  // Session (stand-in until slice 2).
  DateTime? started;
  Duration length = const Duration(minutes: 25);
  Timer? ticker;
  Timer? holdTimer;
  DateTime? holdStart;

  // Gesture state.
  final _tracker = VelocityTracker.withKind(PointerDeviceKind.touch);
  Offset? _down;
  DateTime? _downAt;
  bool? _vertical;

  // Pinch: fingers on the screen, and the gap between two of them.
  final _fingers = <int, Offset>{};
  bool _pinching = false;
  double? _gap;

  double _fingerGap() {
    final p = _fingers.values.take(2).toList();
    return (p[0] - p[1]).distance;
  }

  @override
  void initState() {
    super.initState();
    final demo = Demo.make(widget.initialLights);
    picker = demo.picker;
    day = demo.lastDay;
    game = SkogsraGame(entries: demo.entries)..lengthLabel = _fmt(length);
  }

  @override
  void dispose() {
    ticker?.cancel();
    holdTimer?.cancel();
    super.dispose();
  }

  String _fmt(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  void _start() {
    started = DateTime.now();
    game
      ..running = true
      ..sessionLabel = 'Fix the boiler · flat'
      ..remaining = 1;
    ticker = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
    _tick();
  }

  void _tick() {
    final s = started;
    if (s == null) return;
    final left = length - DateTime.now().difference(s);
    if (left <= Duration.zero) {
      _stop();
      return;
    }
    game
      ..remaining = left.inMilliseconds / length.inMilliseconds
      ..timeLeftLabel = _fmt(left + const Duration(milliseconds: 999));
  }

  void _stop() {
    ticker?.cancel();
    started = null;
    game
      ..running = false
      ..holdProgress = 0;
    HapticFeedback.mediumImpact();
  }

  void _placeOne() {
    if (game.running) return;
    final r = Random();
    if (r.nextDouble() < .4) {
      day += 1 + (r.nextDouble() < .2 ? r.nextInt(6) : 0);
    }
    final tag = Demo.tags[r.nextInt(Demo.tags.length)];
    game.place(
      TrailEntry(
        id: 'n${DateTime.now().microsecondsSinceEpoch}',
        day: day,
        kindId: nextKind ?? picker.pick().id,
        tag: tag,
        label: Demo.label(r, tag),
      ),
    );
    setState(() {});
  }

  void _setCount(int n) {
    final demo = Demo.make(n);
    picker = demo.picker;
    day = demo.lastDay;
    game.setEntries(demo.entries);
    setState(() {});
  }

  /// Dev: a short trail with one light of each kind, in the order of the
  /// light set, a day apart.
  void _showKinds() {
    final r = Random(3);
    final out = <TrailEntry>[];
    for (var i = 0; i < lightKinds.length; i++) {
      final tag = Demo.tags[i % Demo.tags.length];
      out.add(
        TrailEntry(
          id: 'kind-$i',
          day: i,
          kindId: lightKinds[i].id,
          tag: tag,
          label: Demo.label(r, tag),
        ),
      );
    }
    day = lightKinds.length - 1;
    game.setEntries(out);
    setState(() {});
  }

  // ---- pointer handling: pan with axis lock, fling, tap, hold-to-stop ----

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
      holdStart = DateTime.now();
      holdTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
        final p = DateTime.now().difference(holdStart!).inMilliseconds / 1000;
        game.holdProgress = p.clamp(0, 1);
        if (p >= 1) {
          holdTimer?.cancel();
          _stop();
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

  void _endHold() {
    holdTimer?.cancel();
    holdStart = null;
    if (game.running) game.holdProgress = 0;
  }

  void _tap(Offset p) {
    if (!game.running && game.hitsClock(p) && game.camY < .3) {
      HapticFeedback.selectionClick();
      _start();
      return;
    }
    final i = game.lightAt(p);
    if (i != null) {
      final e = game.entries[i];
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${e.label} · ${e.kindId} · ${e.tag ?? 'no tag'} · day ${e.day}',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              onPointerDown: _onDown,
              onPointerMove: _onMove,
              onPointerUp: _onUp,
              onPointerCancel: (e) {
                // The system took the touch (e.g. a gesture from the screen
                // edge): a pan in progress ends where it is, or the camera
                // would stay held.
                _fingers.remove(e.pointer);
                if (!_pinching && _vertical != null) {
                  game.endPan(0, 0, vertical: _vertical!);
                }
                _vertical = null;
                _down = null;
                if (_fingers.isEmpty) _pinching = false;
                _endHold();
              },
              child: GameWidget(game: game),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: showDev
                    ? _devPanel()
                    : _chip('dev', () => setState(() => showDev = true)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _devPanel() {
    final tags = [null, ...Demo.tags];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xAA06101A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<double>(
                valueListenable: game.fps,
                builder: (_, f, _) => Text(
                  '${f.toStringAsFixed(0)} fps  ',
                  style: const TextStyle(fontSize: 12, color: Pal.uiDim),
                ),
              ),
              _chip('hide', () => setState(() => showDev = false)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            children: [
              for (final n in const [0, 10, 50, 300])
                _chip('$n', () => _setCount(n)),
              _chip('each kind', _showKinds),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            children: [
              _chip('◀', () => game.jumpLight(-1)),
              _chip('▶', () => game.jumpLight(1)),
              _chip('rare ▶', game.jumpRare),
            ],
          ),
          const SizedBox(height: 4),
          _chip('light the next one', _placeOne),
          const SizedBox(height: 4),
          _chip('next: ${nextKind ?? 'random'}', () {
            final ids = [null, for (final k in lightKinds) k.id];
            final i = ids.indexOf(nextKind);
            setState(() => nextKind = ids[(i + 1) % ids.length]);
          }),
          const SizedBox(height: 4),
          _chip('filter: ${game.filterTag ?? 'all'}', () {
            final i = tags.indexOf(game.filterTag);
            setState(() => game.filterTag = tags[(i + 1) % tags.length]);
          }),
        ],
      ),
    );
  }

  Widget _chip(String label, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0x55B4C3CF)),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(label, style: const TextStyle(fontSize: 12, color: Pal.ui)),
    ),
  );
}
