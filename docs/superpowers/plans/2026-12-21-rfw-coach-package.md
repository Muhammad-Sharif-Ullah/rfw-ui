# rfw_coach package Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move the coach out of `rfw_ui` into `packages/rfw_coach`, plugged in through a general add-on hook, with no change to page text or lesson behaviour.

**Architecture:** `rfw_ui` gets `UiAddon` (widgets + catalog entries + a per-screen `UiAddonSession` that observes/handles events and wraps the screen). Apps register add-ons once, in `createUiWidgets(addons: ...)`; `UiRemoteWidget` reads them from the runtime's `ui` library. `ui.after`/`ui.filter`/`ui.check` become plain kit actions; `rfw_coach` is the first add-on and takes `ui.check` over when installed.

**Tech Stack:** Flutter/Dart, rfw fork (`packages/rfw`), flutter_test.

**Spec:** `docs/superpowers/specs/2026-12-21-rfw-coach-package-design.md`

## Global Constraints

- Event and widget names unchanged: `ui.coach`, `ui.coachNext`, `ui.step`, `ui.undo`, `ui.after`, `ui.check`, `ui.filter`, `CoachTarget`, `CoachLabel`. Every argument keeps its name and meaning.
- `rfw_ui` must not import or mention `rfw_coach`/coach (grep `-i coach` in `packages/rfw_ui/lib` returns nothing at the end).
- `rfw_coach` imports only `package:rfw_ui/rfw_ui.dart` and `package:rfw/rfw.dart`, never `rfw_ui/src`.
- `rfw_coach/pubspec.yaml`: `publish_to: none`, `rfw_ui: {path: ../rfw_ui}`, `rfw: {path: ../rfw}`, same SDK constraint and dev deps as `rfw_ui`.
- Format only touched files with `dart format <paths>`; never `--line-length`/`-l`, never a whole folder. `rfw_ui` has its own `analysis_options.yaml`; copy it to `rfw_coach`.
- Branch `refactor/rfw-coach-package`. Commits allowed on this branch; no `Co-Authored-By` line. Push only at the end, after Task 4.

## Review Focus

