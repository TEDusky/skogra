import 'package:flutter_bloc/flutter_bloc.dart';

import 'session.dart';
import 'session_store.dart';

/// The session loop: idle → arming → running → confirm → note → idle
/// (docs/main/main-timer.md). Every step is saved as it happens.
///
/// Time is not counted here: a running session keeps when it started, and
/// time left is worked out from the clock whenever it is asked for.
class SessionCubit extends Cubit<Session> {
  SessionCubit(this._store, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(_store.load() ?? const Session()) {
    // Reopened after its time ran out: straight to confirm.
    timeUp();
  }

  final SessionStore _store;
  final DateTime Function() _now;

  /// Tags used lately, the last one first: what arming and confirm offer.
  /// None at first: every tag is one the user wrote.
  List<String> get tags => List.unmodifiable(_tags);
  late List<String> _tags = _store.loadTags();
  static const _keepTags = 8;

  /// [tag] was used: first in the list, once, whatever its case.
  void _used(String? tag) {
    if (tag == null) return;
    final k = tag.toLowerCase();
    _tags = [
      tag,
      ..._tags.where((t) => t.toLowerCase() != k),
    ].take(_keepTags).toList();
    _store.saveTags(_tags);
  }

  @override
  void onChange(Change<Session> change) {
    super.onChange(change);
    _store.save(change.nextState);
  }

  Duration get left => state.leftAt(_now());

  /// Tap play: ask what the session is for.
  void arm() {
    if (state.phase != Phase.idle) return;
    emit(_idle(state.intention, state.tag, phase: Phase.arming));
  }

  /// Back from arming: nothing starts, and the length is not kept.
  void cancel() {
    if (state.phase != Phase.arming) return;
    emit(_idle(state.intention, state.tag));
  }

  /// Start, with what it is for ([intention] empty or null: skipped).
  /// The length sticks: the next session starts from it.
  void start({String? intention, String? tag, required int minutes}) {
    if (state.phase != Phase.arming) return;
    _used(_line(tag));
    emit(
      Session(
        phase: Phase.running,
        minutes: minutes.clamp(Session.minMinutes, Session.maxMinutes),
        intention: _line(intention),
        tag: _line(tag),
        startedAt: _now(),
      ),
    );
  }

  /// Held to stop: on to confirm, however much time is left.
  void stop() {
    if (state.phase != Phase.running) return;
    emit(_at(Phase.confirm));
  }

  /// Running and its time is up: on to confirm. True if it went.
  bool timeUp() {
    if (state.phase != Phase.running || left > Duration.zero) return false;
    emit(_at(Phase.confirm));
    return true;
  }

  /// Did you finish it? Yes: what was meant is what got done.
  void yes() {
    final it = state.intention;
    if (state.phase != Phase.confirm || it == null) return;
    emit(_at(Phase.note, label: it, tag: state.tag));
  }

  /// I finished something (else): [label] got done, under [tag].
  void finishedSomething(String label, String? tag) {
    final l = _line(label);
    if (state.phase != Phase.confirm || l == null) return;
    _used(_line(tag));
    emit(_at(Phase.note, label: l, tag: _line(tag)));
  }

  /// Not yet: no light. What was meant stays for the next session.
  void notYet() {
    if (state.phase != Phase.confirm) return;
    emit(_idle(state.intention, state.tag));
  }

  /// The note saved ([note] empty or null: skipped). The session is done:
  /// it leaves what was earned, for the light, and is idle again with the
  /// same tag and no intention. Null when there was nothing to finish.
  Earned? finish([String? note]) {
    final s = state;
    if (s.phase != Phase.note || s.label == null) return null;
    final earned = Earned(
      label: s.label!,
      tag: s.tag,
      note: _line(note),
      minutes: s.minutes,
      finishedAt: _now(),
    );
    emit(_idle(null, s.tag));
    return earned;
  }

  Session _idle(String? intention, String? tag, {Phase phase = Phase.idle}) =>
      Session(
        phase: phase,
        minutes: state.minutes,
        intention: intention,
        tag: tag,
      );

  Session _at(Phase phase, {String? label, String? tag}) => Session(
    phase: phase,
    minutes: state.minutes,
    intention: state.intention,
    tag: phase == Phase.note ? tag : state.tag,
    startedAt: state.startedAt,
    label: label,
  );

  /// Trimmed, or null when there is nothing in it.
  static String? _line(String? s) {
    final t = s?.trim();
    return t == null || t.isEmpty ? null : t;
  }
}
