import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart' show internal;
import 'package:rfw/rfw.dart';

import '../widgets/spec.dart';
import 'actions.dart';
import 'store.dart';

/// A package or app plugging its own actions and widgets into every screen.
///
/// Hand it to `createUiWidgets(addons: [...])`: its [widgets] join the `ui`
/// library, and every [UiRemoteWidget] built over that library [open]s a
/// session of it, which hears each event its screen and dialogs fire.
abstract class UiAddon {
  const UiAddon();

  /// Added to the `ui` library by createUiWidgets(addons:).
  List<UiWidget> get widgets => const <UiWidget>[];

  /// Catalog entries for the events this add-on takes.
  List<UiAction> get actions => const <UiAction>[];

  /// One per UiRemoteWidget, for its life (dialogs share it).
  UiAddonSession open(UiAddonScreen screen);
}

/// The screen a session belongs to, as [UiRemoteWidget] keeps it.
class UiAddonScreen {
  UiAddonScreen({required UiStore store, required String page}) : _held = store, _page = ValueNotifier<String>(page);

  UiStore _held;
  final ValueNotifier<String> _page;

  /// Where the screen's `ui.set` writes. Read it each time: the screen may
  /// replace it (a new `store` or `data`), and nothing is notified when it does.
  UiStore get store => _held;

  /// The remote widget the screen shows: `main:root`.
  String get page => _page.value;

  /// Notifies when [page] changes. It notifies from inside [UiRemoteWidget]'s
  /// build (`didUpdateWidget`), so a listener must not call `setState` or
  /// `markNeedsBuild` synchronously: reset plain fields, or defer anything that
  /// rebuilds to after the frame.
  Listenable get pageChanges => _page;

  /// Called by [UiRemoteWidget] when it is handed a new store or widget.
  @internal
  void update({UiStore? store, String? page}) {
    _held = store ?? _held;
    _page.value = page ?? _page.value;
  }

  /// Called by [UiRemoteWidget] when the screen goes.
  @internal
  void dispose() => _page.dispose();
}

/// What one add-on keeps for one screen.
abstract class UiAddonSession {
  /// Every event, every add-on, before any handle(). Read state here first.
  void observe(UiAddonEvent event) {}

  /// True when taken; the kit and later add-ons then skip it.
  bool handle(UiAddonEvent event) => false;

  /// Wraps the screen (not dialogs), e.g. an overlay host.
  Widget wrap(Widget screen) => screen;

  void dispose() {}
}

/// One event fired from a screen or one of its dialogs.
class UiAddonEvent {
  UiAddonEvent(this.context, this.name, this.args, {required void Function(Object? handler) fire}) : _fireHandler = fire;

  /// Where it was fired from.
  final BuildContext context;
  final String name;
  final DynamicMap args;
  final void Function(Object? handler) _fireHandler;

  /// Fires an event written as an argument (EventHandler, name, or list), through the same dispatch.
  void fire(Object? handler) => _fireHandler(handler);
}