1. A coach step pointing at a `CoachTarget` inside an open dialog still finds it (per-screen session lookup through `UiScopeData` parents) — owned by Task 3, test `ui.coach finds a CoachTarget inside a dialog`.
2. A screen with no add-ons: `CoachTarget` is an unknown widget, every other kit action works — Task 1 test `no add-ons: kit actions run, unknown events reach onEvent`.
3. Add-on handling order: `observe` runs for every add-on before any `handle`, and the first `handle` returning true wins — Task 1 test `add-on observes every event and may take one`.
4. `ui.check` free text without the coach writes its verdict at once — Task 1 test `ui.check free text writes its verdict without a coach`.
5. A page change keeps the session (steps survive moving between a lesson's pages, keyed by page) — Task 3 test `ui.undo after a page change undoes that page's steps`.

---

### Task 1: The add-on hook, and the kit's own after/filter/check

**Files:**
- Create: `packages/rfw_ui/lib/src/actions/addon.dart`
- Create: `packages/rfw_ui/lib/src/actions/form_actions.dart` (`ui.after`, `ui.filter`, `ui.check` bodies, moved out of `coach.dart`; `ui.check` without hold/advance)
- Rename: `packages/rfw_ui/lib/src/actions/coach_rules.dart` → `check_rules.dart` (content unchanged; exports `uiCheckFixedLength`, `uiCheckMask`, `uiCheckPasses`)
- Modify: `actions.dart` (drop `coach` field/import, call add-ons, `ui.after/filter/check` via `form_actions.dart`, keep their `UiAction` catalog entries; move the four coach `UiAction` entries out to Task 2), `remote.dart`, `widgets/scope.dart`, `library.dart`, `widgets/spec.dart`, `lib/rfw_ui.dart`, `catalog.json`, `CHANGELOG.md`, `doc/README.md`
- Delete from rfw_ui (moved in Task 2): `actions/coach.dart`, `actions/coach_overlay.dart`, `widgets/coach.dart`, `doc/coach.md`, `test/coach_actions_test.dart`
- Test: `packages/rfw_ui/test/addon_test.dart`, `packages/rfw_ui/test/form_actions_test.dart` (the after/filter/check tests from `coach_actions_test.dart`, lines 73–93, 130–269, harness without coach)

**Interfaces — Produces (exact, Task 2 codes against these):**

```dart
/// A package or app plugging its own actions and widgets into every screen.
abstract class UiAddon {
  const UiAddon();
  /// Added to the `ui` library by createUiWidgets(addons:).
  List<UiWidget> get widgets => const <UiWidget>[];
  /// Catalog entries for the events this add-on takes.
  List<UiAction> get actions => const <UiAction>[];
  /// One per UiRemoteWidget, for its life (dialogs share it).
  UiAddonSession open(UiAddonScreen screen);
}

class UiAddonScreen {            // made by UiRemoteWidget
  UiStore get store;
  String get page;               // widget.widget.toString(); updated on didUpdateWidget
  Listenable get pageChanges;    // notifies when page changes
}

abstract class UiAddonSession {
  /// Every event, every add-on, before any handle(). Read state here first.
  void observe(UiAddonEvent event) {}
  /// True when taken; the kit and later add-ons then skip it.
  bool handle(UiAddonEvent event) => false;
  /// Wraps the screen (not dialogs), e.g. an overlay host.
  Widget wrap(Widget screen) => screen;
  void dispose() {}
}

class UiAddonEvent {
  BuildContext get context; String get name; DynamicMap get args;
  /// Fires an event written as an argument (EventHandler, name, or list), through the same dispatch.
  void fire(Object? handler);
}

// scope.dart: replaces UiScopeData.coach
T? UiScopeData.session<T extends UiAddonSession>()   // walks parent chain to the screen's sessions
// library.dart
UiWidgetLibrary createUiWidgets({List<UiAddon> addons = const <UiAddon>[]})
List<UiAddon> UiWidgetLibrary.addons
// spec.dart: UiGroup.coach removed; UiWidget gains `String? section` — when set, toJson writes it as 'group'.
// form_actions.dart: UiAction catalog entries stay in uiActions
void uiAfter(UiStore store, DynamicMap args, void Function(Duration, VoidCallback) wait)
void uiFilter(UiStore store, DynamicMap args)
bool uiCheckWrite(UiStore store, DynamicMap args)   // masks, writes value, months→years; returns passed
```

Kit `ui.check` = `uiCheckWrite` then, when `ok` is a non-empty string, `store.set(ok, passed)` at once (free text too); `saved` marks: `saving` → 700 ms `saved` → 2200 ms `''` (move `_save` here as `uiSaveMark`). `ui.after` waits are timers owned by `_UiRemoteWidgetState`, cancelled in `dispose`.

- [ ] **Step 1:** Write `test/addon_test.dart`: `add-on observes every event and may take one` (two fake add-ons: both observe `ui.set` and `app.x`; first `handle` true for `app.x` → onEvent never sees `app.x`, second's handle not called); `add-on widgets join the ui library and find their session from a dialog` (fake widget reads `UiScope.maybeOf(ctx)!.session<_Fake>()` inside `ui.dialog`, non-null and identical to screen's); `add-on wrap surrounds the screen once`; `session disposed with the screen`; `no add-ons: kit actions run, unknown events reach onEvent`.
- [ ] **Step 2:** Move after/filter/check tests to `test/form_actions_test.dart`; add `ui.check free text writes its verdict without a coach` (`rule: "name"`, value `"Jo"`, `ok: "f.ok"` → `f.ok == true` after one pump).
- [ ] **Step 3:** `cd packages/rfw_ui && flutter test test/addon_test.dart test/form_actions_test.dart` → FAIL (no `UiAddon`).
- [ ] **Step 4:** Implement the interfaces above; delete the coach files listed; update exports in `lib/rfw_ui.dart` (export `addon.dart`, `form_actions.dart` public names, `check_rules.dart`; drop coach exports).
- [ ] **Step 5:** `flutter test` (whole rfw_ui) → all pass; `UPDATE_CATALOG=1 flutter test test/catalog_export_test.dart` then `flutter test test/catalog_export_test.dart` → pass; `grep -ri coach lib` → nothing; `flutter analyze` → no issues.
- [ ] **Step 6:** Commit `refactor(rfw_ui): add-on hook; after, filter and check are kit actions; coach removed`.

### Task 2: packages/rfw_coach

**Files:**
- Create: `packages/rfw_coach/{pubspec.yaml,analysis_options.yaml,README.md,CHANGELOG.md,catalog.json}`, `lib/rfw_coach.dart`, `lib/src/coach.dart` (from rfw_ui `actions/coach.dart`, minus after/filter; `check` keeps hold/advance and calls `uiCheckWrite`/`uiSaveMark`), `lib/src/coach_overlay.dart` (moved as is), `lib/src/widgets.dart` (from `widgets/coach.dart`; lookup via `UiScope.maybeOf(ctx)?.session<UiCoachSession>()?.coach`), `lib/src/addon.dart`, `lib/src/catalog.dart`, `doc/coach.md` (moved; add a "Install" section), `test/coach_test.dart`, `test/catalog_test.dart`, `test/flutter_test_config.dart` (copy rfw_ui's)
- Modify: repo `README.md` (list the package)

**Interfaces:**
- Consumes: Task 1 block.
- Produces: `class UiCoachAddon extends UiAddon` (const ctor; `widgets` = CoachTarget, CoachLabel with `section: 'coach'`; `actions` = `ui.coach`, `ui.coachNext`, `ui.step`, `ui.undo` entries moved verbatim); `class UiCoachSession extends UiAddonSession { UiCoach get coach; }`; `Map<String, Object?> coachCatalog()` → `{'library': 'ui', 'version': 1, 'widgets': [...], 'actions': [...]}`; exports `UiCoach, UiCoachHost, UiCoachLabel, UiCoachSpot, UiCoachAddon, UiCoachSession, coachCatalog`.
- Session behaviour: `observe` = today's `pointedAt = coach.armed; coach.heard(name)`; `handle` takes `ui.coach`, `ui.coachNext`, `ui.step` (with that pointedAt), `ui.undo` (`event.fire(args['else'])` when nothing to undo), `ui.check`; `wrap` = `UiCoachHost`; `coach.page` follows `screen.pageChanges`; `dispose` disposes the coach.

- [ ] **Step 1:** Move the coach tests (coach_actions_test.dart 94–129, 270–end) into `test/coach_test.dart`, harness `createUiWidgets(addons: const <UiAddon>[UiCoachAddon()])`; add `ui.coach finds a CoachTarget inside a dialog`, `ui.undo after a page change undoes that page's steps`, `ui.check free text holds its verdict until ui.coachNext while a step is armed`. `test/catalog_test.dart`: `catalog.json` equals `coachCatalog()` (`UPDATE_CATALOG=1` rewrites it).
- [ ] **Step 2:** `cd packages/rfw_coach && flutter pub get && flutter test` → FAIL.
- [ ] **Step 3:** Implement; `UPDATE_CATALOG=1 flutter test test/catalog_test.dart`.
- [ ] **Step 4:** `flutter test` → pass; `flutter analyze` → no issues; `grep -rn "rfw_ui/src" lib` → nothing.
- [ ] **Step 5:** Commit `feat(rfw_coach): the coach as an add-on package`.

### Task 3: Portal studio and editor use rfw_coach (ally-devportal, uncommitted)

**Files (ally-devportal, branch `feat/rfw-coach-addon` from `main`):** `studio/pubspec.yaml` (rfw_coach git dep, same ref), `studio/lib/src/simulate.dart:89`, `studio/lib/src/source_view.dart:69` (`createUiWidgets(addons: const <UiAddon>[UiCoachAddon()])`), `Makefile` (`RFW_UI_REF`, also copy `packages/rfw_coach/catalog.json` → `frontend/src/lib/editor/coach-catalog.json`), `frontend/src/lib/editor/catalog.ts` (merge widgets/actions of both), its test.

- [ ] **Step 1:** Point refs at the pushed branch head (push happens here, after Tasks 1–2 pass).
- [ ] **Step 2:** catalog.ts test: `CoachTarget` and `ui.coach` are known → `bun test` pass, `bun run check` 0 errors.
- [ ] **Step 3:** `make rfw-studio`, `make build`; `dart analyze lib` in studio clean.
- [ ] **Step 4:** Headless Chrome, Ally theme: menu → lesson 01 → goals → Start → coach mark shows, hole tap moves on, Back undoes a step (same script as 2026-12-21's check). Every page opens with 0 problems.
- [ ] **Step 5:** Report; no commit in ally-devportal until asked.
