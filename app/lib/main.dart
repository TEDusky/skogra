import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'dev/dev_panel.dart';
import 'platform/buzz.dart';
import 'platform/session_alarm.dart';
import 'receipts/receipt_store.dart';
import 'receipts/receipts_cubit.dart';
import 'screens/about_screen.dart';
import 'screens/detail_screen.dart';
import 'screens/list_screen.dart';
import 'scene/night_choice.dart';
import 'scene/palette.dart';
import 'scene/scene_touches.dart';
import 'scene/skogsra_game.dart';
import 'session/moments.dart';
import 'session/session.dart';
import 'session/session_cubit.dart';
import 'session/session_store.dart';
import 'trail/demo.dart';
import 'trail/trail_layout.dart';
import 'ui/main_chrome.dart';
import 'ui/side_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Portrait only: the trail is laid out for a tall screen. (Also set in
  // AndroidManifest.xml and Info.plist, so it holds before Flutter starts.)
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Everything as it was left: the session where it was, the receipts and
  // their lights.
  final (sessions, receipts, alarm, nights) = await (
    PrefsSessionStore.open(),
    FileReceiptStore.open().then(ReceiptsCubit.open),
    LocalSessionAlarm.open(),
    NightChoice.open(),
  ).wait;
  // This opening's night, from the first frame.
  Pal.night = nights.tonight;
  runApp(
    SkogsraApp(
      session: SessionCubit(sessions),
      receipts: receipts,
      alarm: alarm,
      nights: nights,
    ),
  );
}

class SkogsraApp extends StatelessWidget {
  const SkogsraApp({
    super.key,
    this.session,
    this.receipts,
    this.alarm,
    this.nights,
  });

  final SessionCubit? session;
  final ReceiptsCubit? receipts;
  final SessionAlarm? alarm;
  final NightChoice? nights;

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
      home: MainScreen(
        session: session,
        receipts: receipts,
        alarm: alarm,
        nights: nights,
      ),
    );
  }
}

/// Main: the scene with a light for every receipt, the session loop over
/// it, and (for now) a dev panel.
class MainScreen extends StatefulWidget {
  const MainScreen({
    super.key,
    this.session,
    this.receipts,
    this.alarm,
    this.nights,
  });

  /// The session loop; without one, a session kept only while it runs.
  final SessionCubit? session;

  /// The receipts; without them, an empty trail kept only while it is open.
  final ReceiptsCubit? receipts;

  /// The end of a session while the app is away; without it, none.
  final SessionAlarm? alarm;

  /// Which night it is; without it, the first one, changed only by a tap
  /// on the moon and kept while it is open.
  final NightChoice? nights;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  late final SessionCubit session;
  late final ReceiptsCubit receipts;
  late final SessionAlarm alarm;
  late final NightChoice nights;
  late final SkogsraGame game;
  StreamSubscription<Session>? _changes;
  StreamSubscription<ReceiptsState>? _receiptChanges;
  Timer? _ticker;
  bool _foreground = true;
  bool _alarmSet = false;

  /// A fake trail from the dev panel, shown in place of the receipts.
  Demo? _demo;

  /// A side page (List, Detail, About) is open over the scene.
  bool _covered = false;
  int _opened = 0;

  @override
  void initState() {
    super.initState();
    session = widget.session ?? SessionCubit(MemorySessionStore());
    receipts = widget.receipts ?? ReceiptsCubit(MemoryReceiptStore());
    alarm = widget.alarm ?? const NoAlarm();
    nights = widget.nights ?? NightChoice.memory();
    game = SkogsraGame(entries: _mine())
      ..filterTag = receipts.state.filterTag
      ..showNight(nights.tonight, now: true);
    // The app is open: no notification to come, nor one left showing.
    alarm.clear();
    WidgetsBinding.instance.addObserver(this);
    _show(session.state);
    _changes = session.stream.listen((s) {
      _show(s);
      setState(() {});
    });
    _receiptChanges = receipts.stream.listen(_follow);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _changes?.cancel();
    _receiptChanges?.cancel();
    _ticker?.cancel();
    if (widget.session == null) session.close();
    if (widget.receipts == null) receipts.close();
    super.dispose();
  }

  List<TrailEntry> _mine() => [for (final r in receipts.state.all) r.entry];

