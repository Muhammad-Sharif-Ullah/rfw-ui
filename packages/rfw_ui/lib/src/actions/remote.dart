import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:rfw/rfw.dart';

import '../library.dart';
import '../runtime/runtime.dart';
import '../widgets/scope.dart';
import 'actions.dart';
import 'addon.dart';
import 'store.dart';

/// Lets the app fire an event into a [UiRemoteWidget], as if its screen had fired it.
///
/// Hand one to [UiRemoteWidget.controller]. The phone's Back button, say, can
/// then do what the screen's own Back button does:
/// `controller.fire('ui.undo', {'else': 'nav.back'})`. An argument that is an
/// event may be given as its name.
class UiRemoteController {
  _UiRemoteWidgetState? _state;

  /// Whether a [UiRemoteWidget] holds this controller now.
  bool get attached => _state != null;

  /// Dispatches [name] with [args] through the screen's add-ons, the kit and
  /// `onEvent`, exactly as an event fired by the screen's root remote widget
  /// (depth 0, the screen's own UiScope). False when no UiRemoteWidget is
  /// attached, or its screen is not built yet.
  bool fire(String name, [DynamicMap args = const <String, Object?>{}]) => _state?._fire(name, args) ?? false;
}

/// A [RemoteWidget] whose `ui.*` events work: dialogs, sheets, snack bars,
/// pickers, `ui.set` into its data, `ui.themeMode`.
///
/// Use it where you would use RemoteWidget. Every event that is not `ui.*`
/// reaches [onEvent] exactly as RemoteWidget would deliver it, so an app's
/// own event handling does not change.
///
/// The add-ons of the `ui` library ([UiAddon]) each open one session when
/// this is first built, from the library the runtime holds then; a later
/// swap of the library or the runtime does not reopen them.
class UiRemoteWidget extends StatefulWidget {
  const UiRemoteWidget({
    super.key,
    required this.runtime,
    required this.data,
    required this.widget,
    this.onEvent,
    this.store,
    this.controller,
  });

  final Runtime runtime;
  final DynamicContent data;
  final FullyQualifiedWidgetName widget;
  final UiEventHandler? onEvent;

  /// Where `ui.set` writes. Pass one to seed values or read them back; one is
  /// made over [data] otherwise.
  final UiStore? store;

  /// Lets the app fire events into this screen. One controller serves one
  /// UiRemoteWidget at a time; the last to take it holds it.
  final UiRemoteController? controller;

  @override
  State<UiRemoteWidget> createState() => _UiRemoteWidgetState();
}

class _UiRemoteWidgetState extends State<UiRemoteWidget> {
  /// What the add-ons of the `ui` library keep for this screen and its
  /// dialogs: opened once, and kept across a new dispatcher.
  late final UiAddonScreen _screen;
  late final List<UiAddonSession> _sessions;

  late UiActions _actions;

  /// The screen's own tree, where [UiRemoteController.fire] dispatches from.
  final GlobalKey<_UiHostState> _host = GlobalKey<_UiHostState>();

  /// `ui.after`'s waits and the saving marks, dropped with the screen.
  final Set<Timer> _waits = <Timer>{};

  UiActions _create(UiStore store) => UiActions(
    runtime: widget.runtime,
    library: widget.widget.library,
    store: store,
    sessions: _sessions,
    wait: _wait,
    // Read through the widget, so a new handler takes effect without a new
    // dispatcher -- and without forgetting what ui.set has written.
    onEvent: (String name, DynamicMap args) => widget.onEvent?.call(name, args),
  )..modalBuilder = _prepareModal;

  void _wait(Duration delay, VoidCallback run) {
    late final Timer wait;
    wait = Timer(delay, () {
      _waits.remove(wait);
      run();
    });
    _waits.add(wait);
  }

  /// Where dialogs and sheets are built: a runtime of their own, holding the
  /// screen's libraries and one more per modal depth.
  ///
  /// Registering a library makes every remote widget of a runtime rebuild. On
  /// the screen's runtime that is the whole screen, behind the dialog, every
  /// time one opens -- 100 ms over a screen of 300 cards, against 5 for a
  /// dialog in plain Flutter (doc/performance.md). Here it is only the dialogs.
  Runtime? _modals;

