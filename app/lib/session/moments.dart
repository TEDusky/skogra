import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../scene/skogsra_game.dart';
import '../ui/kit.dart';
import 'session.dart';
import 'session_cubit.dart';

/// The moments of a session, over the sky under the risen clock: arming,
/// confirm and the note (docs/screens/main.md). Nothing while idle or
/// running: then the clock says it all.
class SessionMoments extends StatelessWidget {
  const SessionMoments({
    super.key,
    required this.tags,
    required this.onDial,
    required this.onEarned,
  });

  /// Tags to pick from, most recently used first.
  final List<String> Function() tags;

  /// Arming: the length being set, for the clock to show.
  final ValueChanged<int> onDial;

  /// The note step is done: what was earned, for the light.
  final ValueChanged<Earned> onEarned;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SessionCubit, Session>(
      buildWhen: (a, b) => a.phase != b.phase,
      builder: (context, s) {
        final Widget child = switch (s.phase) {
          Phase.arming => _Arming(
            key: const ValueKey(Phase.arming),
            session: s,
            tags: tags(),
            onDial: onDial,
          ),
          Phase.confirm => _Confirm(
            key: const ValueKey(Phase.confirm),
            session: s,
            tags: tags(),
          ),
          Phase.note => _Note(
            key: const ValueKey(Phase.note),
            session: s,
            onEarned: onEarned,
          ),
          _ => const SizedBox.shrink(key: ValueKey(Phase.idle)),
        };
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 520),
          reverseDuration: const Duration(milliseconds: 200),
          // In after the clock has mostly risen; out quickly.
          switchInCurve: const Interval(.35, 1, curve: Curves.easeOutCubic),
          switchOutCurve: Curves.easeIn,
          layoutBuilder: (current, previous) =>
              Stack(fit: StackFit.expand, children: [...previous, ?current]),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, .025),
                end: Offset.zero,
              ).animate(a),
              child: child,
            ),
          ),
          child: child,
        );
      },
    );
  }
}

/// One step of the length: by a minute up to 10, by 5 up to an hour, by a
/// quarter of an hour above. Lands on the steps.
int stepMinutes(int m, {required bool up}) {
  final int next;
  if (up) {
    next = m < 10
        ? m + 1
        : m < 60
        ? (m ~/ 5 + 1) * 5
        : (m ~/ 15 + 1) * 15;
  } else {
    next = m <= 10
        ? m - 1
        : m <= 60
        ? (m - 1) ~/ 5 * 5
        : (m - 1) ~/ 15 * 15;
  }
  return next.clamp(Session.minMinutes, Session.maxMinutes);
}

