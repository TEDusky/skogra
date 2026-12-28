import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../session/session.dart';
import '../trail/light_picker.dart';
import '../trail/trail_layout.dart';
import 'receipt.dart';
import 'receipt_store.dart';

/// The receipts, oldest first, and the tag filter shared by the trail and
/// List (docs/main/main-trail.md). The filter is not kept: All after a
/// restart.
class ReceiptsState {
  const ReceiptsState({this.all = const [], this.filterTag});

  final List<Receipt> all;
  final String? filterTag;
}

/// Receipts and the tag filter (docs/tech.md). Every change is saved as it
/// happens.
class ReceiptsCubit extends Cubit<ReceiptsState> {
  ReceiptsCubit(this._store, [Ledger ledger = const Ledger(), Random? random])
    : _picker = LightPicker(
        random: random,
        cooldown: ledger.cooldown,
        lastRare: ledger.lastRare,
      ),
      super(ReceiptsState(all: List.unmodifiable(ledger.receipts)));

  static Future<ReceiptsCubit> open(ReceiptStore store) async =>
      ReceiptsCubit(store, await store.load());

  final ReceiptStore _store;
  final LightPicker _picker;
  Future<void> _saving = Future.value();

  /// Done when everything so far is on disk.
  Future<void> get saved => _saving;

  /// An earned session becomes a receipt. Its light is picked now, by the
  /// rare rules, and stays. The tag filter clears, so the new light shows.
  Receipt add(Earned e) {
    final r = Receipt(
      id: Receipt.newId(),
      finishedAt: e.finishedAt,
      label: e.label,
      tag: e.tag,
      note: e.note,
      lengthMin: e.minutes,
      lightKind: _picker.pick().id,
    );
    emit(ReceiptsState(all: List.unmodifiable([...state.all, r])));
    _save();
    return r;
  }

  void filter(String? tag) {
    if (tag == state.filterTag) return;
    emit(ReceiptsState(all: state.all, filterTag: tag));
  }

  Receipt? byId(String id) {
    for (final r in state.all) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Label, tag and note changed. The date and the light do not. An empty
  /// label is not taken: a receipt always says what got finished.
  void edit(String id, {required String label, String? tag, String? note}) {
    final l = label.trim();
    final old = byId(id);
    if (l.isEmpty || old == null) return;
    final r = old.edited(label: l, tag: _text(tag), note: _text(note));
    if (r.label == old.label && r.tag == old.tag && r.note == old.note) return;
    _set([for (final o in state.all) o.id == id ? r : o]);
  }

  /// The receipt and its light are gone. The rare rule is not wound back.
  void delete(String id) {
    if (byId(id) == null) return;
    _set([
      for (final o in state.all)
        if (o.id != id) o,
    ]);
  }

  void _set(List<Receipt> all) {
    // A filter on a tag no receipt has any more would show nothing: All.
    final f = state.filterTag;
    final keep = f != null && all.any((r) => tagMatches(r.tag, f));
    emit(
      ReceiptsState(all: List.unmodifiable(all), filterTag: keep ? f : null),
    );
    _save();
  }

  static String? _text(String? s) {
    final t = s?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  /// The tags on the receipts, the most recently used first, once each
  /// whatever their case.
  List<String> get tags {
    final out = <String>[];
    for (final r in state.all.reversed) {
      final t = r.tag;
      if (t == null || out.any((o) => o.toLowerCase() == t.toLowerCase())) {
        continue;
      }
      out.add(t);
    }
    return out;
  }

  void _save() {
    final ledger = Ledger(
      receipts: state.all,
      cooldown: _picker.cooldown,
      lastRare: _picker.lastRare,
    );
    _saving = _store
        .save(ledger)
        .catchError((Object e) => debugPrint('receipts not saved: $e'));
  }
}
