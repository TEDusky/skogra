import 'dart:math';

import 'package:flutter/material.dart';

import '../scene/light_kinds.dart';
import '../scene/palette.dart';
import '../scene/skogsra_game.dart';
import '../trail/demo.dart';
import '../trail/trail_layout.dart';

/// Dev only, until receipts are stored (slice 3): sets how many fake lights
/// there are, lights one without a session, jumps between lights, filters
/// by tag, and shows the frame rate.
class DevPanel extends StatefulWidget {
  const DevPanel({
    super.key,
    required this.game,
    required this.pick,
    required this.onTrail,
  });

  final SkogsraGame game;

  /// The kind of the next light, picked as in the app.
  final String Function() pick;

  /// A new fake trail: its picker picks from now on.
  final ValueChanged<Demo> onTrail;

  @override
  State<DevPanel> createState() => _DevPanelState();
}

class _DevPanelState extends State<DevPanel> {
  SkogsraGame get game => widget.game;

  /// The kind of the next light (null = picked as in the app).
  String? nextKind;
  bool open = true;

  void _placeOne() {
    if (game.locked) return;
    final r = Random();
    var day = game.entries.isEmpty ? 0 : game.entries.last.day;
    if (r.nextDouble() < .4) {
      day += 1 + (r.nextDouble() < .2 ? r.nextInt(6) : 0);
    }
    final tag = Demo.tags[r.nextInt(Demo.tags.length)];
    game.place(
      TrailEntry(
        id: 'n${DateTime.now().microsecondsSinceEpoch}',
        day: day,
        kindId: nextKind ?? widget.pick(),
        tag: tag,
        label: Demo.label(r, tag),
      ),
    );
    setState(() {});
  }

  void _setCount(int n) {
    final demo = Demo.make(n);
    widget.onTrail(demo);
    game.setEntries(demo.entries);
    setState(() {});
  }

  /// A short trail with one light of each kind, in the order of the light
  /// set, a day apart.
  void _showKinds() {
    final r = Random(3);
    final out = <TrailEntry>[];
    for (var i = 0; i < lightKinds.length; i++) {
      final tag = Demo.tags[i % Demo.tags.length];
      out.add(
        TrailEntry(
          id: 'kind-$i',
          day: i,
          kindId: lightKinds[i].id,
          tag: tag,
          label: Demo.label(r, tag),
        ),
      );
    }
    game.setEntries(out);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!open) return _chip('dev', () => setState(() => open = true));
    final tags = [null, ...Demo.tags];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xAA06101A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<double>(
                valueListenable: game.fps,
                builder: (_, f, _) => Text(
                  '${f.toStringAsFixed(0)} fps  ',
                  style: const TextStyle(fontSize: 12, color: Pal.uiDim),
                ),
              ),
              _chip('hide', () => setState(() => open = false)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            children: [
              for (final n in const [0, 10, 50, 300])
                _chip('$n', () => _setCount(n)),
              _chip('each kind', _showKinds),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            children: [
              _chip('◀', () => game.jumpLight(-1)),
              _chip('▶', () => game.jumpLight(1)),
              _chip('rare ▶', game.jumpRare),
            ],
          ),
          const SizedBox(height: 4),
          _chip('light the next one', _placeOne),
          const SizedBox(height: 4),
          _chip('next: ${nextKind ?? 'random'}', () {
            final ids = [null, for (final k in lightKinds) k.id];
            final i = ids.indexOf(nextKind);
            setState(() => nextKind = ids[(i + 1) % ids.length]);
          }),
          const SizedBox(height: 4),
          _chip('filter: ${game.filterTag ?? 'all'}', () {
            final i = tags.indexOf(game.filterTag);
            setState(() => game.filterTag = tags[(i + 1) % tags.length]);
          }),
        ],
      ),
    );
  }

  Widget _chip(String label, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0x55B4C3CF)),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(label, style: const TextStyle(fontSize: 12, color: Pal.ui)),
    ),
  );
}
