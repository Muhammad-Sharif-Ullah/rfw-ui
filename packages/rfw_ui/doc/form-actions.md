# Form actions: ui.after, ui.check, ui.filter

Three of the kit's own actions for screens that fill in a form. They write
into the screen's data and need no Dart from the app. An add-on may take one
over (`rfw_coach` takes `ui.check` while a coach step is armed; see its
`doc/coach.md`); what follows is the kit's own behaviour.

Code: `lib/src/actions/form_actions.dart` and `lib/src/actions/check_rules.dart`.

## ui.after

```
TextButton(child: "Run", onPressed: event "ui.after" { delay: 800, key: "check.done", value: true })
```

Writes `value` to `key` (a dotted path) once `delay` milliseconds have passed
(default 0), so a check can look like it ran. No `key`, nothing happens. Waits
still running when the screen goes are dropped.

## ui.check

```
TextField(onChanged: event "ui.check" { key: "form.zip", rule: "zip", ok: "form.zipOk", saved: "form.zipSaved" })
```

Writes a field's text (`value`, which a field's `onChanged` fills in) to `key`,
punctuated for its `rule`, and writes whether it passes to `ok`.

**Rules:** `name`, `initial`, `city`, `state`, `zip`, `address`, `phone`,
`requiredPhone`, `email`, `requiredEmail`, `date`, `dob`, `ssn`,
`driverLicense`, `employer`, `number`, `years`, `months`, `routing`, `account`,
`card`, `expiry`, `cvv`, `text` (the default). An unknown rule passes. The
checks are deliberately plain; `phone`, `email`, `initial` and `months` accept
nothing as an answer, the `required...` ones do not. `date` and `dob` want
MM/DD/YYYY, a real day, and someone 18 or over.

**Masking.** The text is written with its separators put in: `01011990` is
`01/01/1990` as a `date` or `dob`, `8004444444` is `(800) 444-4444` as a
`phone` or `requiredPhone`, `123456789` is `123-45-6789` as an `ssn`, `1226`
is `12/26` as an `expiry`; extra digits are cut off. An `initial` is one
capital letter. Other rules write the text as typed.

**Months carry into years.** With rule `months` and a `key` ending in
`Months`, 12 months or more carry into the `...Years` key beside it:
`job.timeMonths` typed as `14` writes `job.timeYears` one higher and
`job.timeMonths` as `2`.

**The verdict.** `ok` gets `true` or `false` on every call, as typed. A
fixed-length rule (`zip`, `state`, `date`, `dob`, `phone`, `requiredPhone`,
`ssn`, `expiry`) that passes also runs a saving mark at `saved`: `saving`, then
`saved` 700 ms later, then `""` at 2200 ms. `live: true` writes the verdict
with no saving mark. Free-text rules never mark `saved`.

**No key.** Without a `key` (or an empty one) nothing is written for the text,
but the verdict still goes to `ok`. Without `ok`, only the text is written.

## ui.filter

```
TextField(onChanged: event "ui.filter" { from: "all", into: "shown" })
```

Writes to `into` the rows of the list at `from` that have a string containing
`text` (without it, `value`, which a field's `onChanged` fills in), ignoring
case and surrounding spaces; empty text copies them all. A row is a map; only
its string values are searched.

`from` must be a list this screen's store wrote (with `ui.set`, the app's
`UiStore.set`/`setAll`, or an earlier action): a list put into the screen's
`DynamicContent` some other way is not seen, and nothing is written.

Tested in `test/form_actions_test.dart` and `test/check_test.dart`.