/// Lays a moment out under the risen clock, above the keyboard; [beside]
/// sits level with the clock, either side of it.
class _Frame extends StatelessWidget {
  const _Frame({required this.children, this.beside});
  final List<Widget> children;
  final Widget Function(double reach)? beside;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return LayoutBuilder(
      builder: (context, box) {
        final (clock, reach) = SkogsraGame.askedClock(box.biggest);
        return Stack(
          children: [
            if (beside != null)
              Positioned(
                left: 0,
                right: 0,
                top: clock.dy - 23,
                child: beside!(reach),
              ),
            Positioned.fill(
              top: clock.dy + reach + 26,
              bottom: keyboard,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: children,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// What it is about: the line in quotes, its tag under it.
class _About extends StatelessWidget {
  const _About(this.line, this.tag);
  final String? line, tag;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (line != null) ...[
        const SizedBox(height: 8),
        Text(
          '“$line”',
          style: Kit.quote,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      ],
      if (tag != null) ...[
        const SizedBox(height: 8),
        Text(tag!.toUpperCase(), style: Kit.caps),
      ],
    ],
  );
}

// ---------------------------------------------------------------- arming

class _Arming extends StatefulWidget {
  const _Arming({
    super.key,
    required this.session,
    required this.tags,
    required this.onDial,
  });
  final Session session;
  final List<String> tags;
  final ValueChanged<int> onDial;

  @override
  State<_Arming> createState() => _ArmingState();
}

class _ArmingState extends State<_Arming> {
  late int minutes = widget.session.minutes;
  late final line = TextEditingController(text: widget.session.intention);
  late String? tag = widget.session.tag;

  @override
  void initState() {
    super.initState();
    widget.onDial(minutes);
  }

  @override
  void dispose() {
    line.dispose();
    super.dispose();
  }

  void _step(bool up) {
    final m = stepMinutes(minutes, up: up);
    if (m == minutes) return;
    setState(() => minutes = m);
    widget.onDial(m);
  }

  void _start() => context.read<SessionCubit>().start(
    intention: line.text,
    tag: tag,
    minutes: minutes,
  );

  @override
  Widget build(BuildContext context) {
    final session = context.read<SessionCubit>();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) session.cancel();
      },
      child: _Frame(
        beside: (reach) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StepButton(up: false, onStep: () => _step(false)),
            SizedBox(width: reach * 2 + 30),
            StepButton(up: true, onStep: () => _step(true)),
          ],
        ),
        children: [
          const Text(
            'What would you like to get done?',
            style: Kit.heading,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          LineField(
            controller: line,
            hint: 'One line, or nothing',
            autofocus: true,
            onSubmitted: (_) => _start(),
          ),
          const SizedBox(height: 20),
          TagPicker(
            tags: widget.tags,
            selected: tag,
            onChanged: (t) => setState(() => tag = t),
          ),
          const SizedBox(height: 28),
          ValueListenableBuilder(
            valueListenable: line,
            builder: (_, v, _) => PillButton(
              v.text.trim().isEmpty ? 'Just start' : 'Start',
              primary: true,
              onTap: _start,
            ),
          ),
          const SizedBox(height: 4),
          QuietButton('Cancel', onTap: session.cancel),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- confirm

class _Confirm extends StatefulWidget {
  const _Confirm({super.key, required this.session, required this.tags});
  final Session session;
  final List<String> tags;

  @override
  State<_Confirm> createState() => _ConfirmState();
}

class _ConfirmState extends State<_Confirm> {
  /// Writing what got done instead (or at all, with no intention).
  bool other = false;
  final line = TextEditingController();
  late String? tag = widget.session.tag;

  @override
  void dispose() {
    line.dispose();
    super.dispose();
  }

  void _done() =>
      context.read<SessionCubit>().finishedSomething(line.text, tag);

  @override
  Widget build(BuildContext context) {
    final session = context.read<SessionCubit>();
    final it = widget.session.intention;
    return PopScope(
      canPop: !other,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => other = false);
      },
      child: _Frame(
        children: other
            ? [
                const Text(
                  'What did you finish?',
                  style: Kit.heading,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                LineField(
                  controller: line,
                  hint: 'One line',
                  autofocus: true,
                  onSubmitted: (_) => _done(),
                ),
                const SizedBox(height: 20),
                TagPicker(
                  tags: widget.tags,
                  selected: tag,
                  onChanged: (t) => setState(() => tag = t),
                ),
                const SizedBox(height: 28),
                ValueListenableBuilder(
                  valueListenable: line,
                  builder: (_, v, _) => PillButton(
                    'Done',
                    primary: true,
                    onTap: v.text.trim().isEmpty ? null : _done,
                  ),
                ),
                const SizedBox(height: 4),
                QuietButton('Back', onTap: () => setState(() => other = false)),
              ]
            : [
                Text(
                  it != null
                      ? 'Did you finish it?'
                      : 'Did you finish something?',
                  style: Kit.heading,
                  textAlign: TextAlign.center,
                ),
                _About(it, widget.session.tag),
                const SizedBox(height: 30),
                if (it != null) ...[
                  PillButton('Yes', primary: true, onTap: session.yes),
                  const SizedBox(height: 12),
                ],
                PillButton(
                  it != null
                      ? 'I finished something else'
                      : 'I finished something',
                  primary: it == null,
                  onTap: () => setState(() => other = true),
                ),
                const SizedBox(height: 4),
                QuietButton('Not yet', onTap: session.notYet),
              ],
      ),
    );
  }
}

// ------------------------------------------------------------------ note

class _Note extends StatefulWidget {
  const _Note({super.key, required this.session, required this.onEarned});
  final Session session;
  final ValueChanged<Earned> onEarned;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  final note = TextEditingController();

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  void _finish() {
    FocusScope.of(context).unfocus();
    final e = context.read<SessionCubit>().finish(note.text);
    if (e != null) widget.onEarned(e);
  }

  @override
  Widget build(BuildContext context) {
    return _Frame(
      children: [
        const Text(
          'Add a note?',
          style: Kit.heading,
          textAlign: TextAlign.center,
        ),
        _About(widget.session.label, widget.session.tag),
        const SizedBox(height: 18),
        LineField(
          controller: note,
          hint: 'How it went, a detail',
          maxLines: 4,
          maxLength: 500,
        ),
        const SizedBox(height: 28),
        ValueListenableBuilder(
          valueListenable: note,
          builder: (_, v, _) => PillButton(
            v.text.trim().isEmpty ? 'Light it' : 'Save and light it',
            primary: true,
            onTap: _finish,
          ),
        ),
      ],
    );
  }
}
