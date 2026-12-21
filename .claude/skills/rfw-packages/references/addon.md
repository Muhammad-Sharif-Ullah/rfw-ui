# Writing an add-on package

`packages/rfw_coach` is the model. Copy its layout; read its `lib/src/addon.dart` first.

```
packages/rfw_<feature>/
  pubspec.yaml  analysis_options.yaml  README.md  CHANGELOG.md  catalog.json
  doc/<feature>.md
  lib/rfw_<feature>.dart          # exports only: the addon, its session, catalog fn
  lib/src/addon.dart              # UiAddon + UiAddonSession
  lib/src/widgets.dart            # List<UiWidget>
  lib/src/catalog.dart            # <feature>Catalog()
  test/flutter_test_config.dart   # copied from rfw_coach (leak tracker)
  test/catalog_test.dart          # copied from rfw_coach, function renamed
  test/<feature>_test.dart
```

## 1. pubspec.yaml

Same SDK and dev deps as `rfw_coach`; path deps on the siblings; never published:

```yaml
name: rfw_<feature>
description: "..."
version: 0.1.0
publish_to: "none"

environment:
  sdk: ^3.13.3

dependencies:
  flutter:
    sdk: flutter
  rfw:
    path: ../rfw
  rfw_ui:
    path: ../rfw_ui

dev_dependencies:
  flutter_test:
    sdk: flutter
  leak_tracker_flutter_testing: any
  leak_tracker: any
  flutter_lints: ^6.0.0
```

`analysis_options.yaml`: `include: package:flutter_lints/flutter.yaml`, excluding `build/**`.

## 2. The add-on and its session

```dart
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:rfw/rfw.dart';
import 'package:rfw_ui/rfw_ui.dart';   // never package:rfw_ui/src/...

class UiTourAddon extends UiAddon {
  const UiTourAddon();

  @override
  List<UiWidget> get widgets => tourWidgets;     // join the `ui` library

  @override
  List<UiAction> get actions => tourActions;     // catalog entries for its events

  @override
  UiTourSession open(UiAddonScreen screen) => UiTourSession(screen);  // one per UiRemoteWidget
}

class UiTourSession extends UiAddonSession {
  UiTourSession(this._screen) {
    _screen.pageChanges.addListener(_onPage);    // page = `main:root`, changes when the screen swaps widget
  }

  final UiAddonScreen _screen;                   // keep the screen, not its store
  Timer? _timer;

  void _onPage() { /* reset per-page state */ }

  @override
  void observe(UiAddonEvent event) {
    // Every event, every add-on, before any handle(). Read state here; take nothing.
  }

  @override
  bool handle(UiAddonEvent event) {
    switch (event.name) {
      case 'tour.next':
        _screen.store.set('tour.step', event.args['step']);   // read .store each time
      case 'tour.end':
        event.fire(event.args['then']);   // an argument event: `then: event "nav.back" {}`, a name, or a list
      default:
        return false;                     // not ours: later add-ons, then the kit; names it doesn't know reach onEvent
    }
    return true;                          // taken: nothing else sees it
  }

  @override
  Widget wrap(Widget screen) => screen;  // e.g. an overlay host; wraps the screen, not dialogs

  @override
  void dispose() {
    _screen.pageChanges.removeListener(_onPage);
    _timer?.cancel();                    // every timer, listener and notifier you made
  }
}
```

Points that matter:

- **Order.** All sessions `observe` first, then `handle` in the `addons` order the app passed; the
  first `true` wins, before the kit's own `ui.*` switch. Taking a kit name (as `rfw_coach` takes
  `ui.check`) overrides the kit for that event — do it only on purpose and document it.
- **Event names.** New add-ons use a prefix of their own (`tour.*`, an app's `app.*`). Don't invent
  new `ui.*` names outside `rfw_ui`; the coach's `ui.coach`/`ui.step`/`ui.undo` keep their names
  only because pages already use them.
- **One session per screen.** A `UiRemoteWidget` opens one session per add-on when first built;
  its dialogs and sheets share it.
- **From a widget or a dialog**, find the session through the scope (as `rfw_coach/lib/src/widgets.dart`):
  `UiScope.maybeOf(context)?.session<UiTourSession>()` — null under a plain `RemoteWidget` or
  when the add-on isn't installed; the widget must then still render (e.g. just its child).
- **Page changes.** `pageChanges` notifies from inside the host's build (`didUpdateWidget`), so
  a listener must not call `setState`/`markNeedsBuild` synchronously: reset plain fields, or
  defer anything that rebuilds to after the frame (`SchedulerBinding.instance.addPostFrameCallback`).
- **Store.** `UiAddonScreen.store` may be replaced (new `store`/`data`) with no notification:
  never cache it in a field.

## 3. Widgets

```dart
final List<UiWidget> tourWidgets = <UiWidget>[
  UiWidget(
    'TourSpot',                    // unique across the kit and every add-on (createUiWidgets asserts)
    group: UiGroup.layout,         // a kit group is required…
    section: 'tour',               // …but the catalog files it under this heading instead
    doc: 'What it is, and how it behaves without the add-on installed.',
    params: <UiParam>[UiParam('id', 'String', doc: '...'), UiParam('child', 'Widget')],
    build: (UiArgs a) => ...,
  ),
];
```

## 4. Catalog

`lib/src/catalog.dart`, in the shape of the kit's `uiCatalog()` so an editor can merge it:

```dart
Map<String, Object?> tourCatalog() => <String, Object?>{
  'library': uiLibraryName.toString(),
  'version': 1,
  'widgets': <Map<String, Object?>>[for (final UiWidget w in tourWidgets) w.toJson()],
  'actions': <Map<String, Object?>>[for (final UiAction a in tourActions) a.toJson()],
};
```

Each `UiAction('tour.next', doc: ..., params: [...], example: '...')`. Copy
`rfw_coach/test/catalog_test.dart` with `coachCatalog()` → `tourCatalog()`, then:

```sh
cd packages/rfw_tour
UPDATE_CATALOG=1 flutter test test/catalog_test.dart   # write catalog.json
flutter test && flutter analyze                       # confirm
```

## 5. Tests

Pump a real screen with the add-on installed, as `rfw_coach/test/coach_test.dart` `_pump` does:
`createUiRuntime()..update(uiLibraryName, createUiWidgets(addons: const <UiAddon>[UiTourAddon()]))`,
a `UiRemoteWidget` with an `onEvent` that records events, and assert on the store and the
recorded events. Include: the session is disposed with the screen (leak tracker), a non-`ui.*`
event it does not take reaches `onEvent`, and the dialog path finds the same session.

## 6. Wire it up

- Repo `README.md`: one bullet for the package.
- Its `README.md`, `doc/<feature>.md`, `CHANGELOG.md` (`## Unreleased`).
- Consumers: add the git dep at the same ref as `rfw`/`rfw_ui`, pass the addon to
  `createUiWidgets` and `checkUiLibrary`, and copy its `catalog.json` into the DevPortal editor.
