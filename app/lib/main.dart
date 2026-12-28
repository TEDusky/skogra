import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dev/dev_panel.dart';
import 'scene/palette.dart';
import 'scene/scene_touches.dart';
import 'scene/skogsra_game.dart';
import 'trail/demo.dart';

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
  late final Demo demo;
  late final SkogsraGame game;

  // Session (stand-in until slice 2).
  DateTime? started;
  Duration length = const Duration(minutes: 25);
  Timer? ticker;

  @override
  void initState() {
    super.initState();
    demo = Demo.make(widget.initialLights);
    game = SkogsraGame(entries: demo.entries)..lengthLabel = _fmt(length);
  }

  @override
  void dispose() {
    ticker?.cancel();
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

  void _showLight(int i) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: SceneTouches(
              game: game,
              onStart: _start,
              onStop: _stop,
              onLight: _showLight,
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: DevPanel(game: game, demo: demo),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
