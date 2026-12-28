import 'package:flutter/material.dart';

import '../scene/palette.dart';
import 'kit.dart';

/// List, Detail and About are side trips from the woods: the night comes
/// down over the scene as the page fades in, and lifts again on
/// the way back.
Route<T> sideRoute<T>(Widget page) => PageRouteBuilder<T>(
  opaque: false,
  transitionDuration: const Duration(milliseconds: 320),
  reverseTransitionDuration: const Duration(milliseconds: 240),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, a, _, child) {
    final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: c,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, .025),
          end: Offset.zero,
        ).animate(c),
        child: child,
      ),
    );
  },
);

/// The page itself: the night sky, back top left, and
/// [child] under it.
class SidePage extends StatelessWidget {
  const SidePage({super.key, required this.child, this.title, this.onBack});

  final Widget child;

  /// Small capitals across from back, if anything.
  final String? title;

  /// Back; by default the page closes.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Pal.skyIdle[0], Pal.deep],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (title != null) Text(title!, style: Kit.caps),
                    Positioned(
                      left: 4,
                      child: BackMark(
                        onTap: onBack ?? () => Navigator.of(context).maybePop(),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks before something that cannot be undone. True: go ahead.
Future<bool> confirm(
  BuildContext context, {
  required String question,
  required String yes,
  required String no,
}) async {
  final r = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: no,
    barrierColor: Pal.deep.withValues(alpha: .96),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) => Center(
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(question, style: Kit.heading, textAlign: TextAlign.center),
              const SizedBox(height: 28),
              PillButton(
                yes,
                primary: true,
                onTap: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: 4),
              QuietButton(no, onTap: () => Navigator.of(context).pop(false)),
            ],
          ),
        ),
      ),
    ),
    transitionBuilder: (_, a, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
      child: child,
    ),
  );
  return r ?? false;
}
