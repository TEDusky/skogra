// The forest along the trail, four screens side by side, for judging tree
// spacing and variety: build/shots/strip.png. Zoom from ZOOM (default .8).
// Run: flutter test test/strip_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/skogsra_game.dart';
import 'package:skogsra/trail/demo.dart';

void main() {
  testWidgets('forest strip', (tester) async {
    const w = 390.0, h = 844.0, frames = 4, cols = 4;
    await tester.runAsync(() async {
      final g = SkogsraGame(entries: Demo.make(12).entries);
      await g.onLoad();
      g.onGameResize(Vector2(w, h));
      g.camY = g.camYTarget = 1;
      g.zoom = double.parse(Platform.environment["ZOOM"] ?? ".8");
      for (var s = 0; s < 30; s++) {
        g.update(1 / 60);
      }
      final rec = ui.PictureRecorder();
      final out = ui.Canvas(rec);
      for (var i = 0; i < frames; i++) {
        g.camX = i * w * 1.3;
        final r = ui.PictureRecorder();
        g.render(ui.Canvas(r));
        final img = await r.endRecording().toImage(w.toInt(), h.toInt());
        out.drawImage(
          img,
          ui.Offset((i % cols) * w, (i ~/ cols) * h),
          ui.Paint(),
        );
      }
      final img = await rec.endRecording().toImage(
        (w * cols).toInt(),
        (h * (frames / cols).ceil()).toInt(),
      );
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/strip.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
