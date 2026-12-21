# Coach marks and walkthroughs

A walkthrough is written entirely in the remote file: which spot each step
points at, what the hint says, how a step moves on and what Back undoes. The
app adds no Dart for it beyond installing the add-on. `UiRemoteWidget` carries
it out.

## Install

The coach is the `rfw_coach` package, an add-on of `rfw_ui`. Depend on it
beside the kit and hand it to `createUiWidgets` once, where the `ui` library
is registered:

```dart
import 'package:rfw_coach/rfw_coach.dart';
import 'package:rfw_ui/rfw_ui.dart';

runtime.update(uiLibraryName, createUiWidgets(addons: const <UiAddon>[UiCoachAddon()]));
```

That adds `CoachTarget` and `CoachLabel` to the `ui` library, and every
`UiRemoteWidget` over it gets a coach of its own (shared by the dialogs it
opens) that carries out `ui.coach`, `ui.coachNext`, `ui.step` and `ui.undo`,
and takes `ui.check` over so a free-text verdict waits for the field to be
finished. Without the add-on those widgets are unknown and those events go to
the app's `onEvent`. The studio's hover and completion for them are in this
package's `catalog.json` (`coachCatalog()`).

## Pointing at something

Wrap the thing a step is about in `CoachTarget` and give it an `id`; fire
`ui.coach` to point at it:

```
CoachLabel(label: "New record", stage: 1, of: 3),
CoachTarget(id: "add", text: "Tap **Add** to start a record",
  onTap: event "ui.step" { key: "page", value: "form" },
  child: FilledButton(child: "Add", onPressed: event "ui.step" { key: "page", value: "form" })),
FilledButton(child: "Show me", onPressed: event "ui.coach" { ids: ["add"] }),
```

After the frame the coach waits (up to 30 frames) for a target of that id to
be built, scrolls it into view, shades the screen in the theme's `scrim` and
cuts a hole over it. The bubble, in the theme's inverse surface, shows the
target's `text` (`**bold**`), its `label` / `stage` / `of` -- or the last
`CoachLabel`'s -- and SKIP when the target has `onSkip`.

- The shade swallows the tap, so tapping the hole runs the target's `onTap`.
  An `input: true` target instead focuses the text field under it and opens
  the keyboard.
- Several ids are a choice: one hole around them all, and the tap goes to the
  one it landed on. Ids not on screen are skipped.
- A target inside a dialog lights the whole dialog card; a tap on the card
  away from the target is a miss.
- `ui.coach { ids: [] }` hides it.

## Armed steps and wrong taps

From `ui.coach` until the file moves on, the step is *armed*:

| Event | Effect on the armed step |
|---|---|
| `ui.step`, `ui.coach`, `ui.undo` | Disarm it: the file moved on. |
| `ui.coachNext`, `ui.check`, `ui.filter` | Leave it alone. |
| The kit's own inputs (`ui.set`, `ui.dialog`, ...) | Leave it alone. |
| Any other event (`ui.after`, the app's own) | A wrong move: the hint comes back. |

Tapping the shade puts the hint away so the screen can be looked at. The next
tap on the screen that does not move the file on brings it back after 350 ms.
A sheet or dialog opened through the hole and closed with nothing picked
points the coach back where it was.

When the `UiRemoteWidget` is pointed at another root widget -- one screen
showing page after page -- the last page's coach goes with it: the shade, the
armed step, a held verdict and a pending point-back. The new page asks for its
own. Its steps are kept, so coming back to that page undoes its own.

## Walking a form

A `step: true` target is one link of a chain. Put one id -- `form.next` --
around whichever field is next, and move it on (with `switch`) once the field
before has a good answer. The hole follows the name:

```
TextField(onChanged: event "ui.check" { key: "f.zip", rule: "zip", ok: "f.zipOk" },
  onSubmitted: event "ui.coachNext" {})
```

`ui.check` writes the text punctuated for its rule and whether it passes. A
fixed-length rule (zip, state, date, dob, phone, requiredPhone, ssn, expiry)
answers as it is typed and, once right, carries the coach on to the next
field. While a step is armed, free text holds its verdict until
`ui.coachNext`, because "Jo" is a name and so is "Joanna". If the file moves
on first (`ui.step`, `ui.coach`, `ui.undo`), the held verdict is written then
-- `ok`, and the saving mark if it passed, as `ui.coachNext` would -- but the
coach is not moved on from the field: the file has already said where to go.
`live: true` publishes on every keystroke and never moves anything. `saved`
runs a mark through `saving`, `saved`, `""`.

With no step armed, `ui.check` is exactly the kit's own `ui.check`: every
verdict is written to `ok` at once (even with no `key`), and a passing
fixed-length rule runs its saving mark at `saved`.

## Steps and Back

`ui.step { key, value }` is a `ui.set` that remembers what the key held and
what the coach pointed at. `ui.undo` puts the last one back and re-points the
coach; with none left it fires `else`:

```
IconButton(icon: "arrow_back", onPressed: event "ui.undo" { else: event "nav.back" {} })
```

A step that changes nothing is not recorded; a step whose key held nothing
before is passed over. History is per `UiRemoteWidget` and root widget name.
An `else` event's arguments should be literals: on UiRuntime a reference in
them is not resolved.

## Helpers

`ui.after { delay, key, value }` and `ui.filter { from, into, text }` are the
kit's own actions, documented with `ui.check`'s rules in `rfw_ui`'s
[`doc/form-actions.md`](../../rfw_ui/doc/form-actions.md); they work with or
without the coach.

Tested in `test/coach_test.dart`.
