// The wanderer's poses on a light ground so the silhouette reads, one row
// each: standing (moments apart), walking, the light run of a normal walk to
// the next light, the run over a long gap, turning round (right to left
// through the front), and holding the lantern up: build/shots/wanderer.png.
// Run: flutter test test/wanderer_test.dart
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/wanderer_art.dart';

/// One cell: (phase, go, t, speed, yaw, raise).
typedef _Cell = (double, double, double, double, double, double);

void main() {
  testWidgets('wanderer poses', (tester) async {
    const n = 8, cell = 150.0, k = 2.6;
    // Speeds in the wanderer's units a second (it is ~47 tall).
    final rows = <List<_Cell>>[
      [
        for (var i = 0; i < n; i++)
          (0.0, 0.0, 6.5 + i * 1.3, 0.0, i == n - 1 ? -1.0 : 1.0, 0.0),
      ],
      for (final speed in [22.0, 69.0, 190.0])
        [
          for (var i = 0; i < n; i++)
            (i / n * 2 * pi, 1.0, 1.0, speed, 1.0, 0.0),
        ],
      [
        for (var i = 0; i < n; i++)
          (0.0, 0.0, 1.0, 0.0, sin((1 - 2 * i / (n - 1)) * pi / 2), 0.0),
      ],
      [
        for (var i = 0; i < n; i++)
          (0.0, 0.0, 1.0, 0.0, i < n ~/ 2 ? 1.0 : -1.0, (i % 4) / 3),
      ],
    ];
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      c.drawRect(
        ui.Rect.fromLTWH(0, 0, cell * n, cell * rows.length),
        ui.Paint()..color = const ui.Color(0xFF8C88A0),
      );
      for (var row = 0; row < rows.length; row++) {
        final ground = cell * (row + .9);
        c.drawLine(
          ui.Offset(0, ground),
          ui.Offset(cell * n, ground),
          ui.Paint()..color = const ui.Color(0x33000000),
        );
        for (var i = 0; i < n; i++) {
          final (phase, go, t, speed, yaw, raise) = rows[row][i];
          c.save();
          c.translate(cell * i + cell * .5, ground);
          c.scale(k);
          for (final halo in [false, true]) {
            WandererArt.draw(
              c,
              phase,
              go,
              t,
              speed: speed,
              yaw: yaw,
              raise: raise,
              halo: halo,
            );
          }
          c.restore();
        }
      }
      final img = await rec.endRecording().toImage(
        (cell * n).toInt(),
        (cell * rows.length).toInt(),
      );
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final out = Platform.environment['OUT'] ?? 'build/shots/wanderer.png';
      File(out)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
