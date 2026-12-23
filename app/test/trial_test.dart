// Full trail view for single light kinds, for judging new art in context:
// build/shots/trial-<kind>.png. Run: flutter test test/trial_test.dart
// (zoom from ZOOM, default .8)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/skogsra_game.dart';
import 'package:skogsra/trail/trail_layout.dart';

const kinds = [
  'lantern',
  'candle',
  'hanging',
  'tent',
  'cairn',
  'campfire',
  'ice',
  'jar',
];

void main() {
  testWidgets('trial shots', (tester) async {
    const w = 390.0, h = 844.0, dpr = 2.0;
    await tester.runAsync(() async {
      for (final k in kinds) {
        final g = SkogsraGame(
          entries: [
            const TrailEntry(id: 'a', day: 0, kindId: 'candle'),
            TrailEntry(id: 'trial-$k', day: 0, kindId: k),
          ],
        );
        await g.onLoad();
        g.onGameResize(Vector2(w, h));
        g.camY = g.camYTarget = 1;
        g.zoom = double.parse(Platform.environment['ZOOM'] ?? '.8');
        for (var s = 0; s < 90; s++) {
          g.update(1 / 60);
        }
        g.camX = g.xs.last - w * .5;
        final rec = ui.PictureRecorder();
        final c = ui.Canvas(rec)..scale(dpr);
        g.render(c);
        final img = await rec.endRecording().toImage(
          (w * dpr).round(),
          (h * dpr).round(),
        );
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/trial-$k.png')
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      }
    });
  });
}
