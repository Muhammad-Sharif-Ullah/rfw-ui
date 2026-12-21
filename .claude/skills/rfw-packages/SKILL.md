---
name: rfw-packages
description: Use when making any change in the rfw-ui repository (packages/rfw, rfw_ui, rfw_coach, rfw_theme) — adding or changing a widget, a ui.* action or an add-on package, deciding which package code belongs in, regenerating catalog.json, or bumping the rfw-ui ref in a consuming app such as the asg app or the Ally DevPortal studio.
---

# rfw-ui packages

## The rule

**Every package owns one domain, so changing one never touches another.**
A coach fix is a change to `rfw_coach`, never to `rfw_ui`. If a change would
make two packages move together, the code is in the wrong place.

| Package | Owns | Never holds |
|---|---|---|
| `packages/rfw` | Our fork of rfw 1.1.4: the runtime only. Every change listed with its reason in `PATCHES.md`. | Widgets, actions, anything of ours that could live outside rfw |
| `packages/rfw_ui` | Widgets the `ui` library adds, theme tokens and theme decoding (for now), the **common** actions every screen needs, and the general add-on hook (`UiAddon`) | Anything feature-specific (no coach, no lesson, no app word) |
| `packages/rfw_coach` | Coach marks, steps, Back: `CoachTarget`, `CoachLabel`, `ui.coach`, `ui.coachNext`, `ui.step`, `ui.undo`, and its takeover of `ui.check` | Anything another feature would use |
| `packages/rfw_theme` | Legacy theme decoding (schema v1). Not used by the consumers today | New work (see "Planned") |

The common actions in `rfw_ui` (`lib/src/actions/actions.dart`, `form_actions.dart`):
`ui.set`, `ui.toggle`, `ui.dialog`, `ui.bottomSheet`, `ui.cupertinoDialog`, `ui.cupertinoModal`,
`ui.pop`, `ui.snackBar`, `ui.pickDate`, `ui.pickDateRange`, `ui.pickTime`, `ui.focus`,
`ui.focusNext`, `ui.focusPrevious`, `ui.unfocus`, `ui.scrollTo`, `ui.copy`, `ui.haptic`,
`ui.themeMode`, `ui.after`, `ui.check`, `ui.filter`.

**Planned, not done:** theme decoding exists twice — `rfw_ui/lib/src/theme` (current, schema v2,
`decodeThemeData`, `UiThemeDocument`) and `rfw_theme` (legacy v1, `ThemeSpecModel`/`ThemeBuilder`,
unused). The intended end state is one theme package that `rfw_ui` uses. Until that job is done,
theme changes go in `rfw_ui/lib/src/theme`; do not grow `rfw_theme`.

## Where does my change go?

| I want to… | Package |
|---|---|
| Fix or speed up rfw's parser/runtime itself | `rfw` — and add a numbered entry to `PATCHES.md` (what, why, measured) |
| Add a general-purpose widget (any screen could use it) | `rfw_ui` — `UiWidget` in `lib/src/widgets/`, listed in `uiWidgets` (`lib/src/library.dart`) |
| Add a verb every screen needs (open, pick, write, focus, scroll…) | `rfw_ui` — `UiAction` in `uiActions` + a `case` in `UiActions.dispatch` |
| Change theme tokens or theme decoding | `rfw_ui/lib/src/theme` (for now) |
| Change coach marks, steps or Back | `rfw_coach` |
| Add a feature with its own widgets/actions/state (tour, quiz, award, tracking…) | **A new add-on package** `packages/rfw_<feature>`, modelled on `rfw_coach` — see `references/addon.md` |
| React to an app-only event (navigate, call an API) | The app: `onEvent` on `UiRemoteWidget`, or the app's own `UiAddon` if it needs widgets, per-screen state or to see every event |
| Fire an event into a screen from the app (system Back, a deep link) | The app: a `UiRemoteController` on `UiRemoteWidget` — `controller.fire(name, args)` dispatches as the screen would |
| Add an extension point an add-on needs | `rfw_ui/lib/src/actions/addon.dart` — only if a *second* add-on would plausibly need it. A hook shaped like one feature's internals belongs in that feature |

## How events flow

`UiActions.dispatch` (which `UiRemoteWidget` builds), for every event from a screen or its dialogs:

1. every installed session's `observe(event)`, in `addons` order;
2. every session's `handle(event)` in order — the first to return `true` takes it, nothing else runs;
3. the kit's own `switch` on `ui.*` names;
4. anything left goes to `onEvent`: a non-`ui.*` name, or a `ui.*` name the kit does not know.
   A kit action with nothing to do (no `key`, nothing to scroll to…) is swallowed by its `case`,
   not passed on; the one exception is `ui.themeMode` with no `UiTheme` above the screen.

So an app's handling through `onEvent` is unchanged by add-ons unless an add-on takes that name.

## Installing add-ons in an app

Once, where the `ui` library is registered; `UiRemoteWidget` picks the sessions up from that library:

