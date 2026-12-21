import 'package:flutter/widgets.dart';
import 'package:rfw/rfw.dart';
import 'package:rfw_ui/rfw_ui.dart';

import 'coach.dart';
import 'widgets.dart';

/// The coach, plugged into the kit: `createUiWidgets(addons: [UiCoachAddon()])`.
///
/// Adds `CoachTarget` and `CoachLabel` to the `ui` library, and gives every
/// [UiRemoteWidget] a [UiCoachSession] that carries out `ui.coach`,
/// `ui.coachNext`, `ui.step`, `ui.undo` and takes `ui.check` over. See
/// doc/coach.md.
class UiCoachAddon extends UiAddon {
  const UiCoachAddon();

  @override
  List<UiWidget> get widgets => coachWidgets;

  @override
  List<UiAction> get actions => coachActions;

  @override
  UiCoachSession open(UiAddonScreen screen) => UiCoachSession(screen);
}

/// The coach of one screen and the dialogs it opens.
class UiCoachSession extends UiAddonSession {
  UiCoachSession(this._screen) {
    _follow();
    _screen.pageChanges.addListener(_follow);
  }

  final UiAddonScreen _screen;

  /// What the coach actions drive, disposed with the screen.
  UiCoach get coach => _coach;
  final UiCoach _coach = UiCoach();

  /// What the coach pointed at before the event being handled moved it on.
  List<String> _pointedAt = const <String>[];

  void _follow() => _coach
    ..store = _screen.store
    ..page = _screen.page;

  @override
  void observe(UiAddonEvent event) {
    _coach.store = _screen.store;
    _pointedAt = _coach.armed;
    _coach.heard(event.name);
  }

  @override
  bool handle(UiAddonEvent event) {
    final DynamicMap args = event.args;
    switch (event.name) {
      case 'ui.coach':
        _coach.coach(args['ids']);
      case 'ui.coachNext':
        _coach.advance();
      case 'ui.step':
        _coach.step(args, _pointedAt);
      case 'ui.undo':
        if (!_coach.undo()) {
          event.fire(args['else']);
        }
      case 'ui.check':
        _coach.check(args);
      default:
        return false;
    }
    return true;
  }

  @override
  Widget wrap(Widget screen) => UiCoachHost(coach: _coach, child: screen);

  @override
  void dispose() {
    _screen.pageChanges.removeListener(_follow);
    _coach.dispose();
  }
}

UiParam _p(String name, String type, [String? doc, String? defaultValue]) =>
    UiParam(name, type, doc: doc, defaultValue: defaultValue);

/// The events the coach takes, for the catalog. `ui.check` is the kit's; the
/// coach only changes when its verdict is published.
final List<UiAction> coachActions = <UiAction>[
  UiAction(
    'ui.coach',
    doc: 'Points the coach mark at a `CoachTarget`: after the frame, waits for the spot, scrolls it into view, '
        'shades the screen with a hole over the first of `ids` that is on screen and shows its `text` in a bubble. '
        'Tapping the hole runs the target\'s `onTap`; tapping the shade puts the hint away until the next wrong '
        'move. The step stays armed until `ui.step`, `ui.undo` or another `ui.coach`. No ids hides it. '
        'Several ids are a choice: one hole around them all.',
    params: <UiParam>[_p('ids', 'List<String>', 'The `CoachTarget` ids to point at; the first on screen gets the bubble.')],
    example: 'FilledButton(child: "Show me", onPressed: event "ui.coach" { ids: ["add"] })',
  ),
  UiAction(
    'ui.coachNext',
    doc: 'Says the field the coach points at is finished -- wire a field\'s `onSubmitted` here. A held `ui.check` '
        'verdict is published first; then, if the file has moved the `step` target\'s id on, the next field gets '
        'the caret, and if not, the same field is asked for again. An empty `input` target with `onSkip` is skipped.',
    params: <UiParam>[],
    example: 'TextField(textInputAction: "next", onSubmitted: event "ui.coachNext" {})',
  ),
  UiAction(
    'ui.step',
    doc: 'Writes a value into data as one step of the screen, remembering what was there and what the coach was '
        'pointing at, so `ui.undo` can put both back. A step that changes nothing is not recorded.',
    params: <UiParam>[_p('key', 'String', 'A dotted path.'), _p('value', 'value')],
    example: 'FilledButton(child: "Next", onPressed: event "ui.step" { key: "page", value: "details" })',
  ),
  UiAction(
    'ui.undo',
    doc: 'Undoes the screen\'s last `ui.step` and points the coach where it pointed then (or hides it). A step '
        'whose key held nothing before is passed over. With no step left, fires `else` -- an event written in '
        'place, `event "nav.back" {}`, or a list of them.',
    params: <UiParam>[_p('else', 'event', 'What Back means when there is no step to undo.')],
    example: 'IconButton(icon: "arrow_back", onPressed: event "ui.undo" { else: event "nav.back" {} })',
  ),
];
