import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw_theme/rfw_theme.dart';

import 'support/theme_document.dart';

/// A widget under a theme this package did not build still has to render.
///
/// MaterialApp animates between themes, and the first frame of that animation
/// is the OLD theme — which, the first time a document arrives, is
/// ThemeData.light() and carries none of these extensions. A shorthand that
/// threw there took the whole screen down on the frame before the new theme
/// landed.
void main() {
  Future<void> pumpUnder(WidgetTester tester, ThemeData theme, void Function(BuildContext) read) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (BuildContext context) {
            read(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  testWidgets('spacing falls back under a theme this package did not build', (WidgetTester tester) async {
    AppSpacing? seen;
    await pumpUnder(tester, ThemeData.light(), (BuildContext c) => seen = c.spacing);
    expect(tester.takeException(), isNull);
    expect(seen, isNotNull);
    expect(seen!.md, greaterThan(0));
  });

  testWidgets('shape falls back under a theme this package did not build', (WidgetTester tester) async {
    AppShape? seen;
    await pumpUnder(tester, ThemeData.light(), (BuildContext c) => seen = c.shape);
    expect(tester.takeException(), isNull);
    expect(seen, isNotNull);
    expect(seen!.medium, greaterThan(0));
  });

  testWidgets('a theme this package built is used, not the fallback', (WidgetTester tester) async {
    final ThemeData built = ThemeBuilder.build(ThemeSpecModel.fromRfw(themeDocument()));
    AppSpacing? seen;
    await pumpUnder(tester, built, (BuildContext c) => seen = c.spacing);
    expect(seen, built.extension<AppSpacing>());
  });
}
