// The spruce silhouettes parsed from SVG: each as drawn and mirrored, then
// all of them overlapping in one path (no holes where they overlap):
// build/shots/spruce.png.
// Run: flutter test test/spruce_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/spruce_shapes.dart';
import 'package:skogsra/scene/svg_path.dart';

void main() {
  testWidgets('spruce shapes', (tester) async {
    const cell = 300.0, W = cell * 5, H = cell * 1.4;
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      c.drawRect(
        const ui.Rect.fromLTWH(0, 0, W, H),
        ui.Paint()..color = const ui.Color(0xFF8C88A0),
      );
      final all = ui.Path();
      var i = 0;
      for (final d in spruceSvgPaths) {
        final cs = parseSvgContours(d);
        final cw = [
          for (final k in cs) contourArea(k) > 0 ? k : k.reversed.toList(),
        ];
        final pts = cw.expand((k) => k);
        final top = pts.map((o) => o.dy).reduce((a, b) => a < b ? a : b);
        final bot = pts.map((o) => o.dy).reduce((a, b) => a > b ? a : b);
        final s = cell * 1.3 / (bot - top);
        for (final mirror in [false, true]) {
          final cx = cell * i + cell * .5, mid = pts.first.dx;
          final p = contoursToPath(
            mirror ? [for (final k in cw) k.reversed.toList()] : cw,
            (o) => ui.Offset(
              cx + (mirror ? -1 : 1) * (o.dx - mid) * s,
              cell * .05 + (o.dy - top) * s,
            ),
          );
          c.drawPath(p, ui.Paint()..color = const ui.Color(0xFF101418));
          all.addPath(p, ui.Offset(cell * (4 - i) * .3 + cell * 3.2 - cx, 0));
          i++;
        }
      }
      c.drawPath(all, ui.Paint()..color = const ui.Color(0xFF101418));
      final img = await rec.endRecording().toImage(W.toInt(), H.toInt());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/spruce.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
