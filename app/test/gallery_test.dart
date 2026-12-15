// Renders every light kind in the scene into one grid: build/shots/gallery.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/light_kinds.dart';
import 'package:skogsra/scene/skogsra_game.dart';
import 'package:skogsra/trail/trail_layout.dart';

void main() {
  testWidgets('gallery', (tester) async {
    const w = 390.0, h = 844.0;
    // Crop of the trail view around the path, per cell.
    const crop = ui.Rect.fromLTWH(40, 400, 310, 300);
    const cols = 4;
    final rows = (lightKinds.length / cols).ceil();
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder();
      final out = ui.Canvas(rec);
      for (var i = 0; i < lightKinds.length; i++) {
        final k = lightKinds[i];
        final g = SkogsraGame(
          entries: [TrailEntry(id: 'g$i', day: 0, kindId: k.id)],
        );
        await g.onLoad();
        g.onGameResize(Vector2(w, h));
        g.camY = g.camYTarget = 1;
        for (var s = 0; s < 60; s++) {
          g.update(1 / 60);
        }
        // Centre the light in the crop.
        g.camX = g.xs.first - crop.center.dx;
        final r = ui.PictureRecorder();
        g.render(ui.Canvas(r));
        final img = await r.endRecording().toImage(w.toInt(), h.toInt());
        final dst = ui.Rect.fromLTWH(
          (i % cols) * crop.width,
          (i ~/ cols) * crop.height,
          crop.width,
          crop.height,
        );
        out.drawImageRect(
          img,
          crop,
          dst,
          ui.Paint()..filterQuality = ui.FilterQuality.medium,
        );
      }
      final img = await rec.endRecording().toImage(
        (crop.width * cols).toInt(),
        (crop.height * rows).toInt(),
      );
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/gallery.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
