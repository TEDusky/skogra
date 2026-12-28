import 'dart:math';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart'
    show TextPainter, TextSpan, TextStyle, TextAlign, FontWeight;

import '../trail/trail_layout.dart';
import '../ui/dates.dart';
import 'light_art.dart';
import 'light_kinds.dart';
import 'palette.dart';
import 'sign_art.dart';
import 'trail_camera.dart';
import 'wanderer.dart';
import 'woods.dart';

part 'placing.dart';
part 'reading.dart';
part 'sky_render.dart';
part 'woods_render.dart';

/// The Main scene: sky with the clock on top, the trail in the woods below.
///
/// Boundary (docs/tech.md): entries in, taps out. Everything here is drawing,
/// camera and animation; it holds no app state of its own.
///
/// This file holds the scene's state, where things stand on the trail, and
/// what touches do. The rest is split by concern:
/// - [TrailCamera]: how the camera moves (drags, flicks, springs, zoom);
/// - [Wanderer]: the wanderer's own state (gait, turning, looking back);
/// - placing.dart: lighting a new light, from going down to the trail to
///   the flame landing;
/// - reading.dart: a light's words over it when tapped, and the breath a
///   new light takes;
/// - sky_render.dart: the sky, clouds and the clock, in screen space;
/// - woods_render.dart: the zoomed woods and all the light in them.
class SkogsraGame extends Game {
  SkogsraGame({List<TrailEntry> entries = const []})
    : _entries = List.of(entries);

  // ---- inputs from the app ----
  List<TrailEntry> _entries;
  String? filterTag;
  bool running = false;

  /// 0..1 of the session left, when running.
  double remaining = 1;

  /// What the running session is for, and its tag (null: skipped).
  String? sessionIntention, sessionTag;
  String lengthLabel = '25:00';
  String timeLeftLabel = '';

  /// 0..1 while the stop button is held.
  double holdProgress = 0;

  /// A moment of the session is open over the sky (arming, confirm, note):
  /// the clock rises to make room for it, the view stays on the timer, and
  /// the scene takes no touches.
  bool asking = false;

  /// While arming: the length being set, shown in the clock in place of
  /// play.
  int? dialMinutes;

  /// Called when the clock is tapped while idle.
  VoidCallback? onPlay;

  final fps = ValueNotifier<double>(0);

  /// For the controls over the scene: where the view is, 0 the timer view to
  /// 1 the trail view (in steps of .02, so they are not rebuilt every frame).
  final viewY = ValueNotifier<double>(0);

  /// ...and whether a light is being placed.
  final placingNow = ValueNotifier<bool>(false);

  /// Off only to check surface light on its own.
  bool debugGlow = true;

  // ---- view ----
  double w = 390, h = 844;
  double get u => w / 390;
  double get trailTop => _cam.trailTop;
  late WoodsGeometry geo;
  late TrailLayout layout;
  List<double> xs = [];

  // ---- camera ----
  late final _cam = TrailCamera(
    () => _roam ? (-1e9, 1e9) : (_camXMin, _camXMax),
  );
  bool _roam = false;

  /// Dev: the camera free along the woods, past both ends of the trail.
  /// Turned off, it glides back to the nearest end.
  bool get roam => _roam;
  set roam(bool on) {
    if (_roam == on) return;
    _roam = on;
    if (!on) _cam.glideTo(camX);
  }

  /// 0 = timer view, 1 = trail view.
  double get camY => _cam.y;
  set camY(double v) => _cam.y = v;
  double get camYTarget => _cam.yTarget;
  set camYTarget(double v) => _cam.yTarget = v;

  /// The trail at the left edge of the screen, unzoomed.
  double get camX => _cam.x;
  set camX(double v) => _cam.x = v;

  /// Zoom of the trail view (pinch): 1 = the designed size.
  double get zoom => _cam.zoom;
  set zoom(double v) => _cam.zoom = v;
  double get _z => _cam.z;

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
  void zoomBy(double k) => _cam.zoomBy(k);