  /// The moon was tapped: the next night.
  void _nextNight() {
    game.showNight(nights.next());
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    switch (state) {
      case AppLifecycleState.resumed:
        // Back from the background: the time may have run out meanwhile. No
        // buzz for that: it ended while no one was looking.
        _away(false);
        _tick(buzz: false);
        // Back after a while, as if opened again: a new night comes over.
        game.showNight(nights.back());
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _away(true);
        nights.left();
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  /// Away from the app with a session running: its end comes as a
  /// notification. Back in the app: none. (Set only on the way out, so a
  /// session that ends with the app open has its buzz and no notification.)
  void _away(bool away) {
    final s = session.state;
    final start = s.startedAt;
    if (away) {
      if (_alarmSet || s.phase != Phase.running || start == null) return;
      _alarmSet = true;
      alarm.set(start.add(s.length), intention: s.intention);
    } else {
      _alarmSet = false;
      alarm.clear();
    }
  }

  /// The scene shows where the session is.
  void _show(Session s) {
    final running = s.phase == Phase.running;
    // A session is about the user's own trail, not a fake one.
    if (s.phase == Phase.arming && _demo != null) _showDemo(null);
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
    if (session.timeUp() && buzz && _foreground) Buzz.sessionEnd();
  }

  /// Tap play. The first time, Android asks whether the app may notify: the
  /// end of a session comes that way when the app is not open.
  void _arm() {
    session.arm();
    alarm.askOnce();
  }

  void _stop() {
    session.stop();
    HapticFeedback.mediumImpact();
  }

  /// The session was earned: it is kept as a receipt, and its light goes on
  /// the trail.
  void _earned(Earned e) {
    final r = receipts.add(e);
    game.place(r.entry);
  }

  /// The dev panel's fake trail, or the receipts again (null).
  void _showDemo(Demo? d) {
    _demo = d;
    game
      ..setEntries(d?.entries ?? _mine())
      ..filterTag = d == null ? receipts.state.filterTag : null;
    setState(() {});
  }

  void _filter(String? tag) {
    if (_demo == null) receipts.filter(tag);
    game.filterTag = tag;
  }

  /// Tags to pick from: the session's own first, then the ones used lately.
  /// Only tags the user wrote.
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

  /// Tags to pick from when editing a receipt: the ones used lately, then
  /// the rest on the receipts.
  List<String> _allTags() {
    final out = <String>[];
    for (final t in [...session.tags, ...receipts.tags]) {
      if (out.any((o) => o.toLowerCase() == t.toLowerCase())) continue;
      out.add(t);
      if (out.length == 8) break;
    }
    return out;
  }

  static String _fmt(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  /// The receipts changed (Detail): the trail follows. A deleted light goes
  /// out and the trail closes up; an edited one stays as it is.
  void _follow(ReceiptsState r) {
    if (_demo == null) {
      game.filterTag = r.filterTag;
      final ids = {for (final x in r.all) x.id};
      for (final e in [...game.entries]) {
        if (!ids.contains(e.id)) game.removeEntry(e.id);
      }
      for (final x in r.all) {
        game.updateEntry(x.entry);
      }
    }
    setState(() {});
  }

  /// A side page over the scene. The controls over the scene go; once the
  /// page is all there, the woods behind it rest (no frames drawn for
  /// nothing), and go on as it is closed.
  Future<void> _open(Widget page) async {
    final n = ++_opened;
    setState(() => _covered = true);
    final closed = Navigator.of(
      context,
    ).push(sideRoute(BlocProvider.value(value: receipts, child: page)));
    Future.delayed(const Duration(milliseconds: 360), () {
      if (_covered && n == _opened) game.pauseEngine();
    });
    await closed;
    game.resumeEngine();
    if (mounted && n == _opened) setState(() => _covered = false);
  }

  void _openAbout() => _open(const AboutScreen());

  void _openList() =>
      _open(ListScreen(tags: _allTags, onShowOnTrail: game.showLight));

  /// A light tapped on the trail: its receipt. (On a fake trail, only what
  /// it is.)
  void _openLight(int i) {
    if (game.locked || session.state.phase != Phase.idle) return;
    final e = game.entries[i];
    if (_demo == null) {
      _open(DetailScreen(id: e.id, tags: _allTags()));
      return;
    }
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
    game.bottomInset = MediaQuery.viewPaddingOf(context).bottom;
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
                onStart: _arm,
                onStop: _stop,
                onLight: _openLight,
                onMoon: _nextNight,
              ),
            ),
            Positioned.fill(
              child: MainChrome(
                game: game,
                idle: idle && !_covered,
                tags: _demo == null ? receipts.tags : const [],
                filter: receipts.state.filterTag,
                onFilter: _filter,
                onAbout: _openAbout,
                onList: _openList,
              ),
            ),
            Positioned.fill(
              child: SessionMoments(
                tags: _tags,
                onDial: (m) => game.dialMinutes = m,
                onEarned: _earned,
              ),
            ),
            // Dev only (debug and profile builds, never release): fake trails
            // and the frame rate, folded away.
            if (idle && !kReleaseMode && !_covered)
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: DevPanel(
                      game: game,
                      demo: _demo,
                      onDemo: _showDemo,
                      onFilter: _filter,
                      onNight: _nextNight,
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
