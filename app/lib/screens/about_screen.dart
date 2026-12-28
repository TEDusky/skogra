import 'package:flutter/material.dart';

import '../scene/palette.dart';
import '../ui/kit.dart';
import '../ui/side_page.dart';
import '../version.dart';

/// What this is, what it is not, why it exists, and the version
/// (docs/screens/about.md). Text only. *(prototype text)*
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const parts = [
    (
      'WHAT IT IS',
      'A focus timer. Finish something, and a light comes on in the woods.',
    ),
    (
      'WHAT IT IS NOT',
      'Not a to-do list, not project management. Your work lives where it '
          'already lives. This only keeps the lights.',
    ),
    (
      'WHY',
      'To reward finishing, not sitting. Time is easy to count; what got '
          'done is what lasts. Each thing you finish stays lit.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SidePage(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          36,
          12,
          36,
          MediaQuery.paddingOf(context).bottom + 40,
        ),
        children: [
          const Center(child: LightDot(size: 8)),
          const SizedBox(height: 22),
          Text(
            'Skogsra',
            textAlign: TextAlign.center,
            style: Kit.heading.copyWith(fontSize: 30, letterSpacing: .6),
          ),
          for (final (title, text) in parts) ...[
            const SizedBox(height: 40),
            Text(title, textAlign: TextAlign.center, style: Kit.caps),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: Kit.font,
                fontSize: 17,
                height: 1.5,
                color: Pal.ui,
              ),
            ),
          ],
          const SizedBox(height: 56),
          Text(
            'VERSION $appVersion ($appBuild)',
            textAlign: TextAlign.center,
            style: Kit.caps.copyWith(color: Pal.uiDim.withValues(alpha: .6)),
          ),
        ],
      ),
    );
  }
}
