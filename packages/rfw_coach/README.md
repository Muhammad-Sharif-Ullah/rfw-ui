# rfw_coach

Coach marks, walkthrough steps and Back for [rfw_ui](../rfw_ui) screens,
written entirely in the remote file. An add-on of the kit:

```dart
runtime.update(uiLibraryName, createUiWidgets(addons: const <UiAddon>[UiCoachAddon()]));
```

- **Widgets**: `CoachTarget` (a spot the coach can point at) and `CoachLabel`
  (the label its hints wear).
- **Actions**: `ui.coach`, `ui.coachNext`, `ui.step`, `ui.undo`; and `ui.check`
  taken over, so a free-text verdict waits until the field is finished.
- **Catalog**: `catalog.json` (`coachCatalog()`) for the studio's hover and
  completion, in the shape of the kit's own.

See [doc/coach.md](doc/coach.md). After changing a widget or action:

```sh
UPDATE_CATALOG=1 flutter test test/catalog_test.dart
```
