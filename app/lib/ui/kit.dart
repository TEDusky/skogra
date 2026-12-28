import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../scene/palette.dart';

/// The few controls the app has, in the scene's own language: white on the
/// sky, like the clock. Flat, thin lines, round ends, no Material look.
class Kit {
  Kit._();

  static const font = 'Karla';

  /// A question asked over the sky.
  static const heading = TextStyle(
    fontFamily: font,
    fontSize: 21,
    height: 1.25,
    letterSpacing: .2,
    color: Pal.ui,
  );

  /// What a question is about: a quoted line.
  static const quote = TextStyle(
    fontFamily: font,
    fontSize: 15,
    height: 1.35,
    color: Pal.uiDim,
  );

  /// Small capitals, as under the clock.
  static const caps = TextStyle(
    fontFamily: font,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.6,
    color: Pal.uiDim,
  );

  static const field = TextStyle(
    fontFamily: font,
    fontSize: 19,
    height: 1.3,
    color: Pal.ui,
  );

  /// Ink on a white control: the darkest of the sky.
  static final ink = Pal.skyIdle[0];
}

/// Presses in a little under the finger.
class _Press extends StatefulWidget {
  const _Press({required this.onTap, required this.child});
  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap != null && v != _down) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _set(true),
    onTapUp: (_) => _set(false),
    onTapCancel: () => _set(false),
    onTap: widget.onTap == null
        ? null
        : () {
            HapticFeedback.selectionClick();
            widget.onTap!();
          },
    child: AnimatedScale(
      scale: _down ? .96 : 1,
      duration: const Duration(milliseconds: 90),
      child: AnimatedOpacity(
        opacity: _down ? .75 : 1,
        duration: const Duration(milliseconds: 90),
        child: widget.child,
      ),
    ),
  );
}

/// A wide round button. Primary: white, filled, the one thing to do next.
/// Otherwise a thin outline. Null [onTap]: not yet possible, faded.
class PillButton extends StatelessWidget {
  const PillButton(
    this.label, {
    super.key,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return _Press(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 264,
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: primary
              ? Pal.ui.withValues(alpha: on ? 1 : .22)
              : const Color(0x00000000),
          border: primary
              ? null
              : Border.all(color: Pal.ui.withValues(alpha: .4), width: 1.2),
          borderRadius: BorderRadius.circular(25),
        ),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 200),
          style: TextStyle(
            fontFamily: Kit.font,
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            letterSpacing: .4,
            color: primary
                ? (on ? Kit.ink : Pal.ui.withValues(alpha: .5))
                : Pal.ui,
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

/// A way out or back: text only, quiet.
class QuietButton extends StatelessWidget {
  const QuietButton(this.label, {super.key, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Press(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: Kit.font,
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          letterSpacing: .6,
          color: Pal.uiDim,
        ),
      ),
    ),
  );
}

/// A line to write on: centred text over a thin rule, as on a card.
class LineField extends StatelessWidget {
  const LineField({
    super.key,
    required this.controller,
    required this.hint,
    this.autofocus = false,
    this.maxLines = 1,
    this.maxLength = 80,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final bool autofocus;
  final int maxLines;
  final int maxLength;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    UnderlineInputBorder rule(double a, double w) => UnderlineInputBorder(
      borderSide: BorderSide(
        color: Pal.ui.withValues(alpha: a),
        width: w,
      ),
    );
    return TextField(
      controller: controller,
      autofocus: autofocus,
      minLines: 1,
      maxLines: maxLines,
      maxLength: maxLength,
      textAlign: TextAlign.center,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: maxLines == 1
          ? TextInputAction.done
          : TextInputAction.newline,
      onSubmitted: onSubmitted,
      cursorColor: Pal.ui,
      cursorWidth: 1.6,
      style: Kit.field,
      decoration: InputDecoration(
        isDense: true,
        counterText: '',
        hintText: hint,
        hintStyle: Kit.field.copyWith(color: Pal.uiDim.withValues(alpha: .45)),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        enabledBorder: rule(.28, 1),
        focusedBorder: rule(.7, 1.4),
      ),
    );
  }
}

/// The project tags: the ones used lately to pick from, and **+ tag** to
/// write a new one. Tapping the picked one again unpicks it: no tag.
///
/// Writing a new tag, the others step aside: only the line for it shows,
/// with × to give up. What is written counts as picked straight away, so
/// starting without pressing done keeps it.
class TagPicker extends StatefulWidget {
  const TagPicker({
    super.key,
    required this.tags,
    required this.selected,
    required this.onChanged,
  });

  final List<String> tags;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  State<TagPicker> createState() => _TagPickerState();
}

class _TagPickerState extends State<TagPicker> {
  bool _adding = false;

  /// What was picked before writing a new one: back to it on ×.
  String? _before;
  final _new = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Leaving the new tag (for the line above, say) is done with it.
    _focus.addListener(() {
      if (!_focus.hasFocus && _adding) _done();
    });
  }

  @override
  void dispose() {
    _new.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add() {
    _before = widget.selected;
    _new.clear();
    setState(() => _adding = true);
    // Take the keyboard from whatever had it: autofocus would not.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_adding) _focus.requestFocus();
    });
  }

  void _typed(String v) {
    final t = v.trim();
    widget.onChanged(t.isEmpty ? _before : t);
  }

  void _done() {
    setState(() => _adding = false);
    _typed(_new.text);
  }

  void _cancel() {
    setState(() => _adding = false);
    widget.onChanged(_before);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: _adding ? _writing() : _picking(),
    );
  }

