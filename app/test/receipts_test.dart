import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/receipts/receipt.dart';
import 'package:skogsra/receipts/receipt_store.dart';
import 'package:skogsra/receipts/receipts_cubit.dart';
import 'package:skogsra/scene/light_kinds.dart';
import 'package:skogsra/session/session.dart';

Receipt _r(String id, DateTime at, {String? tag, String kind = 'lantern'}) =>
    Receipt(
      id: id,
      finishedAt: at,
      label: 'Done $id',
      tag: tag,
      lengthMin: 25,
      lightKind: kind,
    );

Earned _earned(String label, {String? tag, String? note}) => Earned(
  label: label,
  tag: tag,
  note: note,
  minutes: 40,
  finishedAt: DateTime(2026, 12, 28, 21, 15),
);

void main() {
  group('a receipt', () {
    test('goes to JSON and back as it was', () {
      final r = Receipt(
        id: Receipt.newId(),
        finishedAt: DateTime(2026, 12, 28, 23, 40, 12),
        label: 'Fixed the boiler',
        tag: 'flat',
        note: 'The valve was stuck.',
        lengthMin: 35,
        lightKind: 'tent',
      );
      final json = jsonDecode(jsonEncode(r.toJson()));
      expect((json as Map)['finishedAt'], endsWith('Z'));
      final back = Receipt.fromJson(json)!;
      expect(back.id, r.id);
      expect(back.finishedAt.isAtSameMomentAs(r.finishedAt), isTrue);
      expect(back.label, r.label);
      expect(back.tag, 'flat');
      expect(back.note, 'The valve was stuck.');
      expect(back.lengthMin, 35);
      expect(back.lightKind, 'tent');
      expect(back.day, r.day);
    });

    test('ids are new each time', () {
      final ids = {for (var i = 0; i < 100; i++) Receipt.newId()};
      expect(ids, hasLength(100));
      expect(ids.first, hasLength(24));
    });

    test('belongs to its local calendar day, also over summer time', () {
      final late = Receipt.dayOf(DateTime(2026, 3, 28, 23, 59));
      final early = Receipt.dayOf(DateTime(2026, 3, 29, 0, 1));
      expect(early - late, 1);
      // Europe moves its clocks on 29 March 2026: that day is 23 hours.
      final before = Receipt.dayOf(DateTime(2026, 3, 29, 12));
      final after = Receipt.dayOf(DateTime(2026, 3, 30, 12));
      expect(after - before, 1);
      expect(
        Receipt.dayOf(DateTime(2026, 12, 31)) -
            Receipt.dayOf(DateTime(2026, 1, 1)),
        364,
      );
    });

    test('a kind this version does not know draws as the most common', () {
      final r = _r('a', DateTime(2026), kind: 'comet');
      expect(r.entry.kindId, lightKinds.first.id);
      expect(_r('b', DateTime(2026), kind: 'tent').entry.kindId, 'tent');
      // Retired kinds still draw as themselves.
      expect(_r('c', DateTime(2026), kind: 'lamp').entry.kindId, 'lamp');
    });
  });

  group('the receipts file', () {
    test('leaves out a broken receipt, not the file; oldest first', () {
      final ledger = Ledger.fromJson({
        'version': 1,
        'rare': {'cooldown': 4, 'last': 'ice'},
        'receipts': [
          _r('late', DateTime(2026, 5, 2)).toJson(),
          {'id': 'no-label', 'finishedAt': '2026-01-01T00:00:00Z'},
          'not even a map',
          {..._r('bad-date', DateTime(2026)).toJson(), 'finishedAt': 'soon'},
          _r('early', DateTime(2026, 5, 1)).toJson(),
        ],
      });
      expect([for (final r in ledger.receipts) r.id], ['early', 'late']);
      expect(ledger.cooldown, 4);
      expect(ledger.lastRare, 'ice');
    });

    test('something else is not a receipts file', () {
      expect(() => Ledger.fromJson([1, 2]), throwsFormatException);
      expect(() => Ledger.fromJson({'receipts': 3}), throwsFormatException);
    });
  });

  group('kept in a file', () {
    late Directory dir;
    late File file;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('skogsra');
      file = File('${dir.path}/receipts.json');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('nothing there: an empty trail', () async {
      final l = await FileReceiptStore(file).load();
      expect(l.receipts, isEmpty);
      expect(l.cooldown, 0);
    });

    test('saved whole, and read back', () async {
      final store = FileReceiptStore(file);
      final rs = [
        _r('a', DateTime(2026, 12, 1), tag: 'flat'),
        _r('b', DateTime(2026, 12, 3), kind: 'jar'),
      ];
      // Two at once: one after another, the last one stays.
      final first = store.save(Ledger(receipts: rs.take(1).toList()));
      final second = store.save(Ledger(receipts: rs, cooldown: 6));
      await Future.wait([first, second]);
      final back = await FileReceiptStore(file).load();
      expect([for (final r in back.receipts) r.id], ['a', 'b']);
      expect(back.receipts.first.tag, 'flat');
      expect(back.cooldown, 6);
      // No side file left behind.
      expect(dir.listSync().map((f) => f.uri.pathSegments.last), [
        'receipts.json',
      ]);
    });

    test('unreadable: set aside, never written over', () async {
      file.writeAsStringSync('{"receipts": [ {"id": "a", ');
      final store = FileReceiptStore(file);
      final l = await store.load();
      expect(l.receipts, isEmpty);
      final aside = dir
          .listSync()
          .map((f) => f.uri.pathSegments.last)
          .where((n) => n.startsWith('receipts.unreadable-'))
          .toList();
      expect(aside, hasLength(1));
      expect(
        File('${dir.path}/${aside.single}').readAsStringSync(),
        startsWith('{"receipts"'),
      );
      // The next receipt starts a new file.
      await store.save(Ledger(receipts: [_r('n', DateTime(2026))]));
      expect((await store.load()).receipts.single.id, 'n');
    });
  });

  group('the receipts', () {
    test('an earned session becomes a receipt with a light', () async {
      final store = MemoryReceiptStore();
      final c = ReceiptsCubit(store)..filter('work');
      final r = c.add(_earned('Fixed the boiler', tag: 'flat', note: 'Valve.'));
      expect(r.label, 'Fixed the boiler');
      expect(r.tag, 'flat');
      expect(r.note, 'Valve.');
      expect(r.lengthMin, 40);
      expect(r.finishedAt, DateTime(2026, 12, 28, 21, 15));
      expect(lightKindById.containsKey(r.lightKind), isTrue);
      expect(c.state.all, [r]);
      expect(c.state.filterTag, isNull, reason: 'the new light shows');
      await c.saved;
      expect(store.saves, 1);
      expect(store.ledger.receipts.single.id, r.id);
      expect(store.ledger.receipts.single.lightKind, r.lightKind);
    });

    test('the rare rule carries on after a restart', () async {
      final store = MemoryReceiptStore(
        const Ledger(cooldown: 3, lastRare: 'tent'),
      );
      var c = await ReceiptsCubit.open(store);
      for (var i = 0; i < 2; i++) {
        final r = c.add(_earned('Thing $i'));
        expect(lightKindById[r.lightKind]!.isRare, isFalse);
      }
      await c.saved;
      expect(store.ledger.cooldown, 1);
      expect(store.ledger.lastRare, 'tent');

      // Reopened: one more common light, then rares are allowed again.
      c = await ReceiptsCubit.open(store);
      expect(c.state.all, hasLength(2));
      final r = c.add(_earned('Thing 2'));
      expect(lightKindById[r.lightKind]!.isRare, isFalse);
      await c.saved;
      expect(store.ledger.cooldown, 0);
    });

    test('a rare light starts the cooldown, and it is saved', () async {
      // Rolls the largest number: the last kind allowed, a rare one.
      final store = MemoryReceiptStore();
      final c = ReceiptsCubit(store, const Ledger(), _Last());
      final r = c.add(_earned('Big one'));
      expect(lightKindById[r.lightKind]!.isRare, isTrue);
      await c.saved;
      expect(store.ledger.lastRare, r.lightKind);
      expect(store.ledger.cooldown, inInclusiveRange(5, 10));
    });

    test('tags: the most recent first, once each', () {
      final c = ReceiptsCubit(
        MemoryReceiptStore(),
        Ledger(
          receipts: [
            _r('a', DateTime(2026, 1, 1), tag: 'flat'),
            _r('b', DateTime(2026, 1, 2), tag: 'work'),
            _r('c', DateTime(2026, 1, 3)),
            _r('d', DateTime(2026, 1, 4), tag: 'Flat'),
          ],
        ),
      );
      expect(c.tags, ['Flat', 'work']);
    });
  });
}

/// Always the top of the range.
class _Last implements Random {
  @override
  int nextInt(int max) => max - 1;
  @override
  double nextDouble() => .999;
  @override
  bool nextBool() => true;
}