  /// How much of the bottom of the screen the system keeps (the navigation
  /// bar), in dp: the arrow down stays above it.
  double bottomInset = 0;

  // ---- the night ----
  Night _nightFrom = Pal.night, _nightTo = Pal.night;
  double _nightT = 1;

  /// The night it is, or is turning into.
  Night get night => _nightTo;

  /// Turn to night [n]: over a second and a half, the sky, the woods and
  /// the moon going over together; or at once.
  void showNight(Night n, {bool now = false}) {
    if (now) {
      _nightFrom = _nightTo = Pal.night = n;
      _nightT = 1;
      return;
    }
    if (n.id == _nightTo.id) return;
    _nightFrom = Pal.night;
    _nightTo = n;
    _nightT = 0;
  }

  void _nightStep(double dt) {
    if (_nightT >= 1) return;
    _nightT = min(1, _nightT + dt / 1.5);
    final e = _nightT * _nightT * (3 - 2 * _nightT);
    Pal.night = Night.lerp(_nightFrom, _nightTo, e);
  }

  /// Whether [p] on screen is on the moon, with the trail in view.
  bool hitsMoon(Offset p) {
    if (camY < .9) return false;
    final (m, r) = _moonPlace();
    return (_toWorld(p) - m).distance < max(r * 1.4, 28.0);
  }

  /// Where the moon is on screen. The way back from [hitsMoon], for tests.
  Offset moonScreen() => _anchor + (_moonPlace().$1 - _anchor) * _z;

  // ---- reading a light ----
  /// The light being read, and the one whose words show (they stay while
  /// they fade, after the reading ends).
  String? _readId, _wordsId;
  double _wordsA = 0;

  /// The light just lit, and how long since: it breathes once.
  String? _pulseId;
  double _pulseT = 0;

  /// The light being read, or null.
  int? get reading {
    final id = _readId;
    final i = id == null ? -1 : indexOf(id);
    return i < 0 ? null : i;
  }

  /// Read light [i]: what got finished there is written over it, and it
  /// burns a little brighter. Null: the words go.
  void read(int? i) {
    if (i == null || i < 0 || i >= _entries.length) {
      _readId = null;
      return;
    }
    final id = _entries[i].id;
    if (id == _readId) return;
    _readId = _wordsId = id;
    _wordsA = 0;
  }

  /// The light whose words are at [p] on screen, or null.
  int? wordsAt(Offset p) {
    if (_readId == null) return null;
    final l = _wordsLayout();
    if (l == null || !l.rect.inflate(14 * u).contains(p)) return null;
    return l.index;
  }

  // ---- animation ----
  double t = 0, runT = 0;

  /// One stream of chance for the whole scene, so a run plays out the same
  /// every time.
  final _rnd = Random(11);
  late final _wanderer = Wanderer(_rnd);

  double get charX => _wanderer.x;
  double get charFace => _wanderer.face;
  double get charRaise => _wanderer.raise;
  bool get charWalking => _wanderer.walking;

  _Placing? _placing;
  final _sparks = <_Spark>[];
  late final List<_Flake> _snow;
  late final List<_Cloud> _clouds;
  late final List<_Star> _stars;
  double _fpsAcc = 0;
  int _fpsFrames = 0;

  /// How far the clock has risen for a moment (0..1), and how fast.
  double _askT = 0, _askV = 0;

  /// How much the length being set shows in the clock (0..1), and the last
  /// one set, so it can fade out after arming.
  double _dialT = 0;
  int _dialShown = 25;

  // Caches for drawing.
  final _textCache = <String, TextPainter>{};
  final _stoneCache = <int, Path>{};
  final _giantCache = <int, Path>{};