  Widget _picking() {
    final sel = widget.selected;
    final tags = [
      if (sel != null &&
          !widget.tags.any((t) => t.toLowerCase() == sel.toLowerCase()))
        sel,
      ...widget.tags,
    ];
    return Wrap(
      key: const ValueKey('picking'),
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in tags)
          _Chip(
            t.toUpperCase(),
            picked: t == sel,
            onTap: () => widget.onChanged(t == sel ? null : t),
          ),
        _Chip('+ TAG', picked: false, faint: true, onTap: _add),
      ],
    );
  }

  Widget _writing() => Row(
    key: const ValueKey('writing'),
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(width: 42),
      Container(
        width: 200,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: Pal.ui.withValues(alpha: .7)),
          borderRadius: BorderRadius.circular(17),
        ),
        child: TextField(
          controller: _new,
          focusNode: _focus,
          maxLength: 24,
          textAlign: TextAlign.center,
          textAlignVertical: TextAlignVertical.center,
          textInputAction: TextInputAction.done,
          onChanged: _typed,
          onSubmitted: (_) => _done(),
          cursorColor: Pal.ui,
          style: Kit.caps.copyWith(color: Pal.ui, fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            counterText: '',
            border: InputBorder.none,
            hintText: 'NEW TAG',
            hintStyle: Kit.caps.copyWith(
              fontSize: 13,
              color: Pal.uiDim.withValues(alpha: .5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          ),
        ),
      ),
      const SizedBox(width: 8),
      // Part of the field for taps: × does not count as leaving it.
      TextFieldTapRegion(
        child: _Press(
          onTap: _cancel,
          child: Container(
            key: const ValueKey('cancel-tag'),
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Pal.ui.withValues(alpha: .3)),
            ),
            child: CustomPaint(painter: _Cross()),
          ),
        ),
      ),
    ],
  );
}

class _Cross extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Pal.uiDim
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final m = s.center(Offset.zero);
    const r = 4.5;
    c.drawLine(m - const Offset(r, r), m + const Offset(r, r), p);
    c.drawLine(m + const Offset(-r, r), m - const Offset(-r, r), p);
  }

  @override
  bool shouldRepaint(_Cross old) => false;
}

class _Chip extends StatelessWidget {
  const _Chip(
    this.label, {
    required this.picked,
    required this.onTap,
    this.faint = false,
  });
  final String label;
  final bool picked, faint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Press(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 15),
      decoration: BoxDecoration(
        color: picked ? Pal.ui : const Color(0x00000000),
        border: Border.all(
          color: picked ? Pal.ui : Pal.ui.withValues(alpha: faint ? .22 : .36),
        ),
        borderRadius: BorderRadius.circular(17),
      ),
      // As wide as the word, not the row.
      child: Center(
        widthFactor: 1,
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 160),
          style: Kit.caps.copyWith(
            fontSize: 11.5,
            letterSpacing: 1.4,
            color: picked ? Kit.ink : (faint ? Pal.uiDim : Pal.ui),
          ),
          child: Text(label),
        ),
      ),
    ),
  );
}

/// A round − or + beside the clock. Held, it keeps stepping, quicker.
class StepButton extends StatefulWidget {
  const StepButton({super.key, required this.up, required this.onStep});
  final bool up;
  final VoidCallback onStep;

  @override
  State<StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<StepButton> {
  Timer? _repeat;
  bool _down = false;

  void _press() {
    setState(() => _down = true);
    _step();
    _repeat = Timer(const Duration(milliseconds: 420), () {
      _repeat = Timer.periodic(
        const Duration(milliseconds: 90),
        (_) => _step(),
      );
    });
  }

  void _step() {
    HapticFeedback.selectionClick();
    widget.onStep();
  }

  void _release() {
    _repeat?.cancel();
    _repeat = null;
    if (mounted) setState(() => _down = false);
  }

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _press(),
    onTapUp: (_) => _release(),
    onTapCancel: _release,
    child: AnimatedScale(
      scale: _down ? .92 : 1,
      duration: const Duration(milliseconds: 90),
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Pal.ui.withValues(alpha: _down ? .8 : .38),
            width: 1.2,
          ),
        ),
        child: CustomPaint(painter: _Sign(widget.up)),
      ),
    ),
  );
}

class _Sign extends CustomPainter {
  _Sign(this.plus);
  final bool plus;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Pal.ui
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final m = s.center(Offset.zero);
    const r = 7.0;
    c.drawLine(m - const Offset(r, 0), m + const Offset(r, 0), p);
    if (plus) c.drawLine(m - const Offset(0, r), m + const Offset(0, r), p);
  }

  @override
  bool shouldRepaint(_Sign old) => old.plus != plus;
}
