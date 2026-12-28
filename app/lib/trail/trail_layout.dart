import 'dart:math';

/// What the trail needs to know about one receipt.
class TrailEntry {
  const TrailEntry({
    required this.id,
    required this.day,
    required this.kindId,
    this.tag,
    this.label = '',
  });

  final String id;

  /// Local day number (days since some epoch). Only differences matter.
  final int day;
  final String kindId;
  final String? tag;

  /// The one line from confirm: what got finished. Shown on the board.
  final String label;
}

/// Positions along the path, from order and day gaps (docs/main/main-trail.md).
/// Nothing here is stored; the same entries always give the same positions.
class TrailLayout {
  TrailLayout({required this.spacing, required this.startX});

  final double spacing;
  final double startX;

  static const gapPerEmptyDay = .5;
  static const maxGap = 3.0;
  static const jitter = .1;

  List<double> positions(List<TrailEntry> entries) {
    final out = <double>[];
    var x = startX;
    for (var i = 0; i < entries.length; i++) {
      if (i > 0) {
        final empty = max(0, entries[i].day - entries[i - 1].day - 1);
        x += spacing * min(1 + gapPerEmptyDay * empty, maxGap);
      }
      out.add(x + _offset(entries[i].id));
    }
    return out;
  }

  /// ± 10 % of spacing, from the id, so a light always lands in the same spot.
  double _offset(String id) {
    var h = 0x811C9DC5;
    for (final c in id.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
    }
    return ((h / 0xFFFFFFFF) * 2 - 1) * jitter * spacing;
  }
}

/// Whether a light with [tag] matches the tag [filter] (null: all do).
/// Tags are the same whatever their case, as everywhere in the app.
bool tagMatches(String? tag, String? filter) =>
    filter == null || tag?.toLowerCase() == filter.toLowerCase();