  bool get locked => running || asking || _placing != null;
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
    _cam
      ..w = w
      ..h = h;
    geo = WoodsGeometry(w: w, h: h);
    // Far enough apart that even zoomed all the way out, with a light in the
    // middle of the screen, its neighbours (and their glow) are off it:
    // 3.2 screens at zoomMin .25, at least 2.6 with the jitter.
    layout = TrailLayout(spacing: w / TrailCamera.zoomMin * .8, startX: w * .5);
    if (first) {
      _relayout();
      return;
    }
    xs = layout.positions(_entries);
    _levelGround();
    _wanderer.x *= k;
    _cam.resize(k);
    final p = _placing;
    if (p != null) {
      p.walkTo *= k;
      p.speed = null;
    }
  }

  bool _sized = false;

  // ---------------------------------------------------------------- entries

  void setEntries(List<TrailEntry> e) {
    _placing = null;
    _readId = _wordsId = _pulseId = null;
    _entries = List.of(e);
    _relayout();
  }

  /// Adds a light: tag filter clears, camera goes down to the character, the
  /// character walks to the new spot and lights it.
  void place(TrailEntry e) {
    if (_placing != null) return;
    _wanderer.setOff();
    filterTag = null;
    _entries.add(e);
    xs = layout.positions(_entries);
    _levelGround();
    _placing = _Placing(
      index: _entries.length - 1,
      walkTo: _standX(_entries.length - 1),
    );
    _cam
      ..stopGlide()
      ..startFollow();
  }

  int indexOf(String id) => _entries.indexWhere((e) => e.id == id);

  /// A receipt was edited: its light stays where it is and looks the same.
  /// Only whether it matches the tag filter may change.
  void updateEntry(TrailEntry e) {
    final i = indexOf(e.id);
    if (i >= 0) _entries[i] = e;
  }

  /// A receipt was deleted: its light goes out, the lights after it move
  /// back, and the view stays at the spot where it was.
  void removeEntry(String id) {
    final i = indexOf(id);
    if (i < 0) return;
    _placing = null;
    _entries.removeAt(i);
    xs = layout.positions(_entries);
    _levelGround();
    _wanderer.standAt(_restX(_entries.length));
    final j = min(i, xs.length - 1);
    _cam
      ..stopGlide()
      ..jumpTo(j == xs.length - 1 ? _homeCamX(j) : xs[j] - w * .5);
  }

  /// Show on trail: down to the trail view, the camera easing to light [id],
  /// its words over it.
  void showLight(String id) {
    final i = indexOf(id);
    if (i < 0 || _placing != null || running || asking) return;
    _cam.yTarget = 1;
    _glideTo(i);
    read(i);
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

  /// Dev: roam to the next thing built on a hill past the middle of the
  /// screen ([dir] 1), or the one before it (-1), and put it in the middle.
  void jumpLandmark(int dir) {
    if (_placing != null) return;
    final near = woodsLayers.firstWhere((l) => l.landmarks > 0);
    // Layer x = screen x + camera x × parallax. From where a glide is
    // going, so pressing again goes on to the one after.
    final mid = w * .5 + _cam.xGoal * near.px;
    final chunk = w * 2;
    for (var n = 0; n < 200; n++) {
      final a = dir > 0 ? mid + n * chunk : mid - (n + 1) * chunk;
      final found = [
        for (final m in geo.mountains(near, a, a + chunk))
          if (m.site case final s?) s.body.getBounds().center.dx,
      ].where((x) => dir > 0 ? x > mid + 1 : x < mid - 1).toList()..sort();
      if (found.isEmpty) continue;
      roam = true;
      final x = dir > 0 ? found.first : found.last;
      _cam.glideTo((x - w * .5) / near.px);
      return;
    }
  }

  void _glideTo(int i) => _cam.glideTo(xs[i] - w * .5);

  /// Lays the trail out anew: the wanderer by the last light, the camera on
  /// the two of them.
  void _relayout() {
    xs = layout.positions(_entries);
    _levelGround();
    _wanderer.standAt(_restX(_entries.length));
    _cam.jumpTo(_homeCamX(xs.length - 1));
  }

  // ------------------------------------------------- where things stand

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

  /// Where the wanderer waits with [n] lights behind it. With none, half a
  /// spacing before the first light's spot: the first light is a journey too.
  double _restX(int n) =>
      n == 0 ? layout.startX - layout.spacing * .5 : _standX(n - 1);

  /// Where the character stands by light [i]: past its board, clear of it.
  double _standX(int i) =>
      _signX(i) +
      SignArt.size(_entries[i].id.hashCode, _fu).width / 2 +
      16 * _fu;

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

  // ---- framing: where the camera may go, and where it rests ----
  // Thought of by the point of the trail in the middle of the screen,
  // camX + w/2: the zoom is about the middle, so that point stays put.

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

  // ---------------------------------------------------------------- input

  /// Vertical pan in screen dp.
  void panY(double dy) {
    if (locked) return;
    _cam.panY(dy);
  }

  /// Sideways pan in screen dp. Only on the trail.
  void panX(double dx) {
    if (locked) return;
    _cam.panX(dx);
  }

  void endPan(double vx, double vy, {required bool vertical}) {
    if (locked) return;
    _cam.endPan(vx, vy, vertical: vertical);
  }

  Offset get clockCenter =>
      Offset(w / 2, h * .47 - camY * trailTop * .95 - h * _askRise * _askT);
  double get clockR => min(w * .27, h * .15);

  /// How big the clock is drawn: smaller as it rises.
  double get _clockScale => 1 - _askShrink * _askT;

  /// For a moment the clock rises by this much of the screen, and shrinks
  /// by this much of its size.
  static const _askRise = .3, _askShrink = .45;

  /// Where the risen clock settles on a [size] screen, and how far out it
  /// reaches (with its ticks): what goes around it is laid out from this.
  static (Offset, double) askedClock(Size size) {
    final w = size.width, h = size.height, u = w / 390;
    final r = min(w * .27, h * .15);
    return (
      Offset(w / 2, h * .47 - h * _askRise),
      (r + 23 * u) * (1 - _askShrink),
    );
  }

  bool hitsClock(Offset p) =>
      (p - clockCenter).distance < clockR * 1.15 * _clockScale;

  /// Index of the light at [p], or null. Tap area is at least 48 dp.
  /// Where on screen light [i] can be tapped (its flame), or null when the
  /// trail is not in view. The way back from [lightAt], for tests.
  Offset? lightScreen(int i) {
    if (camY < .9 || i < 0 || i >= xs.length) return null;
    final k = lightKindById[_entries[i].kindId]!;
    final world = Offset(
      xs[i] - camX,
      _screenGround(xs[i]) + k.emitterY * _objScale * .6,
    );
    return _anchor + (world - _anchor) * _z;
  }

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
    _nightStep(dt);
    _wanderer.update(dt, idle: _placing == null && _entries.isNotEmpty);

    if (running || asking) _cam.yTarget = 0;
    _cam.updateY(dt);
    final v = (camY * 50).roundToDouble() / 50;
    if (v != viewY.value) viewY.value = v;

    // The clock rises for a moment and settles back: a soft spring.
    const ask = 9.0;
    _askV += (ask * ask * ((asking ? 1 : 0) - _askT) - 2 * ask * _askV) * dt;
    _askT += _askV * dt;
    final dial = dialMinutes;
    if (dial != null) _dialShown = dial;
    _dialT += ((dial != null ? 1 : 0) - _dialT) * min(1, dt * 8);

    final p = _placing;
    if (p != null) {
      _updatePlacing(p, dt);
    } else {
      _cam.updateX(dt);
    }

    placingNow.value = _placing != null;
    _readingStep(dt);

    for (final s in _sparks) {
      s.age += dt;
      s.p += s.v * dt;
      s.v = Offset(s.v.dx * .97, s.v.dy - 10 * dt);
    }
    _sparks.removeWhere((s) => s.age > s.life);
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
    _woods(c, sky);
    _vignette(c);
    _words(c);
    _arrows(c);
  }

  @override
  Color backgroundColor() => Pal.skyIdle[0];
}