```dart
import 'package:rfw_coach/rfw_coach.dart';
import 'package:rfw_ui/rfw_ui.dart';

final Runtime runtime = createUiRuntime()
  ..update(uiLibraryName, createUiWidgets(addons: const <UiAddon>[UiCoachAddon()]));

UiRemoteWidget(
  runtime: runtime,
  data: data,
  widget: const FullyQualifiedWidgetName(LibraryName(<String>['main']), 'root'),
  onEvent: (String name, DynamicMap args) { /* the app's own events */ },
);

// Tools that check a remote file must be told the same add-ons:
checkUiLibrary(library, text, addons: const <UiAddon>[UiCoachAddon()]);
```

Sessions open when a `UiRemoteWidget` is first built, from the library the runtime holds then; a
later swap does not reopen them. Without the add-on, its widgets are unknown and its events go to
`onEvent`.

## Consumers pin the repo

Each package is a git dependency with `path: packages/<pkg>`. `rfw_ui` and `rfw_coach` depend on
`../rfw` and `../rfw_ui` by path, which pub resolves at the **same commit** they were fetched
from — so every rfw-ui package an app lists (and its `rfw`, direct or in `dependency_overrides`)
must use the **same `ref`**, or version solving fails. A consumer tracking a branch (`ref: <branch>`)
that uses `rfw_coach` must override `rfw` and `rfw_ui` too, all at that same ref.

```yaml
  rfw_coach:
    git:
      url: https://github.com/Muhammad-Sharif-Ullah/rfw-ui.git
      ref: <same sha as rfw and rfw_ui>
      path: packages/rfw_coach
```

Bump all refs in one go (repo `README.md`):
`sed -i '' "s/ref: [0-9a-f]\{40\}/ref: $SHA/g" pubspec.yaml && flutter pub get`.

Consumers today (keep in step when bumping):
- **Ally DevPortal** (`ally-devportal`): `studio/pubspec.yaml` (`rfw_ui` dep + `rfw` in
  `dependency_overrides`) **and** `RFW_UI_REF` in the `Makefile` — the same sha. `make catalog`
  checks rfw-ui out at that ref, regenerates and copies `catalog.json`, `icons.json` and
  `theme.schema.json` into the editor. An add-on's `catalog.json` must be copied in too.
- **asg app**: `pubspec.yaml`, `rfw` and `rfw_ui` git deps at one sha.

## Rules

- **Names are a public contract.** Widget names, event names (`ui.coach`, `CoachTarget`…) and
  their argument names are used by pages already published. Never rename or remove one without
  migrating those pages; moving code between packages keeps the names.
- **Tests per package.** In the package you changed: `flutter analyze` and `flutter test`. If you
  touched `rfw_ui`, also run `rfw_coach`'s tests (it builds on the kit). Tests run under the leak
  tracker (`test/flutter_test_config.dart`): undisposed controllers fail.
- **Catalogs are generated, never hand-edited.** After changing a widget or action:
  `UPDATE_CATALOG=1 flutter test test/catalog_export_test.dart` (rfw_ui, also writes `icons.json`)
  or `UPDATE_CATALOG=1 flutter test test/catalog_test.dart` (rfw_coach); then run without the
  variable to confirm it passes. Commit the JSON with the code.
- **Imports.** Add-ons import `package:rfw_ui/rfw_ui.dart` and `package:rfw/rfw.dart` only —
  never `package:rfw_ui/src/...`. `rfw_ui` never imports an add-on.
- **Formatting.** No `page_width` is configured here, so `dart format` reflows to 80 columns.
  Never run it on whole files or folders and never pass `--line-length`/`-l`. Keep the existing
  ~132-column style by hand.
- **CHANGELOG per package**: add to `## Unreleased` of each package you changed.
- **Commits**: no `Co-Authored-By` lines.

## Common mistakes

| Mistake | Instead |
|---|---|
| Putting a feature's action, widget or state in `rfw_ui` "because the hook is there" | New add-on package; `rfw_ui` stays feature-free |
| Adding a coach-shaped (single-feature) field to `UiAddon`, `UiScopeData` or `UiActions` | Keep it in the add-on; extend the hook only for something general |
| `import 'package:rfw_ui/src/...'` from an add-on | Use what `rfw_ui.dart` exports; if something is missing, export it deliberately |
| Holding `UiAddonScreen.store` in a field at `open` | Read `screen.store` each time — the screen may replace it without notice |
| Timers, listeners or notifiers left running after the screen goes | Cancel/remove/dispose them in `UiAddonSession.dispose()` |
| An add-on widget named like a kit widget or another add-on's | Pick a unique name — `createUiWidgets` asserts on collisions |
| Handing `addons:` to `createUiWidgets` but not to `checkUiLibrary` (or the studio) | Same list everywhere |
| Bumping one consumer's ref (or only `rfw_ui`, not `rfw`) | Every rfw-ui dep in every consumer, plus DevPortal's `RFW_UI_REF` |
| Editing `catalog.json` by hand, or forgetting to regenerate it | `UPDATE_CATALOG=1 flutter test …` |
| Running `dart format lib` | Format nothing wholesale; hand-wrap at ~132 |
