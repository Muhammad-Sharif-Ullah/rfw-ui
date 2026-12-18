import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'coach_overlay.dart';
import 'coach_rules.dart';
import 'store.dart';

/// A coach mark that a remote file drives: the spots it may point at, the
/// step it is pointing at, and the steps it has taken.
///
/// A file wraps what a step is about in `CoachTarget(id: ...)` and fires
/// `ui.coach { ids: [...] }` to shade the screen with a hole over it. The two
/// halves meet on the name alone, so which step points where stays in the
/// file. [UiRemoteWidget] owns one for its screen and the dialogs it opens.
///
/// A step is *armed* from `ui.coach` until the file moves on (`ui.step`,
/// `ui.coach`, `ui.undo`). While armed, a tap on the shade puts the hint
/// away so the screen can be looked at, and the next wrong move -- a tap that
/// does not move the file on, or any other event -- brings it back.
class UiCoach {
  UiCoach();

  /// Where `ui.step`, `ui.check`, `ui.filter` and `ui.after` write.
  UiStore? store;

  bool _disposed = false;

  // ------------------------------------------------------------ registry

  final Map<String, UiCoachSpot> _spots = <String, UiCoachSpot>{};
  UiCoachLabel? _label;

  /// Files [spot] under [id], replacing whatever stood there: a screen that
  /// redraws registers again before the old widget is disposed.
  void register(String id, UiCoachSpot spot) {
    _spots[id] = spot;
    _moved(id);
  }

  /// Drops [id], unless a newer widget has claimed the name.
  void unregister(String id, UiCoachSpot spot) {
    if (!identical(_spots[id], spot)) {
      return;
    }
    _spots.remove(id);
    _moved(id);
  }

  /// Files the label the next hint wears, unless its spot has its own.
  void setLabel(UiCoachLabel label) => _label = label;

  /// Drops [label], unless a newer one has taken its place.
  void clearLabel(UiCoachLabel label) {
    if (identical(_label, label)) {
      _label = null;
    }
  }

  /// The spots [ids] name that are laid out, in that order. A name that
  /// points at nothing is skipped rather than an error: the file may be
  /// newer than the app.
  List<MapEntry<String, UiCoachSpot>> resolve(List<String> ids) => <MapEntry<String, UiCoachSpot>>[
    for (final String id in ids)
      if (_spots[id] case final UiCoachSpot spot when spot.key.currentContext != null) MapEntry<String, UiCoachSpot>(id, spot),
  ];

  UiCoachSpot? _first(List<String> ids) => resolve(ids).firstOrNull?.value;

  /// The step being waited on: the names of the last `ui.coach`, until the
  /// file moves on.
  List<String> get armed => _armed;
  List<String> _armed = const <String>[];

  /// Whether the shade is up.
  bool get showing => _showing != null;

  // ---------------------------------------------------------------- host

  BuildContext? _context;

  bool get _mounted => !_disposed && (_context?.mounted ?? false);

  /// The chained spot being worked on: done, while the file works out where
  /// the name goes next. Nothing re-shades the screen while it is set.
  UiCoachSpot? _restingOn;

  /// The step a tap through the hole left from, to point at again if what it
  /// opened -- a sheet, a dialog -- closes with nothing picked.
  List<String>? _returnTo;

  bool _wasOnTop = true;
  Timer? _settle;
  Timer? _holeWatch;
  OverlayEntry? _showing;
  final List<Timer> _waits = <Timer>[];

  /// A free-text verdict reached and held until the field is finished.
  _Verdict? _pending;

  /// An empty optional field is being skipped.
  bool _skipping = false;

  /// The steps taken, newest last, per screen.
  final Map<String, List<_Step>> _steps = <String, List<_Step>>{};

  /// Which screen [ui.step] records under: the remote widget's name.
  String page = '';

  bool get _typing => _mounted && (MediaQuery.maybeViewInsetsOf(_context!)?.bottom ?? 0) > 0;

