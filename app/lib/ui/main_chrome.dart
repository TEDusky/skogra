import 'package:flutter/material.dart';

import '../scene/skogsra_game.dart';
import 'kit.dart';

/// The few controls over the scene (docs/screens/main.md), only while idle
/// and no light is being placed: **?** on the timer view; the tag filter and
/// the list on the trail view. They fade in once the view has arrived.
class MainChrome extends StatelessWidget {
  const MainChrome({
    super.key,
    required this.game,
    required this.idle,
    required this.tags,
    required this.filter,
    required this.onFilter,
    required this.onAbout,
    required this.onList,
  });

  final SkogsraGame game;
  final bool idle;

  /// The tags on the receipts; none: no filter.
  final List<String> tags;
  final String? filter;
  final ValueChanged<String?> onFilter;
  final VoidCallback onAbout;
  final VoidCallback onList;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([game.viewY, game.placingNow]),
      builder: (context, _) {
        final y = game.viewY.value;
        final free = idle && !game.placingNow.value;
        final onTimer = free && y < .08;
        final onTrail = free && y > .92;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 0),
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: _Shown(
                    onTimer,
                    child: RoundIcon(
                      painter: const QuestionMark(),
                      label: 'About',
                      onTap: onAbout,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.topRight,
                  child: _Shown(
                    onTrail,
                    child: RoundIcon(
                      painter: const ListMark(),
                      label: 'List',
                      onTap: onList,
                    ),
                  ),
                ),
                if (tags.isNotEmpty)
                  Positioned(
                    top: 5,
                    left: 0,
                    right: 60,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: _Shown(
                        onTrail,
                        child: TagFilter(
                          compact: true,
                          tags: tags,
                          selected: filter,
                          onChanged: onFilter,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Fades in and out; gone, it cannot be tapped.
class _Shown extends StatelessWidget {
  const _Shown(this.on, {required this.child});
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !on,
    child: AnimatedOpacity(
      opacity: on ? 1 : 0,
      duration: Duration(milliseconds: on ? 320 : 160),
      curve: Curves.easeOut,
      child: child,
    ),
  );
}
