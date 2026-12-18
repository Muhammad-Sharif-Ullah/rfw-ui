# rfw_theme

A Flutter theme as data. Hand it a decoded theme document and it hands back a
`ThemeData` — colours, type scale, shape, spacing and per-component styling,
with nothing hard-coded in between.

It is the device half of a theme console: a server publishes a document, the
app reads it, and the whole look of the app changes without a release. It does
not fetch anything itself, so the transport stays yours.

## Use it

```dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:rfw_theme/rfw_theme.dart';

Future<ThemeData> fetchTheme(Uri console, String slot) async {
  // Whatever your console serves: this one is /theme/dark.json.
  final http.Response response = await http.get(console.resolve('theme/$slot.json'));
  final Map<String, Object?> document =
      jsonDecode(response.body) as Map<String, Object?>;

  // Throws ThemeFormatException, naming the key, if the document is wrong.
  final ThemeSpec spec = ThemeSpecModel.fromRfw(document);
  return ThemeBuilder.build(spec);
}
```

`ThemeSpecModel.fromRfw` takes the map a decode produced, so the same call
reads a `dart:convert` JSON document, the map `parseDataFile` returns for
[RFW](https://pub.dev/packages/rfw) text, or the one `decodeDataBlob` returns
for an RFW binary blob. Those three are the same shape, which is why this
package takes a map and not bytes.

Fetch both brightnesses, build both, and let Flutter pick:

```dart
MaterialApp(
  theme: ThemeBuilder.build(lightSpec),
  darkTheme: ThemeBuilder.build(darkSpec),
  themeMode: ThemeMode.system,
);
```

A `ThemeSpec` is a value: two specs decoded from the same document are equal,
so an app that polls can compare the new spec against the one it built from and
skip rebuilding the `ThemeData` when nothing changed.

## Spacing and radii

Material has no `ThemeData` slot for a spacing scale, so the builder registers
two `ThemeExtension`s and the shorthands to reach them:

```dart
Padding(
  padding: EdgeInsets.all(context.spacing.md),
  child: ClipRRect(
    borderRadius: BorderRadius.circular(context.shape.medium),
    child: child,
  ),
);
```

That keeps `Theme.of(context)` the single source for everything a screen needs,
and leaves no reason for a widget to hard-code a gap.

## The document

One object per concern, every key required but `typography.fontFamily`:

```json
{
  "name": "Midnight",
  "brightness": "dark",
  "colors": { "primary": 4287364924, "onPrimary": 4278916098, "...": 0 },
  "typography": {
    "fontFamily": null,
    "body": { "size": 14.0, "weight": 400, "height": 1.45, "letterSpacing": 0.1 },
    "...": {}
  },
  "shape": { "radiusSmall": 6.0, "...": 0.0 },
  "spacing": { "xs": 4.0, "...": 0.0 },
  "components": {
    "button": { "height": 48.0, "...": 0.0 },
    "...": {}
  }
}
```

Colours are 32-bit ARGB integers (`0xFF8BFF3C`, or 4287364924 in the decimal
JSON has to write it as). Weights are the usual 100-900 scale and are rounded
to the nearest hundred, because a weight is a point on a continuum.

Nothing is optional by accident. A document missing a key is refused with the
key's full path rather than filled in from a default: a theme that half-loads
comes up looking almost right, and nobody can tell which half came from the
document. Out-of-range colours are refused for the same reason — `Color` masks
whatever it is handed down to 32 bits, so a value one bit too wide would paint
a colour nobody wrote.

`test/support/theme_document.dart` is a complete document, if you need one to
start from.
