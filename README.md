# rfw-ui

Flutter packages, used together:

- **`packages/rfw`** — [Remote Flutter Widgets](https://pub.dev/packages/rfw) 1.1.4 with
  changes of our own. Every change and its reason is in
  [`packages/rfw/PATCHES.md`](packages/rfw/PATCHES.md).
- **`packages/rfw_ui`** — a UI kit for rfw: the widgets rfw leaves out, theme tokens instead of
  repeated styles, actions for dialogs, sheets and pickers, and a `ThemeData` that is data.
- **`packages/rfw_coach`** — coach marks, walkthrough steps and Back, as an add-on of `rfw_ui`:
  `createUiWidgets(addons: const [UiCoachAddon()])`. See
  [`packages/rfw_coach/doc/coach.md`](packages/rfw_coach/doc/coach.md).
- **`packages/rfw_theme`** — Flutter theming delivered as data: reads a theme document the way
  the Ally DevPortal publishes it and builds a `ThemeData`. Depends on Flutter only.

## Using it in an app

`rfw_ui` depends on `rfw` by relative path, which pub resolves to a git dependency pinned at the
commit it was fetched from. So an app that also imports `package:rfw` itself must pin **both**
dependencies to the **same** commit, or version solving fails:

```yaml
dependencies:
  rfw:
    git:
      url: https://github.com/Muhammad-Sharif-Ullah/rfw-ui.git
      ref: <commit sha>
      path: packages/rfw
  rfw_ui:
    git:
      url: https://github.com/Muhammad-Sharif-Ullah/rfw-ui.git
      ref: <commit sha>
      path: packages/rfw_ui
```

Bump both at once:

```sh
SHA=$(git ls-remote https://github.com/Muhammad-Sharif-Ullah/rfw-ui main | cut -f1)
sed -i '' "s/ref: [0-9a-f]\{40\}/ref: $SHA/g" pubspec.yaml && flutter pub get
```

To track a branch instead, point both at `ref: main` and add a `dependency_overrides` entry for
`rfw` with the same git coordinates; the override collapses the two refs onto one. An app that
also uses `rfw_coach` (which depends on `rfw` and `rfw_ui` by path) must override `rfw` **and**
`rfw_ui` that way, every entry at the same ref.

While working on the kit itself, override it with a local path and drop the override before
committing:

```yaml
dependency_overrides:
  rfw_ui:
    path: packages/rfw_ui
```

## Licenses

`packages/rfw` is BSD-3-Clause, Copyright 2013 The Flutter Authors. `packages/rfw_ui` and
`packages/rfw_coach` are BSD-3-Clause, Copyright 2026 ASG Security.