  bool get _onTop => !_mounted || (ModalRoute.of(_context!)?.isCurrent ?? true);

  /// Cancels every wait and takes the shade down.
  void dispose() {
    for (final Timer wait in _waits) {
      wait.cancel();
    }
    _waits.clear();
    _settle?.cancel();
    _hide();
    _disposed = true;
    _context = null;
  }

  void _wait(Duration delay, VoidCallback run) {
    late final Timer wait;
    wait = Timer(delay, () {
      _waits.remove(wait);
      if (!_disposed) {
        run();
      }
    });
    _waits.add(wait);
  }

  /// The route above the screen has come, or gone.
  void _routeChanged() {
    final bool onTop = _onTop;
    if (!onTop && _wasOnTop && _armed.isNotEmpty) {
      _returnTo = _armed;
    }
    if (!onTop && _wasOnTop) {
      _hide();
    }
    final List<String>? back = _returnTo;
    if (onTop && !_wasOnTop && back != null) {
      // Long enough for a pick's own `ui.coach` to land first and win.
      _wait(const Duration(milliseconds: 600), () {
        if (!identical(_returnTo, back) || _showing != null || !_onTop) {
          return;
        }
        _pointAt(back);
      });
    }
    _wasOnTop = onTop;
  }

  /// A tap on the screen while a step is armed and the shade is down.
  void _tapped(PointerUpEvent event) {
    if (_armed.isEmpty || _showing != null || !_onTop) {
      return;
    }
    // Typing into the field the step asked for: a tap inside it is part of
    // typing; a tap anywhere else finishes the field.
    if (_restingOn != null || _pending != null) {
      if (_within(event.position)) {
        return;
      }
      advance(carry: false);
      return;
    }
    if (_typing) {
      return;
    }
    // A moment for the tap to do what it does: the right one moves the file
    // on, which disarms the step. Anything else leaves it armed.
    final List<String> waiting = _armed;
    _wait(const Duration(milliseconds: 350), () {
      if (!_mounted || _showing != null || !identical(_armed, waiting) || _armed.isEmpty) {
        return;
      }
      _pointAt(waiting);
    });
  }

  bool _within(Offset where) =>
      resolve(_armed).any((MapEntry<String, UiCoachSpot> spot) => spot.value.box?.inflate(8).contains(where) ?? false);

  /// Every event fired from the screen passes through here first. Moving on
  /// disarms the step; the field helpers leave it alone; anything else is a
  /// wrong move and brings the hint back. The kit's own inputs (`ui.set` as
  /// a field is typed into, a dialog opening) are not moves.
  void heard(String name) {
    if (name == 'ui.step' || name == 'ui.undo') {
      _returnTo = null;
    }
    if (_armed.isEmpty) {
      return;
    }
    if (name == 'ui.step' || name == 'ui.coach' || name == 'ui.undo') {
      _armed = const <String>[];
      _restingOn = null;
      return;
    }
    if (name.startsWith('ui.') && name != 'ui.after') {
      return;
    }
    if (_restingOn != null || _typing) {
      return;
    }
    if (_showing == null) {
      _pointAt(_armed);
    }
  }

