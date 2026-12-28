import 'dart:math';

import '../scene/light_kinds.dart';
import '../trail/trail_layout.dart';

/// One finished thing (docs/tech.md). Every receipt has exactly one light;
/// its kind is picked once, when the receipt is made, and never changes.
class Receipt {
  const Receipt({
    required this.id,
    required this.finishedAt,
    required this.label,
    this.tag,
    this.note,
    required this.lengthMin,
    required this.lightKind,
  });

  final String id;

  /// When the note step was saved or skipped. Its local date is the day the
  /// receipt belongs to.
  final DateTime finishedAt;
  final String label;
  final String? tag;
  final String? note;

  /// The length of the session it was earned in.
  final int lengthMin;
  final String lightKind;

  /// The local day it belongs to, as a day number (days since 1970-01-01).
  /// Counted on calendar dates, so a short or long day (summer time) is still
  /// one day.
  int get day => dayOf(finishedAt);

  static int dayOf(DateTime t) {
    final l = t.toLocal();
    return DateTime.utc(l.year, l.month, l.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }

  /// What the trail needs of it. A kind this version does not know is drawn
  /// as the most common one, so a light never goes missing.
  TrailEntry get entry => TrailEntry(
    id: id,
    day: day,
    kindId: lightKindById.containsKey(lightKind)
        ? lightKind
        : lightKinds.first.id,
    tag: tag,
    label: label,
  );

  Receipt edited({required String label, String? tag, String? note}) => Receipt(
    id: id,
    finishedAt: finishedAt,
    label: label,
    tag: tag,
    note: note,
    lengthMin: lengthMin,
    lightKind: lightKind,
  );

  static final _random = Random.secure();

  /// A new random id: 24 hex digits.
  static String newId() => [
    for (var i = 0; i < 12; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  Map<String, Object?> toJson() => {
    'id': id,
    'finishedAt': finishedAt.toUtc().toIso8601String(),
    'label': label,
    'tag': tag,
    'note': note,
    'lengthMin': lengthMin,
    'lightKind': lightKind,
  };

  /// Null when [j] is not a whole receipt: one broken entry is left out, not
  /// the whole file.
  static Receipt? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], at = j['finishedAt'], label = j['label'];
    final kind = j['lightKind'];
    if (id is! String || id.isEmpty) return null;
    if (label is! String || label.trim().isEmpty) return null;
    if (kind is! String || kind.isEmpty) return null;
    final t = at is String ? DateTime.tryParse(at) : null;
    if (t == null) return null;
    final tag = j['tag'], note = j['note'], length = j['lengthMin'];
    return Receipt(
      id: id,
      finishedAt: t,
      label: label,
      tag: tag is String && tag.trim().isNotEmpty ? tag : null,
      note: note is String && note.trim().isNotEmpty ? note : null,
      lengthMin: length is int ? length : 0,
      lightKind: kind,
    );
  }
}

/// Everything the receipts file holds: the receipts, oldest first, and the
/// rare-light rule's state, saved together so they never disagree.
class Ledger {
  const Ledger({this.receipts = const [], this.cooldown = 0, this.lastRare});

  final List<Receipt> receipts;

  /// How many more lights must be common or uncommon (docs/main/main-trail.md).
  final int cooldown;
  final String? lastRare;

  static const version = 1;

  Map<String, Object?> toJson() => {
    'version': version,
    'rare': {'cooldown': cooldown, 'last': lastRare},
    'receipts': [for (final r in receipts) r.toJson()],
  };

  /// Throws [FormatException] when [j] is not a receipts file at all.
  static Ledger fromJson(Object? j) {
    if (j is! Map || j['receipts'] is! List) {
      throw const FormatException('not a receipts file');
    }
    final receipts = [
      for (final r in j['receipts'] as List) ?Receipt.fromJson(r),
    ]..sort(byFinished);
    final rare = j['rare'];
    final cooldown = rare is Map ? rare['cooldown'] : null;
    final last = rare is Map ? rare['last'] : null;
    return Ledger(
      receipts: receipts,
      cooldown: cooldown is int ? cooldown.clamp(0, 10) : 0,
      lastRare: last is String ? last : null,
    );
  }

  /// Oldest first; the id breaks a tie, so the order never wobbles.
  static int byFinished(Receipt a, Receipt b) {
    final c = a.finishedAt.compareTo(b.finishedAt);
    return c != 0 ? c : a.id.compareTo(b.id);
  }
}
