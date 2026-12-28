import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../receipts/receipt.dart';
import '../receipts/receipts_cubit.dart';
import '../ui/dates.dart';
import '../ui/kit.dart';
import '../ui/side_page.dart';

/// One receipt: when, what, which project, how it went
/// (docs/screens/detail.md). Label, tag and note can be changed; what is
/// changed is kept as it is typed. Its light stays as it is.
class DetailScreen extends StatefulWidget {
  const DetailScreen({
    super.key,
    required this.id,
    required this.tags,
    this.onShowOnTrail,
  });

  final String id;

  /// The tags to pick from.
  final List<String> tags;

  /// Opened from List: back to the trail, to this light. From the trail
  /// there is none: back does that.
  final ValueChanged<String>? onShowOnTrail;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late final ReceiptsCubit _receipts = context.read<ReceiptsCubit>();
  late final Receipt? _r = _receipts.byId(widget.id);
  late final _label = TextEditingController(text: _r?.label);
  late final _note = TextEditingController(text: _r?.note);
  late String? _tag = _r?.tag;
  Timer? _later;

  @override
  void dispose() {
    _keep();
    _label.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Kept a moment after typing stops, not at every key.
  void _changed() {
    _later?.cancel();
    _later = Timer(const Duration(milliseconds: 500), _keep);
    setState(() {});
  }

  /// An empty label is not kept: the receipt keeps the one it had.
  void _keep() {
    _later?.cancel();
    _receipts.edit(widget.id, label: _label.text, tag: _tag, note: _note.text);
  }

  Future<void> _delete() async {
    final yes = await confirm(
      context,
      question: 'Delete this receipt?\nIts light goes out.',
      yes: 'Delete',
      no: 'Keep it',
    );
    if (!yes || !mounted) return;
    _later?.cancel();
    _receipts.delete(widget.id);
    Navigator.of(context).pop();
  }

  void _showOnTrail() {
    _keep();
    Navigator.of(context).popUntil((r) => r.isFirst);
    widget.onShowOnTrail!(widget.id);
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    if (r == null) return const SidePage(child: SizedBox());
    final t = r.finishedAt.toLocal();
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return SidePage(
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(28, 8, 28, inset + 40),
        children: [
          const Center(child: LightDot(size: 7)),
          const SizedBox(height: 18),
          Text(
            '${Dates.full(t)} · ${r.lengthMin} min'.toUpperCase(),
            textAlign: TextAlign.center,
            style: Kit.caps,
          ),
          const SizedBox(height: 26),
          LineField(
            controller: _label,
            hint: 'What got done',
            maxLines: 4,
            done: true,
            onChanged: (_) => _changed(),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 160),
            child: _label.text.trim().isEmpty
                ? const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'A receipt needs a line.',
                      textAlign: TextAlign.center,
                      style: Kit.quote,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 26),
          TagPicker(
            tags: widget.tags,
            selected: _tag,
            onChanged: (v) {
              _tag = v;
              _changed();
            },
          ),
          const SizedBox(height: 26),
          LineField(
            controller: _note,
            hint: 'A note, or nothing',
            maxLines: 8,
            maxLength: 500,
            onChanged: (_) => _changed(),
          ),
          const SizedBox(height: 44),
          if (widget.onShowOnTrail != null) ...[
            Center(child: PillButton('Show on trail', onTap: _showOnTrail)),
            const SizedBox(height: 6),
          ],
          Center(child: QuietButton('Delete', onTap: _delete)),
        ],
      ),
    );
  }
}