  /// A name was filed somewhere else, or dropped: while resting, the hole
  /// follows the name -- the way a form is walked field by field.
  void _moved(String id) {
    final UiCoachSpot? resting = _restingOn;
    if (resting == null || resting.input || !_armed.contains(id)) {
      return;
    }
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 150), () {
      if (!_mounted || _restingOn == null) {
        return;
      }
      _restingOn = null;
      if (resolve(_armed).isEmpty) {
        _armed = const <String>[];
        return;
      }
      _pointAt(_armed);
    });
  }

  // ------------------------------------------------------------- actions

  /// `ui.coach { ids }`: points at the first of [ids] on screen; none hides.
  void coach(Object? named) {
    final List<String> ids = named is List
        ? <String>[
            for (final Object? id in named)
              if (id is String && id.isNotEmpty) id,
          ]
        : const <String>[];
    _returnTo = null;
    _pointAt(ids);
  }

  /// `ui.after { delay, key, value }`.
  void after(Map<String, Object?> args) {
    final Object? key = args['key'];
    if (key is! String || key.isEmpty) {
      return;
    }
    final Object? value = args['value'];
    final Object? delay = args['delay'];
    _wait(Duration(milliseconds: delay is num ? delay.toInt() : 0), () => store?.set(key, value));
  }

  /// `ui.step { key, value }`, remembering what [key] held and what the coach
  /// was pointing at -- [pointedAt], read before the step disarmed it.
  void step(Map<String, Object?> args, List<String> pointedAt) {
    final Object? key = args['key'];
    final UiStore? store = this.store;
    if (key is! String || key.isEmpty || store == null) {
      return;
    }
    final Object? value = args['value'];
    final Object? from = store.get(key);
    // Firing the same step twice is one step, not two Backs' worth.
    if (from == value) {
      return;
    }
    _steps.putIfAbsent(page, () => <_Step>[]).add(_Step(key, from, pointedAt));
    store.set(key, value);
  }

  /// `ui.undo`: puts the last step back and points where it was pointing.
  /// False when there was none to undo -- a step whose key held nothing
  /// before cannot answer, and the next one down does.
  bool undo() {
    final List<_Step> taken = _steps[page] ?? <_Step>[];
    while (taken.isNotEmpty) {
      final _Step step = taken.removeLast();
      if (step.from == null) {
        continue;
      }
      store?.set(step.key, step.from);
      _restingOn = null;
      if (step.coach.isEmpty) {
        _hide();
        _armed = const <String>[];
      } else {
        _pointAt(step.coach);
      }
      return true;
    }
    return false;
  }

  /// `ui.filter { from, into, text }`: the rows of `from` with a string that
  /// contains `text` (or `value`), written to `into`; empty text, all of them.
  void filter(Map<String, Object?> args) {
    final Object? from = args['from'];
    final Object? into = args['into'];
    if (from is! String || into is! String || from.isEmpty || into.isEmpty) {
      return;
    }
    final Object? all = store?.get(from);
    if (all is! List) {
      return;
    }
    final Object? typed = args['text'] ?? args['value'];
    final String text = (typed is String ? typed : '').trim().toLowerCase();
    store?.set(
      into,
      text.isEmpty
          ? all
          : <Object?>[
              for (final Object? row in all)
                if (row is Map && row.values.any((Object? cell) => cell is String && cell.toLowerCase().contains(text))) row,
            ],
    );
  }

  /// `ui.check { key, value, rule, ok, live, saved }`.
  void check(Map<String, Object?> args) {
    final Object? key = args['key'];
    final UiStore? store = this.store;
    if (key is! String || key.isEmpty || store == null) {
      return;
    }
    final String rule = args['rule'] is String ? args['rule']! as String : 'text';
    String value = uiCheckMask(rule, args['value'] is String ? args['value']! as String : '');
    // 12 months or more carry into the years beside them.
    final int? typedMonths = rule == 'months' ? int.tryParse(value) : null;
    if (typedMonths != null && typedMonths >= 12 && key.endsWith('Months')) {
      final String yearsKey = '${key.substring(0, key.length - 'Months'.length)}Years';
      final int years = int.tryParse('${store.get(yearsKey) ?? ''}') ?? 0;
      store.set(yearsKey, '${years + typedMonths ~/ 12}');
      value = '${typedMonths % 12}';
    }
    store.set(key, value);

    final bool passed = uiCheckPasses(rule, value);
    final Object? verdict = args['ok'];
    if (verdict is! String || verdict.isEmpty) {
      return;
    }
    final String? saved = args['saved'] is String ? args['saved']! as String : null;
    if (args['live'] == true) {
      store.set(verdict, passed);
      return;
    }
    if (uiCheckFixedLength.contains(rule)) {
      store.set(verdict, passed);
      if (!passed || _armed.isEmpty) {
        return;
      }
      _save(saved);
      _restingOn ??= _first(_armed);
      _afterFrame(() => advance());
      return;
    }
    // Free text waits for the field to be finished: "Jo" passes a name rule,
    // and moving the page on at "Jo" takes the field away mid-word.
    _pending = _Verdict(verdict, passed, saved);
  }

  /// A field's saving mark through saving, saved, and nothing.
  void _save(String? key) {
    if (key == null || key.isEmpty) {
      return;
    }
    store?.set(key, 'saving');
    _wait(const Duration(milliseconds: 700), () => store?.set(key, 'saved'));
    _wait(const Duration(milliseconds: 2200), () => store?.set(key, ''));
  }

  /// `ui.coachNext`: the field is finished. If the file has moved the name
  /// on, the next field gets the caret; if not, the same field is asked for
  /// again.
  void advance({bool carry = true}) {
    if (_armed.isEmpty) {
      return;
    }
    _settle?.cancel();
    final _Verdict? reached = _pending;
    _pending = null;
    if (reached == null) {
      // An optional field finished empty says what Skip says.
      final UiCoachSpot? left = _first(_armed);
      final VoidCallback? skip = left?.onSkip;
      if (!_skipping && left != null && skip != null && left.input) {
        _skipping = true;
        _restingOn = left;
        skip();
        SchedulerBinding.instance.addPostFrameCallback((_) => _skipping = false);
        return;
      }
    } else {
      store?.set(reached.verdict, reached.passed);
      if (reached.passed) {
        _save(reached.saved);
      }
    }
    // A frame first: the page has not been rebuilt around the verdict yet.
    _afterFrame(() => _settleAdvance(carry));
  }

  void _afterFrame(VoidCallback run) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_mounted) {
        run();
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _settleAdvance(bool carry) {
    if (_armed.isEmpty) {
      return;
    }
    final UiCoachSpot? now = _first(_armed);
    if (now == null) {
      _restingOn = null;
      _armed = const <String>[];
      return;
    }
    final UiCoachSpot? resting = _restingOn;
    if (resting != null && now.key != resting.key) {
      if (!carry) {
        _restingOn = null;
        return;
      }
      if (now.input) {
        _restingOn = now;
        _focusField(now, keyboard: true);
        return;
      }
    }
    _restingOn = null;
    FocusManager.instance.primaryFocus?.unfocus();
    _pointAt(_armed);
  }

  /// Focuses the first text field under [spot]: a remote file holds no focus
  /// node, so the element tree is the way across.
  void _focusField(UiCoachSpot spot, {required bool keyboard}) {
    _afterFrame(() async {
      if (!_onTop) {
        return;
      }
      await _reveal(spot);
      final BuildContext? anchor = spot.key.currentContext;
      if (!_mounted || anchor is! Element) {
        return;
      }
      EditableTextState? field;
      void look(Element element) {
        if (field != null) {
          return;
        }
        if (element is StatefulElement && element.state is EditableTextState) {
          field = element.state as EditableTextState;
          return;
        }
        element.visitChildren(look);
      }

      anchor.visitChildren(look);
      final EditableTextState? found = field;
      if (found == null) {
        return;
      }
      if (keyboard) {
        found.requestKeyboard();
      } else {
        found.widget.focusNode.requestFocus();
      }
    });
  }

  // ------------------------------------------------------------- the shade

  /// Puts the shade over [names], replacing whatever was up.
  void _pointAt(List<String> names) {
    _hide();
    _restingOn = null;
    // A list of this call's own: whether a wait is still the step being shown
    // is asked by identity.
    final List<String> ids = List<String>.unmodifiable(names);
    _armed = ids;
    if (ids.isEmpty || !_mounted) {
      return;
    }
    _afterFrame(() async {
      if (!await _awaitSpot(ids) || !_current(ids) || !_reachable(ids)) {
        return;
      }
      await _keyboardGone();
      if (!_current(ids) || !_reachable(ids)) {
        return;
      }
      await _reveal(_first(ids));
      await SchedulerBinding.instance.endOfFrame;
      for (int retry = 0; retry < 4 && _current(ids) && !_laidOut(ids); retry++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!_current(ids)) {
          return;
        }
        await _reveal(_first(ids));
        await SchedulerBinding.instance.endOfFrame;
      }
      if (!_current(ids) || !_reachable(ids) || !_laidOut(ids)) {
        return;
      }
      _show(ids);
    });
  }

  void _show(List<String> ids) {
    _hide();
    final List<MapEntry<String, UiCoachSpot>> spots = resolve(ids);
    final BuildContext? context = _context;
    if (spots.isEmpty || context == null) {
      return;
    }
    final MapEntry<String, UiCoachSpot> first = spots.first;
    final UiCoachLabel label = first.value.label.isEmpty ? _label ?? const UiCoachLabel() : first.value.label;
    final OverlayState overlay = Overlay.of(context);
    final CapturedThemes themes = InheritedTheme.capture(from: context, to: overlay.context);
    final OverlayEntry entry = OverlayEntry(
      builder: (BuildContext _) => themes.wrap(
        UiCoachLayer(
          spots: resolve(ids),
          label: label,
          onTap: (String id) => _tappedSpot(id, ids),
          onSkip: first.value.onSkip == null ? null : () => _skipped(first.key),
          onMiss: (Offset where) => _missed(ids, where),
        ),
      ),
    );
    _showing = entry;
    overlay.insert(entry);
    _watchHole(ids);
    final UiCoachSpot spot = first.value;
    if (spot.input) {
      _focusField(spot, keyboard: false);
    }
  }

  /// The hole was tapped: run the spot's own event, which the shade swallowed.
  void _tappedSpot(String id, List<String> ids) {
    final UiCoachSpot? spot = _first(<String>[id]);
    _hide();
    if (spot != null && spot.step) {
      _restingOn = spot;
    } else {
      _armed = const <String>[];
      _returnTo = ids;
    }
    if (spot == null) {
      return;
    }
    if (spot.input) {
      _focusField(spot, keyboard: true);
      return;
    }
    spot.onTap?.call();
  }

  void _skipped(String id) {
    final UiCoachSpot? spot = _first(<String>[id]);
    _hide();
    if (spot == null) {
      return;
    }
    if (spot.step) {
      _restingOn = spot;
    }
    spot.onSkip?.call();
  }

  /// The shade was tapped: put it away so the screen can be looked at. The
  /// step stays armed. In a dialog there is nothing else to look at, so the
  /// hint stays.
  void _missed(List<String> ids, Offset where) {
    // A way out the file allows from any step, such as Back, is let through.
    for (final UiCoachSpot spot in _spots.values) {
      if (spot.through && (spot.box?.contains(where) ?? false)) {
        _hide();
        spot.onTap?.call();
        return;
      }
    }
    final BuildContext? seat = _first(ids)?.key.currentContext;
    if (seat != null && uiCoachDialogCard(seat) != null) {
      return;
    }
    _hide();
  }

  bool _current(List<String> ids) => _mounted && identical(_armed, ids);

  /// Waits up to 30 frames for one of [ids] to be built.
  Future<bool> _awaitSpot(List<String> ids) async {
    for (int frame = 0; frame < 30; frame++) {
      if (!_current(ids)) {
        return false;
      }
      if (resolve(ids).isNotEmpty) {
        return true;
      }
      SchedulerBinding.instance.ensureVisualUpdate();
      await SchedulerBinding.instance.endOfFrame;
    }
    return false;
  }

  Future<void> _reveal(UiCoachSpot? spot) async {
    final BuildContext? seat = spot?.key.currentContext;
    if (seat == null) {
      return;
    }
    await Scrollable.ensureVisible(seat, alignment: 0.25, duration: const Duration(milliseconds: 260), curve: Curves.easeInOut);
  }

  /// Whether the first of [ids] is laid out and on the screen.
  bool _laidOut(List<String> ids) {
    final Rect? hole = _first(ids)?.box;
    final BuildContext? context = _context;
    if (hole == null || context == null || !context.mounted) {
      return false;
    }
    return hole.overlaps(Offset.zero & MediaQuery.sizeOf(context));
  }

  Future<void> _keyboardGone() async {
    for (int frame = 0; frame < 24 && _typing; frame++) {
      await SchedulerBinding.instance.endOfFrame;
    }
  }

  /// Whether the first of [ids] is on the route in front: the screen, or a
  /// dialog the step opened. Never the screen behind something.
  bool _reachable(List<String> ids) {
    if (_onTop) {
      return true;
    }
    final BuildContext? seat = _first(ids)?.key.currentContext;
    return seat != null && (ModalRoute.of(seat)?.isCurrent ?? false);
  }

  void _hide() {
    _holeWatch?.cancel();
    _holeWatch = null;
    final OverlayEntry? entry = _showing;
    _showing = null;
    if (entry != null) {
      if (entry.mounted) {
        entry.remove();
      }
      entry.dispose();
    }
  }

  /// When the spot moves -- a tap set off a scroll -- the step is pointed
  /// again from where it now is; when it is gone, the shade goes.
  void _watchHole(List<String> ids) {
    _holeWatch?.cancel();
    final Rect? shown = _first(ids)?.box;
    final UiCoachSpot? shownSpot = _first(ids);
    _holeWatch = Timer.periodic(const Duration(milliseconds: 200), (Timer watch) {
      if (!_mounted || _showing == null) {
        watch.cancel();
        return;
      }
      final UiCoachSpot? spot = _first(ids);
      final Rect? now = spot?.box;
      if (now == null) {
        _hide();
        return;
      }
      if (now == shown || !identical(spot, shownSpot)) {
        return;
      }
      watch.cancel();
      if (_armed.isNotEmpty) {
        _pointAt(_armed);
      }
    });
  }
}

