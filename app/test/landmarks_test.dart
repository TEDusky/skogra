// The moon and what stands on the hills, in build/shots/hill-*.png. Finds
// mountains with something built on them and puts each in the middle.
// Run: flutter test test/landmarks_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:skogsra/scene/landmark_art.dart';
import 'package:skogsra/scene/woods.dart';

import 'render_shots_test.dart' show make, shot, step, w;

void main() {
  test('now and then, never two side by side', () {
    final geo = WoodsGeometry(w: 390, h: 844);
    final near = woodsLayers.firstWhere((l) => l.name == 'near mountains');
    final far = woodsLayers.firstWhere((l) => l.name == 'far mountains');
    final ms = geo.mountains(near, 0, 390 * 60)
      ..sort((a, b) => a.x0.compareTo(b.x0));
    final built = ms.where((m) => m.site != null).length;
    expect(built / ms.length, inInclusiveRange(.08, .3));
    expect(
      geo.mountains(far, 0, 390 * 60).where((m) => m.site != null),
      isEmpty,
    );
  });

  test('dev: roam from one hill to the next and back', () async {
    final g = await make(10);
    g.camY = g.camYTarget = 1;
    step(g, 1);
    final near = woodsLayers.firstWhere((l) => l.name == 'near mountains');
    double mid() => w * .5 + g.camX * near.px;
    // The site whose middle is in the middle of the screen.
    LandmarkKind? centred() {
      for (final m in g.geo.mountains(near, mid() - 1, mid() + 1)) {
        final s = m.site;
        if (s != null && (s.body.getBounds().center.dx - mid()).abs() < 1) {
          return s.kind;
        }
      }
      return null;
    }

    final at = <double>[];
    for (var i = 0; i < 4; i++) {
      g.jumpLandmark(1);
      step(g, 6);
      expect(g.roam, isTrue);
      expect(centred(), isNotNull);
      at.add(mid());
    }
    expect(at, orderedEquals([...at]..sort()));
    expect(at.toSet(), hasLength(4));
    g.jumpLandmark(-1);
    step(g, 6);
    expect(mid(), closeTo(at[2], 1));

    // Roaming off: back within the trail.
    final far = g.camX;
    g.roam = false;
    step(g, 6);
    expect(g.camX, lessThan(far));
  });

  testWidgets('hill shots', (tester) async {
    final g = await make(300);
    g.camY = g.camYTarget = 1;
    step(g, 1);
    await shot(tester, 'hill-0-moon', g);

    final near = woodsLayers.firstWhere((l) => l.name == 'near mountains');
    // Within the trail: the camera goes no further than its end.
    final end = g.camX * near.px;
    final seen = <LandmarkKind>{};
    for (var x = 0.0; x < end && seen.length < 4; x += 390 * .5) {
      for (final m in g.geo.mountains(near, x, x + 390 * .5)) {
        final site = m.site;
        if (site == null || !seen.add(site.kind)) continue;
        final mid = site.body.getBounds().center.dx;
        // Layer x = screen x + camera x × parallax: in the middle.
        g.camX = (mid - w * .5) / near.px;
        step(g, 1 / 60);
        await shot(tester, 'hill-${seen.length}-${site.kind.name}', g);
        g.zoom = .4;
        step(g, 1 / 60);
        await shot(tester, 'hill-${seen.length}-${site.kind.name}-far', g);
        g.zoom = .8;
      }
    }
    expect(seen, hasLength(4));
  });
}
