import 'package:flutter/widgets.dart';
import 'package:rfw_ui/rfw_ui.dart';

import 'addon.dart';
import 'coach.dart';
import 'coach_overlay.dart';

/// Shorthand for a parameter, as the kit writes its own.
UiParam _p(String name, String type, [String? doc, String? defaultValue]) =>
    UiParam(name, type, doc: doc, defaultValue: defaultValue);

/// The two widgets a walkthrough is written with: the spots `ui.coach`
/// points at, and the label its hints wear. See doc/coach.md.
final List<UiWidget> coachWidgets = <UiWidget>[
  UiWidget(
    'CoachTarget',
    group: UiGroup.layout,
    section: 'coach',
    doc:
        'Marks its child as a spot the coach mark can point at, under `id`; `ui.coach { ids: [id] }` then '
        'shades the screen with a hole over it and shows `text` in a bubble. It draws nothing itself. The shade '
        'swallows the tap, so `onTap` is the spot\'s own event, run when the hole is tapped. Under a plain '
        'RemoteWidget, with no UiRemoteWidget above, it only shows its child.',
    params: <UiParam>[
      _p('id', 'String', 'The name `ui.coach` points at. Moving it to another widget moves a `step` chain on.'),
      _p('child', 'Widget'),
      _p('text', 'String', 'The hint in the bubble. `**words**` are bold.'),
      _p('label', 'String', 'The small caps label over the hint; wins over the `CoachLabel` on screen.'),
      _p('stage', 'int', 'Which part this is, counted from one: drawn as `STEP stage OF of` and dashes.'),
      _p('of', 'int', 'How many parts there are.'),
      _p(
        'step',
        'bool',
        'One link of a chain the file moves on by itself: tapping the hole leaves the step armed, '
            'and the hole follows the name to wherever the file puts it next.',
        'false',
      ),
      _p(
        'input',
        'bool',
        'The child is typed into: tapping the hole focuses its text field and opens the keyboard '
            'instead of running onTap.',
        'false',
      ),
      _p(
        'through',
        'bool',
        'Reachable through the shade: a tap that lands on it while another spot is lit runs its onTap '
            'instead of being a miss. For a way out that is always allowed, such as Back.',
        'false',
      ),
      _p('onTap', 'event', 'Run when the hole is tapped.'),
      _p(
        'onSkip',
        'event',
        'Offered as SKIP in the bubble, for a spot that may be left undone. An empty `input` '
            'finished with `ui.coachNext` runs it too.',
      ),
    ],
    build: (UiArgs a) => _CoachMark(
      coach: _coachOf(a),
      id: a.string(const <Object>['id']) ?? '',
      text: a.string(const <Object>['text']) ?? '',
      label: _label(a),
      step: a.boolean(const <Object>['step']) ?? false,
      input: a.boolean(const <Object>['input']) ?? false,
      through: a.boolean(const <Object>['through']) ?? false,
      onTap: a.onTap(const <Object>['onTap']),
      onSkip: a.onTap(const <Object>['onSkip']),
      child: a.optionalChild(const <Object>['child']) ?? const SizedBox.shrink(),
    ),
    example:
        'CoachTarget(id: "add", text: "Tap **Add** to start", onTap: event "add" {}, '
        'child: FilledButton(child: "Add", onPressed: event "add" {}))',
  ),
  UiWidget(
    'CoachLabel',
    group: UiGroup.layout,
    section: 'coach',
    doc:
        'Draws nothing; files the label the next coach hint wears over its text, for every `CoachTarget` '
        'without a label of its own. Put one on each part of a walkthrough.',
    params: <UiParam>[_p('label', 'String'), _p('stage', 'int'), _p('of', 'int')],
    build: (UiArgs a) => _CoachLabelMark(coach: _coachOf(a), label: _label(a)),
    example: 'CoachLabel(label: "New record", stage: 2, of: 4)',
  ),
];

/// The coach of the screen [a] is built in, from the screen or a dialog it
/// opened; null under a plain RemoteWidget or without the add-on.
UiCoach? _coachOf(UiArgs a) => UiScope.maybeOf(a.context)?.session<UiCoachSession>()?.coach;

UiCoachLabel _label(UiArgs a) => UiCoachLabel(
  label: a.string(const <Object>['label']) ?? '',
  stage: a.integer(const <Object>['stage']),
  of: a.integer(const <Object>['of']),
);

class _CoachMark extends StatefulWidget {
  const _CoachMark({
    required this.coach,
    required this.id,
    required this.text,
    required this.label,
    required this.step,
    required this.input,
    required this.through,
    required this.onTap,
    required this.onSkip,
    required this.child,
  });

  final UiCoach? coach;
  final String id;
  final String text;
  final UiCoachLabel label;
  final bool step;
  final bool input;
  final bool through;
  final VoidCallback? onTap;
  final VoidCallback? onSkip;
  final Widget child;

  @override
  State<_CoachMark> createState() => _CoachMarkState();
}

class _CoachMarkState extends State<_CoachMark> {
  // Belongs to the state, so a rebuild of the screen keeps the same hole.
  late final UiCoachSpot _spot = UiCoachSpot(GlobalKey());

  @override
  void initState() {
    super.initState();
    _fill();
    _register(widget.coach, widget.id);
  }

  @override
  void didUpdateWidget(_CoachMark old) {
    super.didUpdateWidget(old);
    _fill();
    if (!identical(old.coach, widget.coach) || old.id != widget.id) {
      _unregister(old.coach, old.id);
      _register(widget.coach, widget.id);
    }
  }

  @override
  void dispose() {
    _unregister(widget.coach, widget.id);
    super.dispose();
  }

  void _fill() => _spot
    ..onTap = widget.onTap
    ..text = widget.text
    ..input = widget.input
    ..step = widget.step
    ..through = widget.through
    ..onSkip = widget.onSkip
    ..label = widget.label;

  void _register(UiCoach? coach, String id) {
    if (id.isNotEmpty) {
      coach?.register(id, _spot);
    }
  }

  void _unregister(UiCoach? coach, String id) {
    if (id.isNotEmpty) {
      coach?.unregister(id, _spot);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    // The spot's name, so a UI test finds it by id rather than by place.
    identifier: 'coach_${widget.id}',
    container: true,
    child: SizedBox(key: _spot.key, child: widget.child),
  );
}

class _CoachLabelMark extends StatefulWidget {
  const _CoachLabelMark({required this.coach, required this.label});

  final UiCoach? coach;
  final UiCoachLabel label;

  @override
  State<_CoachLabelMark> createState() => _CoachLabelMarkState();
}

class _CoachLabelMarkState extends State<_CoachLabelMark> {
  @override
  void initState() {
    super.initState();
    widget.coach?.setLabel(widget.label);
  }

  @override
  void didUpdateWidget(_CoachLabelMark old) {
    super.didUpdateWidget(old);
    old.coach?.clearLabel(old.label);
    widget.coach?.setLabel(widget.label);
  }

  @override
  void dispose() {
    widget.coach?.clearLabel(widget.label);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
