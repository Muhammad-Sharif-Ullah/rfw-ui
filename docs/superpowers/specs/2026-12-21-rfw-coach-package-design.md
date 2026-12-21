# rfw_coach: the coach as its own package

Approved by Sharif, 2026-12-21.

## Why

Every package owns one area, so a change to one never touches another. The
coach (coach marks, steps and Back) was built into `rfw_ui` in `df86e5e` and
`b84f215`: about 1,650 lines plus hooks in the kit's core (`actions.dart`,
`remote.dart`, `scope.dart`, `library.dart`, `spec.dart`). A coach fix today
means a change to the UI kit. It should not.

## Goals

- `rfw_ui` holds widgets, theme tokens and the common actions (`ui.set`,
  dialogs, sheets, snack bars, pickers, focus, scroll, copy, haptics,
  `ui.after`, `ui.check`, `ui.filter`). No coach code, and no word of it.
- `rfw_ui` gains one general **add-on hook**: a package or an app plugs in its
  own actions and widgets and gets told when a screen opens and closes and
  about every event. Nothing in the hook is coach-shaped.
- `packages/rfw_coach` is the first add-on: `ui.coach`, `ui.coachNext`,
  `ui.step`, `ui.undo`, `CoachTarget`, `CoachLabel`, the overlay and bubble
  (styled from the theme), its tests (moved from `coach_actions_test.dart`) and
  `doc/coach.md`.
- An app's own actions (the asg app's `app.award`, later) can register through
  the same hook. `onEvent` keeps working as it does.

## Non-goals

- No change to event or widget names: pages keep `ui.coach`, `ui.step`,
  `CoachTarget`. The 25 portal pages are not touched.
- No change to coach behaviour inside a lesson.
- The theme in two places (`rfw_ui/src/theme` and `rfw_theme`) is a separate,
  later job.
- `main` is not changed; nothing in the asg app changes here.

## Anti-goals

- A hook that is the coach's internals renamed: if the coach needs it and no
  other add-on plausibly would, it belongs in `rfw_coach`.
- `rfw_ui` importing `rfw_coach`, or `rfw_coach` reaching into `rfw_ui/src`.

## Approaches considered

1. **Every action out of the kit into an actions package.** Rejected by
   Sharif: dialogs, sheets and pickers are the kit's basic verbs, tied to how
   it builds modals; two packages that always change together.
2. **Only the coach out, through a general add-on hook.** Chosen.
3. **Leave it as it is.** Rejected: the coach is spread through the kit's
   core.

## Decided

- `ui.after` and `ui.filter` move into the kit's own action code: they only
  write to the store. `ui.after`'s waits are dropped when the screen goes, as
  now.
- `ui.check` stays in the kit and writes the value and its verdict straight
  away. Holding a free-text verdict until the field is finished is coach
  behaviour: `rfw_coach` takes `ui.check` over when installed, so lessons
  behave exactly as today. (Without the coach today a free-text verdict is
  never written; writing it at once is the fix.)
- An add-on may handle an event before the kit, observe every event, wrap the
  screen (the coach's overlay host), and find its per-screen state from any
  tree of that screen, dialogs included (today `UiScopeData.coach`; it becomes
  a general per-add-on lookup).
- Add-ons carry their own catalog entries, so the studio's docs and checks
  still list `ui.coach` and `CoachTarget`.
- Branch `refactor/rfw-coach-package` on rfw-ui, pushed once the tests pass
  and the portal preview plays a lesson. The portal studio is updated locally
  (registers the add-on) and not committed until asked.

## Left to the builder

- The exact shape and names of the hook's Dart API, and how an app passes its
  add-ons (once, so widgets and actions cannot disagree).
- How the catalog groups add-on entries (today `UiGroup.coach`).
