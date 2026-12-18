import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw_theme/rfw_theme.dart';

import 'support/theme_document.dart';

/// That a built [ThemeData] really is the document.
///
/// Every assertion here reads a value back off the ThemeData and names the key
/// it came from, because the claim the package rests on is that nothing is
/// hard-coded between the document and the screen.
ThemeData build([
  Map<String, Object?> Function(Map<String, Object?> document)? tweak,
]) {
  final Map<String, Object?> document = themeDocument();
  return ThemeBuilder.build(
    ThemeSpecModel.fromRfw(tweak?.call(document) ?? document),
  );
}

void main() {
  test('the colour roles reach the scheme and the surfaces', () {
    final ThemeData theme = build();

    expect(theme.brightness, Brightness.dark);
    expect(theme.colorScheme.primary, const Color(0xFF8BFF3C));
    expect(theme.colorScheme.onPrimary, const Color(0xFF0B1402));
    expect(theme.colorScheme.error, const Color(0xFFFF6B6B));
    expect(theme.colorScheme.outline, const Color(0xFF3C3C42));
    // colors.background, which Material has no scheme role for.
    expect(theme.scaffoldBackgroundColor, const Color(0xFF0A0A0C));
    expect(theme.canvasColor, const Color(0xFF0A0A0C));
    // The document names no tertiary; secondary stands in for it, which is
    // honest where inventing a third colour would not be.
    expect(theme.colorScheme.tertiary, theme.colorScheme.secondary);
  });

  test('the type scale reaches the text theme', () {
    final ThemeData theme = build();
    final TextStyle body = theme.textTheme.bodyLarge!;

    // typography.body
    expect(body.fontSize, 14.0);
    expect(body.fontWeight, FontWeight.w400);
    expect(body.height, 1.45);
    expect(body.letterSpacing, 0.1);
    expect(body.color, const Color(0xFFF2F2F4), reason: 'colors.onSurface');

    // The document declares one size per role and Material wants three, so
    // Medium and Small are fixed steps down from the declared Large.
    expect(theme.textTheme.bodyMedium!.fontSize, 14.0 * 0.875);
    expect(theme.textTheme.bodySmall!.fontSize, 14.0 * 0.78);
    expect(theme.textTheme.displayLarge!.fontSize, 31.0);
    expect(theme.textTheme.labelLarge!.fontSize, 12.5);
  });

  test('a weight off the hundreds is rounded, not refused', () {
    // typography.headline.weight is 650 in the document: a weight is a point
    // on a continuum, unlike a missing colour, so the nearest FontWeight is a
    // better answer than a failure.
    expect(build().textTheme.headlineLarge!.fontWeight, FontWeight.w700);
  });

  test('spacing and shape ride along as theme extensions', () {
    final ThemeData theme = build();

    final AppSpacing? spacing = theme.extension<AppSpacing>();
    expect(spacing, isNotNull);
    expect(spacing!.md, 16.0);
    expect(spacing.xl, 32.0);

    final AppShape? shape = theme.extension<AppShape>();
    expect(shape, isNotNull);
    expect(shape!.medium, 10.0);
    expect(shape.borderWidth, 1.0);
  });

  test('the declared font family reaches the component themes too', () {
    // A component theme built from the type scale never passes back through
    // ThemeData's fontFamily merge, so this is the case that regresses.
    final ThemeData theme = build((Map<String, Object?> document) {
      section(document, 'typography')['fontFamily'] = 'Inter';
      return document;
    });

    expect(theme.textTheme.bodyMedium!.fontFamily, 'Inter');
    expect(theme.appBarTheme.titleTextStyle!.fontFamily, 'Inter');
    expect(theme.chipTheme.labelStyle!.fontFamily, 'Inter');
    expect(theme.dialogTheme.titleTextStyle!.fontFamily, 'Inter');
    expect(theme.snackBarTheme.contentTextStyle!.fontFamily, 'Inter');
    expect(theme.listTileTheme.titleTextStyle!.fontFamily, 'Inter');

    final TextStyle buttonText = theme.filledButtonTheme.style!.textStyle!
        .resolve(<WidgetState>{})!;
    expect(buttonText.fontFamily, 'Inter');
  });

  test('component themes take their values from the document', () {
    final ThemeData theme = build();

    // components.card
    final RoundedRectangleBorder cardShape =
        theme.cardTheme.shape! as RoundedRectangleBorder;
    expect((cardShape.borderRadius as BorderRadius).topLeft.x, 14.0);
    expect(theme.cardTheme.color, const Color(0xFF16161B));

    // components.button
    final Size minimum = theme.filledButtonTheme.style!.minimumSize!
        .resolve(<WidgetState>{})!;
    expect(minimum.height, 48.0);

    // components.input, whose radius is its own and not shape.radiusMedium
    final OutlineInputBorder border =
        theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder;
    expect(border.borderRadius.topLeft.x, 11.0);
    expect(border.borderSide.color, const Color(0xFF2E2E36));
    expect(theme.inputDecorationTheme.fillColor, const Color(0xFF1D1D22));

    // components.appBar, components.divider, components.dialog
    expect(theme.appBarTheme.backgroundColor, const Color(0xFF0A0A0D));
    expect(theme.appBarTheme.centerTitle, isFalse);
    expect(theme.dividerTheme.color, const Color(0xFF26262D));
    expect(theme.dialogTheme.backgroundColor, const Color(0xFF1D1D24));
  });

  test('a light document builds a light theme', () {
    final ThemeData theme = build((Map<String, Object?> document) {
      document['brightness'] = 'light';
      return document;
    });

    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.brightness, Brightness.light);
  });
}