/// Gives a [UiCoach] the screen it points over: the context its shade and
/// keyboard checks are taken from, the route it watches come and go, and the
/// taps that bring a hint back.
class UiCoachHost extends StatefulWidget {
  const UiCoachHost({super.key, required this.coach, required this.child});

  final UiCoach coach;
  final Widget child;

  @override
  State<UiCoachHost> createState() => _UiCoachHostState();
}

class _UiCoachHostState extends State<UiCoachHost> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.coach._context = context;
    // Depends on the route, so a sheet going up or coming down lands here.
    ModalRoute.of(context);
    widget.coach._routeChanged();
  }

  @override
  void didUpdateWidget(UiCoachHost old) {
    super.didUpdateWidget(old);
    if (!identical(old.coach, widget.coach)) {
      if (identical(old.coach._context, context)) {
        old.coach._context = null;
      }
      widget.coach._context = context;
    }
  }

  @override
  void dispose() {
    if (identical(widget.coach._context, context)) {
      widget.coach._hide();
      widget.coach._context = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(onPointerUp: widget.coach._tapped, child: widget.child);
}

class _Step {
  const _Step(this.key, this.from, this.coach);

  final String key;
  final Object? from;

  /// What the coach was pointing at when the step was taken.
  final List<String> coach;
}

class _Verdict {
  const _Verdict(this.verdict, this.passed, this.saved);

  final String verdict;
  final bool passed;
  final String? saved;
}
