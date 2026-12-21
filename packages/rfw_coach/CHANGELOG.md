# Changelog

## Unreleased

- The coach moved out of `rfw_ui` into its own add-on package, unchanged:
  `UiCoachAddon` adds `CoachTarget`, `CoachLabel`, `ui.coach`,
  `ui.coachNext`, `ui.step` and `ui.undo`, and takes `ui.check` over while a
  step is armed: a free-text verdict is held until `ui.coachNext`, and dropped
  if the step moves on first. With no step armed, `ui.check` is the kit's (the
  verdict written at once, to `ok` even with no `key`; a saving mark on a
  passing fixed-length rule).
