# rfw_inspect

Inspect mode for [rfw_ui](../rfw_ui) screens: point at a widget on screen and
get the call in the remote file that built it. For authoring tools (the
studio's preview), not for apps.

```dart
void main() {
  enableInspect(); // once, before runApp
  runApp(...);
}
```

- `enableInspect()` fills rfw_ui's `UiRuntime.decorateLocal` hook, so every
  widget the kit builds from a call with a source is wrapped in an
  `RfwSourceMarker`. Libraries must be parsed with a `sourceIdentifier` (the
  file's path) for calls to have one. Call it once before the first build:
  switching later drops the state of everything on screen.
- `RfwSourceMarker.markersAt(root, hitTestResult)`: the markers under a point,
  innermost first. `RfwSourceMarker.lineAndColumn(text, offset)`: 1-based
  line and UTF-16 column, as Monaco counts them.
- `InspectLayer`: while `on`, covers its child with a crosshair, outlines the
  widget under the pointer with a `<widget> · <file>:<line>` label, keeps every
  pointer event from the child, and calls `onPick` on a click or `onCancel` on
  Esc.

Only the kit runtime (`UiRuntime`, `createUiRuntime()`'s default) is marked; a
plain rfw `Runtime` is not. A widget under an absorbing `AbsorbPointer` or
`IgnorePointer` cannot be picked.
