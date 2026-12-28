part of 'skogsra_game.dart';

/// Reading a light: what got finished there, written in the air over it,
/// as the clock writes what a session is for. And the breath a new light
/// takes once it is lit, so it shows it is there to tap.
extension _Reading on SkogsraGame {
  /// The breath: after the wanderer turns back to the way, over this long,
  /// up to this much brighter.
  static const _pulseDelay = .3, _pulseLength = 1.8, _pulseAmp = .55;

  double get _pulseEnd => _pulseDelay + _pulseLength;

  void _readingStep(double dt) {
    // Gone on the way back up, or when something starts.
    if (_readId != null &&
        (locked || _cam.yTarget < .5 || indexOf(_readId!) < 0)) {
      _readId = null;
    }
    _wordsA += ((_readId != null ? 1 : 0) - _wordsA) * min(1, dt * 7);
    if (_readId == null && _wordsA < .01) _wordsId = null;
    if (_pulseId != null) {
      _pulseT += dt;
      if (_pulseT > _pulseEnd) _pulseId = null;
    }
  }

  /// How much brighter light [i] burns: a breath once it is lit, and a
  /// little while it is read.
  double _boostOf(int i) {
    final id = _entries[i].id;
    var b = 1.0;
    if (id == _pulseId) {
      final s = ((_pulseT - _pulseDelay) / _pulseLength).clamp(0.0, 1.0);
      b += _pulseAmp * (1 - cos(2 * pi * s)) / 2;
    }
    if (id == _wordsId) b += .25 * _wordsA;
    return b;
  }

  /// Where the words of the light being read go on screen, or null.
  _Words? _wordsLayout() {
    final id = _wordsId;
    if (id == null || _wordsA < .01) return null;
    final i = indexOf(id);
    if (i < 0) return null;
    final e = _entries[i];
    final k = lightKindById[e.kindId]!;
    // Over the light, clear of its object (a lantern hangs high).
    final top = min(k.emitterY - 32, -84.0) * _objScale;
    final world = Offset(xs[i] - camX, _screenGround(xs[i]) + top);
    final at = _anchor + (world - _anchor) * _z;

    final caps = _painter(_when(e), 11 * u, Pal.uiDim, FontWeight.w600, 1.6);
    final label = e.label.trim();
    final words = label.isEmpty
        ? null
        : _painter(
            label,
            16 * u,
            Pal.ui,
            FontWeight.w400,
            .2,
            maxLines: 3,
            maxWidth: w * .66,
          );
    final gap = 6 * u, mark = 7 * u, markGap = 11 * u;
    final height =
        caps.height + (words == null ? 0 : gap + words.height) + markGap + mark;
    final width = max(caps.width, words?.width ?? 0);
    // The whole of it on screen, under the controls at the top.
    final x = at.dx.clamp(width / 2 + 20 * u, w - width / 2 - 20 * u);
    final bottom = max(at.dy, 112 * u + height);
    final rect = Rect.fromLTRB(
      x - width / 2,
      bottom - height,
      x + width / 2,
      bottom,
    );
    return _Words(
      index: i,
      rect: rect,
      caps: caps,
      words: words,
      wordsTop: rect.top + caps.height + gap,
      mark: Offset(at.dx.clamp(rect.left, rect.right), bottom - mark / 2),
      markSize: mark,
      color: k.color,
    );
  }

  /// The day it was finished, and its tag: TODAY · WORK.
  static String _when(TrailEntry e) {
    final d = DateTime.utc(1970).add(Duration(days: e.day));
    final day = Dates.heading(DateTime(d.year, d.month, d.day), DateTime.now());
    final tag = e.tag;
    return (tag == null ? day : '$day · $tag').toUpperCase();
  }

  void _words(Canvas c) {
    final l = _wordsLayout();
    if (l == null) return;
    // Rises a little as it comes; goes with the trail view.
    final a = _ease(_wordsA) * ((camY - .5) / .4).clamp(0.0, 1.0);
    if (a < .01) return;
    c.save();
    c.translate(0, (1 - a) * 6 * u);
    // A little night gathered behind the words, so they read over anything.
    // As wide as the words: a circle, squashed.
    final r = l.rect.inflate(30 * u);
    c.save();
    c.translate(r.center.dx, r.center.dy);
    c.scale(1, r.height / r.width);
    c.drawCircle(
      Offset.zero,
      r.width / 2,
      Paint()
        ..shader = Gradient.radial(
          Offset.zero,
          r.width / 2,
          [
            Pal.deep.withValues(alpha: .72 * a),
            Pal.deep.withValues(alpha: .42 * a),
            Pal.deep.withValues(alpha: 0),
          ],
          [0, .5, 1],
        ),
    );
    c.restore();
    _paintFaded(
      c,
      l.caps,
      Offset(l.rect.center.dx - l.caps.width / 2, l.rect.top),
      a,
    );
    final words = l.words;
    if (words != null) {
      _paintFaded(
        c,
        words,
        Offset(l.rect.center.dx - words.width / 2, l.wordsTop),
        a,
      );
    }
    // A small flat diamond in the light's own colour, over the light.
    final m = l.mark, s = l.markSize / 2;
    c.drawPath(
      Path()
        ..moveTo(m.dx, m.dy - s)
        ..lineTo(m.dx + s * .7, m.dy)
        ..lineTo(m.dx, m.dy + s)
        ..lineTo(m.dx - s * .7, m.dy)
        ..close(),
      Paint()..color = l.color.withValues(alpha: a * .9),
    );
    c.restore();
  }
}

/// The words of a light being read, laid out on screen.
class _Words {
  _Words({
    required this.index,
    required this.rect,
    required this.caps,
    required this.words,
    required this.wordsTop,
    required this.mark,
    required this.markSize,
    required this.color,
  });
  final int index;
  final Rect rect;
  final TextPainter caps;
  final TextPainter? words;
  final double wordsTop, markSize;
  final Offset mark;
  final Color color;
}
