import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skogsra/session/session.dart';
import 'package:skogsra/session/session_cubit.dart';
import 'package:skogsra/session/session_store.dart';

void main() {
  var now = DateTime(2026, 12, 28, 9);
  DateTime clock() => now;

  SessionCubit make([SessionStore? store]) =>
      SessionCubit(store ?? MemorySessionStore(), now: clock);

  setUp(() => now = DateTime(2026, 12, 28, 9));

  test('a whole session: arm, start, time up, yes, note', () {
    final s = make();
    expect(s.state.phase, Phase.idle);
    expect(s.state.minutes, 25);

    s.arm();
    expect(s.state.phase, Phase.arming);
    s.start(intention: '  Fix the boiler ', tag: 'flat', minutes: 40);
    expect(s.state.phase, Phase.running);
    expect(s.state.intention, 'Fix the boiler');
    expect(s.left, const Duration(minutes: 40));

    now = now.add(const Duration(minutes: 39));
    expect(s.timeUp(), isFalse);
    expect(s.left, const Duration(minutes: 1));
    now = now.add(const Duration(minutes: 2));
    expect(s.timeUp(), isTrue);
    expect(s.state.phase, Phase.confirm);
    expect(s.left, Duration.zero);

    s.yes();
    expect(s.state.phase, Phase.note);
    expect(s.state.label, 'Fix the boiler');

    final e = s.finish('  went well ')!;
    expect(e.label, 'Fix the boiler');
    expect(e.tag, 'flat');
    expect(e.note, 'went well');
    expect(e.minutes, 40);
    expect(e.finishedAt, now);

    // Idle again: the length and the tag stay, the intention does not.
    expect(s.state.phase, Phase.idle);
    expect(s.state.minutes, 40);
    expect(s.state.tag, 'flat');
    expect(s.state.intention, isNull);
  });

  test('cancel keeps nothing of arming, not even the length', () {
    final s = make()..arm();
    s.cancel();
    expect(s.state.phase, Phase.idle);
    expect(s.state.minutes, 25);
  });

  test('skipped intention: no yes, something finished earns', () {
    final s = make()
      ..arm()
      ..start(intention: '   ', tag: null, minutes: 25);
    expect(s.state.intention, isNull);
    s.stop();
    expect(s.state.phase, Phase.confirm);

    s.yes(); // nothing meant: yes does nothing
    expect(s.state.phase, Phase.confirm);
    s.finishedSomething('  ', 'work'); // an empty line earns nothing
    expect(s.state.phase, Phase.confirm);

    s.finishedSomething('Paid the bills', 'flat');
    expect(s.state.phase, Phase.note);
    final e = s.finish()!;
    expect(e.label, 'Paid the bills');
    expect(e.tag, 'flat');
    expect(e.note, isNull);
  });

  test('not yet: no light, what was meant stays for next time', () {
    final s = make()
      ..arm()
      ..start(intention: 'Hang the shelf', tag: 'flat', minutes: 30)
      ..stop()
      ..notYet();
    expect(s.state.phase, Phase.idle);
    expect(s.state.intention, 'Hang the shelf');
    expect(s.state.tag, 'flat');
    expect(s.state.minutes, 30);
    expect(s.finish(), isNull);
  });

  test('steps out of order do nothing', () {
    final s = make();
    s.start(minutes: 10);
    s.stop();
    s.yes();
    s.notYet();
    expect(s.finish(), isNull);
    expect(s.state.phase, Phase.idle);
    s
      ..arm()
      ..arm();
    expect(s.state.phase, Phase.arming);
    s.start(minutes: 999);
    expect(s.state.minutes, 180);
  });

  test('reopened: still running, or straight to confirm when time ran out', () {
    final store = MemorySessionStore();
    make(store)
      ..arm()
      ..start(intention: 'Rake leaves', tag: 'garden', minutes: 25);

    now = now.add(const Duration(minutes: 10));
    var s = make(store);
    expect(s.state.phase, Phase.running);
    expect(s.left, const Duration(minutes: 15));

    now = now.add(const Duration(minutes: 20));
    s = make(store);
    expect(s.state.phase, Phase.confirm);
    expect(s.state.intention, 'Rake leaves');
  });

  test('tags: none at first, the last used first, kept', () async {
    SharedPreferences.setMockInitialValues({});
    var s = make(await PrefsSessionStore.open());
    expect(s.tags, isEmpty);
    s
      ..arm()
      ..start(tag: 'flat', minutes: 25)
      ..stop()
      ..finishedSomething('Paid the bills', 'Work');
    s.finish();
    s
      ..arm()
      ..start(tag: ' FLAT ', minutes: 25)
      ..stop()
      ..notYet()
      ..arm()
      ..start(tag: '  ', minutes: 25);
    // Used again, it moves up, once, as last written.
    expect(s.tags, ['FLAT', 'Work']);

    s = make(await PrefsSessionStore.open());
    expect(s.tags, ['FLAT', 'Work']);
    for (var i = 0; i < 10; i++) {
      s
        ..stop()
        ..notYet()
        ..arm()
        ..start(tag: 't$i', minutes: 25);
    }
    expect(s.tags.length, 8);
    expect(s.tags.first, 't9');
  });

  test('reopened while arming: idle, the length not kept', () {
    final store = MemorySessionStore();
    make(store).arm();
    expect(make(store).state.phase, Phase.idle);
  });

  test('kept in shared preferences, and a broken one starts idle', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await PrefsSessionStore.open();
    make(store)
      ..arm()
      ..start(intention: 'Hang the shelf', tag: null, minutes: 50)
      ..stop()
      ..yes();
    final again = make(await PrefsSessionStore.open()).state;
    expect(again.phase, Phase.note);
    expect(again.label, 'Hang the shelf');
    expect(again.minutes, 50);

    SharedPreferences.setMockInitialValues({'session': '{"phase": 7'});
    expect(make(await PrefsSessionStore.open()).state.phase, Phase.idle);

    SharedPreferences.setMockInitialValues({
      'session': jsonEncode({'phase': 'note', 'minutes': 25}),
    });
    expect(make(await PrefsSessionStore.open()).state.phase, Phase.idle);
  });
}
