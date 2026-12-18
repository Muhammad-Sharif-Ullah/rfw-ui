# Changelog

## Unreleased

No change to this package's code or API, but it is no longer what the
console, the app or the studio run on.

- The theme console moved to schema version 2, where a theme is ThemeData's
  own arguments as data, decoded by `rfw_ui`'s `decodeThemeData`. The app
  and the studio decode that now, and neither depends on this package.
- This format is schema version 1. Versions stored in it are reshaped by the
  server when it renders them (`backend/internal/infra/schema/reshape.go`).
- What keeps this package in the repository is that reshape:
  `rfw-checking/test/theme_migration_test.dart` builds each version-1 seed
  with `ThemeBuilder`, the way the app used to, and checks the reshaped
  document decodes to the same ThemeData. The test app keeps it as a dev
  dependency for that alone.

## 0.1.0

First release, extracted from the test app that had carried it.

- `ThemeSpec` and the entities under it: a whole theme as plain numbers and
  strings, with value equality so a caller can tell a new document from the one
  it already built.
- `ThemeSpecModel.fromRfw`, which reads a spec out of a decoded theme document
  (JSON, RFW text or an RFW binary blob — the same map either way) and refuses
  one that is wrong, naming the key's full path.
- `ThemeBuilder`, which turns a spec into a Flutter `ThemeData`, and the
  `AppSpacing` / `AppShape` extensions that carry what Material has no slot
  for.
- Colours are now bounded to 32-bit ARGB rather than passed through: `Color`
  masks a wider value, so a document one bit out used to paint a colour nobody
  wrote.
