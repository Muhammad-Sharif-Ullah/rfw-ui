# Changelog

## Unreleased

- The coach moved out of `rfw_ui` into its own add-on package, with the same
  widget and event names: `UiCoachAddon` adds `CoachTarget`, `CoachLabel`,
  `ui.coach`, `ui.coachNext`, `ui.step` and `ui.undo`, and takes `ui.check`
  over while a step is armed (a free-text verdict is held until
  `ui.coachNext`). Deliberate differences from the coach in `rfw_ui`:
  - With no step armed, `ui.check` is the kit's own: the verdict is written
    to `ok` at once (before, free text was held for some later `ui.coachNext`,
    and a call with no `key` wrote nothing), even with no `key`, and a passing
    fixed-length rule runs its saving mark at `saved` (before, no mark).
  - A held free-text verdict is written (`ok`, and its saving mark if it
    passed) when the file moves on with `ui.step`, `ui.coach` or `ui.undo`,
    without moving the coach on. Before, it was kept and written by a later
    step's `ui.coachNext`.
  - The coach reads the screen's store each time it writes, so a store the
    screen is handed later is the one written to.
