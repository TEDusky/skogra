import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'dev/dev_panel.dart';
import 'scene/palette.dart';
import 'scene/scene_touches.dart';
import 'scene/skogsra_game.dart';
import 'session/moments.dart';
import 'session/session.dart';
import 'session/session_cubit.dart';
import 'session/session_store.dart';
import 'trail/demo.dart';
import 'trail/light_picker.dart';
import 'trail/trail_layout.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Portrait only: the trail is laid out for a tall screen. (Also set in
  // AndroidManifest.xml and Info.plist, so it holds before Flutter starts.)
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // The session as it was left: a killed app reopens where it was.
  final store = await PrefsSessionStore.open();
  runApp(SkogsraApp(session: SessionCubit(store)));
}

class SkogsraApp extends StatelessWidget {
  const SkogsraApp({super.key, this.session});

  final SessionCubit? session;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Skogsra',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'Karla',
        scaffoldBackgroundColor: Pal.skyIdle[0],
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: Pal.ui,
          selectionColor: Pal.ui.withValues(alpha: .25),
          selectionHandleColor: Pal.ui,
        ),
      ),
      home: MainScreen(session: session),
    );
  }
}

/// Main: the scene, the session loop over it, and (for now) a dev panel.
/// The trail is still fake until receipts are stored (slice 3).
class MainScreen extends StatefulWidget {
  const MainScreen({super.key, this.initialLights = 10, this.session});

  final int initialLights;

  /// The session loop; without one, a session kept only while it runs.
  final SessionCubit? session;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  late final SessionCubit session;
  late final SkogsraGame game;
  late LightPicker picker;
  StreamSubscription<Session>? _changes;
  Timer? _ticker;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    session = widget.session ?? SessionCubit(MemorySessionStore());
    final demo = Demo.make(widget.initialLights);
    picker = demo.picker;
    game = SkogsraGame(entries: demo.entries);
    WidgetsBinding.instance.addObserver(this);
    _show(session.state);
    _changes = session.stream.listen((s) {
      _show(s);
      setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _changes?.cancel();
    _ticker?.cancel();
    if (widget.session == null) session.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    // Back from the background: the time may have run out meanwhile. No
    // buzz for that: it ended while no one was looking.
    if (_foreground) _tick(buzz: false);
  }

  /// The scene shows where the session is.
  void _show(Session s) {
    final running = s.phase == Phase.running;
    game
      ..running = running
      ..asking = const {
        Phase.arming,
        Phase.confirm,
        Phase.note,
      }.contains(s.phase)
      ..sessionIntention = s.intention
      ..sessionTag = s.tag
      ..lengthLabel = _fmt(s.length);
    if (s.phase != Phase.arming) game.dialMinutes = null;
    if (!running) game.holdProgress = 0;
    if (running && _ticker == null) {
      _ticker = Timer.periodic(
        const Duration(milliseconds: 200),
        (_) => _tick(),
      );
    } else if (!running) {
      _ticker?.cancel();
      _ticker = null;
    }
    _tick(buzz: false);
  }

  /// Time left, worked out from the clock; at zero, on to confirm, with a
  /// buzz if the app is open.
  void _tick({bool buzz = true}) {
    if (session.state.phase != Phase.running) return;
    final left = session.left;
    game
      ..remaining = left.inMilliseconds / session.state.length.inMilliseconds
      ..timeLeftLabel = _fmt(left + const Duration(milliseconds: 999));
    if (session.timeUp() && buzz && _foreground) _buzz();
  }

  /// The clock reached zero with the app open: a short double buzz.
  void _buzz() {
    HapticFeedback.vibrate();
    Future.delayed(const Duration(milliseconds: 220), HapticFeedback.vibrate);
  }

  void _stop() {
    session.stop();
    HapticFeedback.mediumImpact();
  }

  /// The session was earned: its light goes on the trail.
  void _earned(Earned e) {
    game.place(
      TrailEntry(
        id: 'r${e.finishedAt.microsecondsSinceEpoch}',
        day: game.entries.isEmpty ? 0 : game.entries.last.day,
        kindId: picker.pick().id,
        tag: e.tag,
        label: e.label,
      ),
    );
  }

  /// Tags to pick from: the session's own first, then the ones used lately.
  /// Only tags the user wrote: none from the fake trail.
  List<String> _tags() {
    final out = <String>[];
    for (final t in [session.state.tag, ...session.tags]) {
      if (t == null || out.any((o) => o.toLowerCase() == t.toLowerCase())) {
        continue;
      }
      out.add(t);
      if (out.length == 5) break;
    }
    return out;
  }

  static String _fmt(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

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
    final idle = session.state.phase == Phase.idle;
    return BlocProvider.value(
      value: session,
      child: Scaffold(
        // The keyboard covers the scene; it does not squeeze it.
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              child: SceneTouches(
                game: game,
                onStart: session.arm,
                onStop: _stop,
                onLight: _showLight,
              ),
            ),
            Positioned.fill(
              child: SessionMoments(
                tags: _tags,
                onDial: (m) => game.dialMinutes = m,
                onEarned: _earned,
              ),
            ),
            if (idle)
              SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: DevPanel(
                      game: game,
                      pick: () => picker.pick().id,
                      onTrail: (d) => picker = d.picker,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
