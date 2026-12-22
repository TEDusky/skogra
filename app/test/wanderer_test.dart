// The wanderer's walk cycle, eight phases side by side on a light ground so
// the silhouette reads: build/shots/wanderer.png.
// Run: flutter test test/wanderer_test.dart
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/wanderer_art.dart';

void main() {
  testWidgets('wanderer walk cycle', (tester) async {
    const n = 8, cell = 180.0, k = 3.0;
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      c.drawRect(
        const ui.Rect.fromLTWH(0, 0, cell * n, cell * 1.2),
        ui.Paint()..color = const ui.Color(0xFF8C88A0),
      );
      for (var i = 0; i < n; i++) {
        c.save();
        c.translate(cell * i + cell * .45, cell * 1.05);
        c.scale(k);
        WandererArt.draw(c, i / n * 2 * pi, true, 1);
        WandererArt.draw(c, i / n * 2 * pi, true, 1, halo: true);
        c.restore();
      }
      final img = await rec.endRecording().toImage(
        (cell * n).toInt(),
        (cell * 1.2).toInt(),
      );
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/wanderer.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
