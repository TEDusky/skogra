// Every light kind on one trail, side by side, each centred in its own
// frame and cropped to the band round the path: build/shots/lights.png.
// Zoom from ZOOM (default .8). Run: flutter test test/lights_strip_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/light_kinds.dart';
import 'package:skogsra/scene/skogsra_game.dart';
import 'package:skogsra/trail/trail_layout.dart';

void main() {
  testWidgets('lights strip', (tester) async {
    const w = 390.0, h = 844.0, dpr = 2.0;
    // The band of each frame round the path, in dp.
    const crop = ui.Rect.fromLTWH(0, 420, w, 340);
    await tester.runAsync(() async {
      final g = SkogsraGame(
        entries: [
          for (var i = 0; i < lightKinds.length; i++)
            TrailEntry(id: 'strip-$i', day: i, kindId: lightKinds[i].id),
        ],
      );
      await g.onLoad();
      g.onGameResize(Vector2(w, h));
      g.camY = g.camYTarget = 1;
      g.zoom = double.parse(Platform.environment['ZOOM'] ?? '.8');
      for (var s = 0; s < 90; s++) {
        g.update(1 / 60);
      }
      final rec = ui.PictureRecorder();
      final out = ui.Canvas(rec);
      for (var i = 0; i < lightKinds.length; i++) {
        g.camX = g.xs[i] - w * .5;
        final r = ui.PictureRecorder();
        g.render(ui.Canvas(r)..scale(dpr));
        final img = await r.endRecording().toImage(
          (w * dpr).toInt(),
          (h * dpr).toInt(),
        );
        out.drawImageRect(
          img,
          ui.Rect.fromLTWH(
            crop.left * dpr,
            crop.top * dpr,
            crop.width * dpr,
            crop.height * dpr,
          ),
          ui.Rect.fromLTWH(
            i * crop.width * dpr,
            0,
            crop.width * dpr,
            crop.height * dpr,
          ),
          ui.Paint(),
        );
      }
      final img = await rec.endRecording().toImage(
        (crop.width * dpr * lightKinds.length).toInt(),
        (crop.height * dpr).toInt(),
      );
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/lights.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
