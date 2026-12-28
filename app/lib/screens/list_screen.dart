import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../receipts/receipt.dart';
import '../receipts/receipts_cubit.dart';
import '../scene/palette.dart';
import '../trail/trail_layout.dart';
import '../ui/dates.dart';
import '../ui/kit.dart';
import '../ui/side_page.dart';
import 'detail_screen.dart';

/// The receipts as text, newest first, grouped by day: the same work as the
/// trail, written down instead of lit up (docs/screens/list.md).
class ListScreen extends StatelessWidget {
  const ListScreen({
    super.key,
    required this.tags,
    required this.onShowOnTrail,
    this.now,
  });

  /// The tags to pick from in Detail.
  final List<String> Function() tags;
  final ValueChanged<String> onShowOnTrail;

  /// For tests: what "today" is.
  final DateTime Function()? now;

  void _open(BuildContext context, Receipt r) {
    Navigator.of(context).push(
      sideRoute(
        BlocProvider.value(
          value: context.read<ReceiptsCubit>(),
          child: DetailScreen(
            id: r.id,
            tags: tags(),
            onShowOnTrail: onShowOnTrail,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReceiptsCubit, ReceiptsState>(
      builder: (context, s) {
        final cubit = context.read<ReceiptsCubit>();
        final shown = [
          for (final r in s.all.reversed)
            if (tagMatches(r.tag, s.filterTag)) r,
        ];
        final tags = cubit.tags;
        return SidePage(
          title: s.all.isEmpty
              ? null
              : '${shown.length} ${shown.length == 1 ? 'LIGHT' : 'LIGHTS'}',
          child: s.all.isEmpty
              ? const _Empty()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (tags.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                        child: TagFilter(
                          tags: tags,
                          selected: s.filterTag,
                          onChanged: cubit.filter,
                        ),
                      ),
                    Expanded(
                      child: _Days(
                        shown,
                        now: (now ?? DateTime.now)(),
                        onTap: (r) => _open(context, r),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(40, 0, 40, 80),
    child: Center(
      child: Text(
        'Nothing finished yet.\nThe woods are dark.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: Kit.font,
          fontSize: 17,
          height: 1.5,
          color: Pal.uiDim,
        ),
      ),
    ),
  );
}

/// The receipts under a heading for each day.
class _Days extends StatelessWidget {
  const _Days(this.receipts, {required this.now, required this.onTap});

  final List<Receipt> receipts;
  final DateTime now;
  final ValueChanged<Receipt> onTap;

  @override
  Widget build(BuildContext context) {
    // Headings and rows in one run, read lazily: hundreds stay smooth.
    final items = <Object>[];
    int? day;
    for (final r in receipts) {
      if (r.day != day) {
        day = r.day;
        items.add(Dates.heading(r.finishedAt.toLocal(), now).toUpperCase());
      }
      items.add(r);
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        MediaQuery.paddingOf(context).bottom + 32,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final it = items[i];
        return it is String
            ? Padding(
                padding: EdgeInsets.only(top: i == 0 ? 12 : 30, bottom: 6),
                child: Text(it, style: Kit.caps),
              )
            : _Row(it as Receipt, onTap: () => onTap(it));
      },
    );
  }
}

/// One finished thing: its label and tag, and a mark if it has a note.
class _Row extends StatelessWidget {
  const _Row(this.r, {required this.onTap});

  final Receipt r;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 8, left: 2, right: 16),
            child: LightDot(),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.label,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: Kit.font,
                    fontSize: 16.5,
                    height: 1.3,
                    color: Pal.ui,
                  ),
                ),
                if (r.tag != null) ...[
                  const SizedBox(height: 5),
                  Text(r.tag!.toUpperCase(), style: Kit.caps),
                ],
              ],
            ),
          ),
          if (r.note != null)
            const Padding(
              padding: EdgeInsets.only(left: 14, top: 6),
              child: CustomPaint(size: Size(14, 10), painter: _NoteMark()),
            ),
        ],
      ),
    ),
  );
}

/// Has a note: a few lines of writing.
class _NoteMark extends CustomPainter {
  const _NoteMark();

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Pal.uiDim.withValues(alpha: .7)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (final (y, w) in [(0.0, 1.0), (s.height / 2, .8), (s.height, .55)]) {
      c.drawLine(Offset(0, y), Offset(s.width * w, y), p);
    }
  }

  @override
  bool shouldRepaint(_NoteMark old) => false;
}
