/// Where one focus session is (docs/main/main-timer.md). Placing the light
/// is the scene's, after [Phase.note]: the session is idle again by then.
enum Phase { idle, arming, running, confirm, note }

/// One focus session, as far as it got. Immutable: every step makes a new
/// one.
class Session {
  const Session({
    this.phase = Phase.idle,
    this.minutes = 25,
    this.intention,
    this.tag,
    this.startedAt,
    this.label,
  });

  final Phase phase;

  /// Length in whole minutes (1–180). Running: of this session. Otherwise
  /// what the clock shows and arming starts from: the last one started.
  final int minutes;

  /// What it is meant to get done, and its project tag; null when skipped.
  /// Idle and arming: what arming starts from (kept after "not yet").
  final String? intention;
  final String? tag;

  /// When it started: running and confirm.
  final DateTime? startedAt;

  /// What got done (note): the intention, or the line typed at confirm.
  final String? label;

  static const minMinutes = 1, maxMinutes = 180;

  Duration get length => Duration(minutes: minutes);

  /// Time left at [now]: start + length − now, never below zero.
  Duration leftAt(DateTime now) {
    final s = startedAt;
    if (s == null) return length;
    final left = s.add(length).difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// What is kept when the app is killed. Arming is kept as idle: nothing
  /// has started yet, and the length is only kept once a session starts.
  Map<String, Object?> toJson() => {
    'phase': (phase == Phase.arming ? Phase.idle : phase).name,
    'minutes': minutes,
    'intention': intention,
    'tag': tag,
    'startedAt': startedAt?.toIso8601String(),
    'label': label,
  };

  static Session fromJson(Map<String, Object?> j) {
    final phase = Phase.values.byName(j['phase'] as String);
    final startedAt = j['startedAt'] == null
        ? null
        : DateTime.parse(j['startedAt'] as String);
    final label = j['label'] as String?;
    // A session that cannot go on from where it was is idle again.
    final broken =
        ((phase == Phase.running || phase == Phase.confirm) &&
            startedAt == null) ||
        (phase == Phase.note && label == null);
    return Session(
      phase: broken ? Phase.idle : phase,
      minutes: (j['minutes'] as int).clamp(minMinutes, maxMinutes),
      intention: j['intention'] as String?,
      tag: j['tag'] as String?,
      startedAt: startedAt,
      label: label,
    );
  }
}

/// What a finished session leaves: one receipt, for one light.
class Earned {
  const Earned({
    required this.label,
    required this.tag,
    required this.note,
    required this.minutes,
    required this.finishedAt,
  });

  final String label;
  final String? tag;
  final String? note;
  final int minutes;

  /// When the note step was saved or skipped: the day it belongs to.
  final DateTime finishedAt;
}
