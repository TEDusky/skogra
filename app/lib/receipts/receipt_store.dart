import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'receipt.dart';

/// Where the receipts are kept.
abstract class ReceiptStore {
  Future<Ledger> load();
  Future<void> save(Ledger ledger);
}

/// For tests, and for a screen built without storage: kept in memory, but
/// through JSON, so it keeps only what the file would.
class MemoryReceiptStore implements ReceiptStore {
  MemoryReceiptStore([Ledger ledger = const Ledger()])
    : _json = jsonEncode(ledger.toJson());

  String _json;
  int saves = 0;

  Ledger get ledger => Ledger.fromJson(jsonDecode(_json));

  @override
  Future<Ledger> load() async => ledger;

  @override
  Future<void> save(Ledger ledger) async {
    _json = jsonEncode(ledger.toJson());
    saves++;
  }
}

/// One JSON file in the app's documents folder (docs/tech.md). Hundreds of
/// receipts are still a small file.
///
/// Written whole to a side file, then renamed over the old one: a write cut
/// short (the app killed, the battery gone) leaves the old file as it was.
class FileReceiptStore implements ReceiptStore {
  FileReceiptStore(this.file);

  final File file;

  static Future<FileReceiptStore> open() async {
    final dir = await getApplicationDocumentsDirectory();
    return FileReceiptStore(File('${dir.path}/receipts.json'));
  }

  File get _side => File('${file.path}.tmp');

  /// Saves one after another, never two at once into the side file.
  Future<void> _last = Future.value();

  @override
  Future<Ledger> load() async {
    if (!await file.exists()) return const Ledger();
    try {
      return Ledger.fromJson(jsonDecode(await file.readAsString()));
    } on FormatException {
      // Not readable: set aside, never written over, and the trail starts
      // empty. The file is still there to be looked at.
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final base = file.path.replaceFirst(RegExp(r'\.json$'), '');
      await file.rename('$base.unreadable-$stamp.json');
      return const Ledger();
    }
  }

  @override
  Future<void> save(Ledger ledger) {
    final text = jsonEncode(ledger.toJson());
    // A save that failed does not stop the ones after it.
    final next = _last.then((_) => _write(text), onError: (_) => _write(text));
    _last = next;
    return next;
  }

  Future<void> _write(String text) async {
    await _side.writeAsString(text, flush: true);
    await _side.rename(file.path);
  }
}
