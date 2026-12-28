import 'dart:math';

import 'package:flutter/material.dart';

import '../scene/light_kinds.dart';
import '../scene/palette.dart';
import '../scene/skogsra_game.dart';
import '../trail/demo.dart';
import '../trail/trail_layout.dart';

/// Dev only: shows fake trails in place of the receipts (never touching
/// them), lights one more on a fake trail, jumps between lights, filters by
/// tag, and shows the frame rate.
class DevPanel extends StatefulWidget {
  const DevPanel({
    super.key,
    required this.game,
    required this.demo,
    required this.onDemo,
    required this.onFilter,
    this.onNight,
  });

  final SkogsraGame game;

  /// The fake trail shown; null: the receipts.
  final Demo? demo;
  final ValueChanged<Demo?> onDemo;
  final ValueChanged<String?> onFilter;

  /// On to the next night (as a tap on the moon).
  final VoidCallback? onNight;

  @override
  State<DevPanel> createState() => _DevPanelState();
}

class _DevPanelState extends State<DevPanel> {
  SkogsraGame get game => widget.game;

  /// The kind of the next fake light (null = picked as in the app).
  String? nextKind;
  bool open = false;

  /// One more light on the fake trail, without a session.
  void _placeOne(Demo demo) {
    if (game.locked) return;
    final r = Random();
    var day = game.entries.isEmpty ? Demo.today() : game.entries.last.day;
    if (r.nextDouble() < .4) {
      day += 1 + (r.nextDouble() < .2 ? r.nextInt(6) : 0);
    }
    final tag = Demo.tags[r.nextInt(Demo.tags.length)];
    game.place(
      TrailEntry(
        id: 'n${DateTime.now().microsecondsSinceEpoch}',
        day: day,
        kindId: nextKind ?? demo.picker.pick().id,
        tag: tag,
        label: Demo.label(r, tag),
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!open) return _chip('dev', () => setState(() => open = true));
    final demo = widget.demo;
    final tags = <String?>[
      null,
      ...{for (final e in game.entries) ?e.tag},
    ];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xAA06101A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
              _chip('mine', () => widget.onDemo(null), on: demo == null),
              for (final n in const [10, 50, 300])
                _chip('$n', () => widget.onDemo(Demo.make(n))),
              _chip('each kind', () => widget.onDemo(Demo.eachKind())),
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
          Wrap(
            spacing: 4,
            children: [
              _chip(
                'roam',
                () => setState(() => game.roam = !game.roam),
                on: game.roam,
              ),
              _chip('◀ hill', () => setState(() => game.jumpLandmark(-1))),
              _chip('hill ▶', () => setState(() => game.jumpLandmark(1))),
            ],
          ),
          if (widget.onNight case final onNight?) ...[
            const SizedBox(height: 4),
            _chip('night: ${game.night.name} ▶', onNight),
          ],
          if (demo != null) ...[
            const SizedBox(height: 4),
            _chip('light the next one', () => _placeOne(demo)),
            const SizedBox(height: 4),
            _chip('next: ${nextKind ?? 'random'}', () {
              final ids = [null, for (final k in lightKinds) k.id];
              final i = ids.indexOf(nextKind);
              setState(() => nextKind = ids[(i + 1) % ids.length]);
            }),
          ],
          if (tags.length > 1) ...[
            const SizedBox(height: 4),
            _chip('filter: ${game.filterTag ?? 'all'}', () {
              final i = tags.indexOf(game.filterTag);
              widget.onFilter(tags[(i + 1) % tags.length]);
              setState(() {});
            }),
          ],
        ],
      ),
    );
  }

  Widget _chip(String label, VoidCallback onTap, {bool on = false}) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: on ? const Color(0x33B4C3CF) : null,
            border: Border.all(color: const Color(0x55B4C3CF)),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: Pal.ui),
          ),
        ),
      );
}