  @override
  void initState() {
    super.initState();
    widget.runtime.addListener(_syncModals);
    final UiStore store = widget.store ?? UiStore(widget.data);
    _screen = UiAddonScreen(store: store, page: widget.widget.toString());
    final WidgetLibrary? kit = widget.runtime.libraries[uiLibraryName];
    _sessions = List<UiAddonSession>.unmodifiable(<UiAddonSession>[
      if (kit is UiWidgetLibrary)
        for (final UiAddon addon in kit.addons) addon.open(_screen),
    ]);
    _actions = _create(store);
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(UiRemoteWidget old) {
    super.didUpdateWidget(old);
    if (widget.runtime != old.runtime) {
      old.runtime.removeListener(_syncModals);
      widget.runtime.addListener(_syncModals);
      _syncModals();
    }
    if (widget.runtime != old.runtime ||
        widget.data != old.data ||
        widget.store != old.store ||
        widget.widget.library != old.widget.library) {
      _actions = _create(widget.store ?? UiStore(widget.data));
    }
    _screen.update(store: _actions.store, page: widget.widget.toString());
    if (widget.controller != old.controller) {
      _detach(old.controller);
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    _detach(widget.controller);
    widget.runtime.removeListener(_syncModals);
    _modals?.dispose();
    for (final Timer wait in _waits) {
      wait.cancel();
    }
    for (final UiAddonSession session in _sessions) {
      session.dispose();
    }
    _screen.dispose();
    super.dispose();
  }

  /// Lets [controller] go, unless another UiRemoteWidget has taken it since.
  void _detach(UiRemoteController? controller) {
    if (controller != null && identical(controller._state, this)) {
      controller._state = null;
    }
  }

  /// What [UiRemoteController.fire] calls: false while the screen is not built.
  bool _fire(String name, DynamicMap args) {
    final _UiHostState? host = _host.currentState;
    if (host == null || !host.mounted) {
      return false;
    }
    host.fire(name, args);
    return true;
  }

  /// Gives the modals' runtime every library the screen's has, so a dialog
  /// sees the same widgets -- and an edit to them -- that the screen does.
  void _syncModals() {
    final Runtime? modals = _modals;
    if (modals == null) {
      return;
    }
    final Map<LibraryName, WidgetLibrary> held = modals.libraries;
    for (final MapEntry<LibraryName, WidgetLibrary> entry in widget.runtime.libraries.entries) {
      if (!identical(held[entry.key], entry.value)) {
        modals.update(entry.key, entry.value);
      }
    }
  }

  /// A one-widget library per modal depth -- `ui.modal.0` for a dialog opened
  /// from the screen, `ui.modal.1` for one opened from that dialog -- calling
  /// the named widget with its args. Reusing a name per depth keeps the
  /// runtime from collecting a library for every dialog ever opened.
  WidgetBuilder _prepareModal(String name, DynamicMap args, int depth, UiScopeData? opener) {
    final LibraryName library = LibraryName(<String>['ui', 'modal', '$depth']);
    final bool fresh = _modals == null;
    // The screen's kind of runtime, so a dialog builds as the screen does.
    final Runtime runtime = _modals ??= widget.runtime is UiRuntime ? UiRuntime() : Runtime();
    if (fresh) {
      _syncModals();
    }
    runtime.update(
      library,
      RemoteWidgetLibrary(
        <Import>[Import(widget.widget.library)],
        <WidgetDeclaration>[WidgetDeclaration('root', null, ConstructorCall(name, args))],
      ),
    );
    final UiActions actions = _actions;
    final DynamicContent data = widget.data;
    return (BuildContext context) => _UiHost(
      actions: actions,
      depth: depth + 1,
      opener: opener,
      runtime: runtime,
      data: data,
      widget: FullyQualifiedWidgetName(library, 'root'),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget screen = _UiHost(
      key: _host,
      actions: _actions,
      depth: 0,
      runtime: widget.runtime,
      data: widget.data,
      widget: widget.widget,
    );
    for (final UiAddonSession session in _sessions) {
      screen = session.wrap(screen);
    }
    return screen;
  }
}

/// One remote tree -- the screen, or a modal -- with its events dispatched
/// from its own context, so `ui.pop` pops the route it is in, and its own
/// [UiScope], so its keys are its own.
class _UiHost extends StatefulWidget {
  const _UiHost({
    super.key,
    required this.actions,
    required this.depth,
    this.opener,
    required this.runtime,
    required this.data,
    required this.widget,
  });

  final UiActions actions;
  final int depth;

  /// The tree that opened this one, for a modal.
  final UiScopeData? opener;

  final Runtime runtime;
  final DynamicContent data;
  final FullyQualifiedWidgetName widget;

  @override
  State<_UiHost> createState() => _UiHostState();
}

class _UiHostState extends State<_UiHost> {
  // Held for the life of the tree: every key in it is equal by this object,
  // so a new one would be a new key for every widget, and a fresh state.
  // The screen's holds the add-ons' sessions; a dialog's finds them through
  // its opener.
  late final UiScopeData _scope = UiScopeData(
    parent: widget.opener,
    sessions: widget.opener == null ? widget.actions.sessions : const <UiAddonSession>[],
  );

  /// Dispatches [name] as if this tree's remote widget had fired it.
  void fire(String name, DynamicMap args) => widget.actions.dispatch(context, name, args, depth: widget.depth, scope: _scope);

  @override
  Widget build(BuildContext context) => UiScope(
    data: _scope,
    child: RemoteWidget(
      runtime: widget.runtime,
      data: widget.data,
      widget: widget.widget,
      onEvent: fire,
    ),
  );
}
