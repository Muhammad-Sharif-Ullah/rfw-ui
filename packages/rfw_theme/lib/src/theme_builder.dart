import 'package:flutter/material.dart';

import 'component_styles.dart';
import 'theme_extensions.dart';
import 'theme_spec.dart';

/// Turns a [ThemeSpec] into a Flutter [ThemeData].
///
/// The one place where a value out of a theme document becomes a Flutter one.
/// Everything downstream reads `Theme.of(context)`, so if a widget looks wrong
/// after a theme change, the cause is either here or in the document -- never
/// scattered through the widgets.
abstract final class ThemeBuilder {
  static ThemeData build(ThemeSpec spec) {
    final ColorScheme scheme = _scheme(spec);
    final TextTheme text = _textTheme(spec, scheme);
    final ComponentStyles parts = spec.components;

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: _color(spec.colors.background),
      canvasColor: _color(spec.colors.background),
      fontFamily: spec.typography.fontFamily,
      textTheme: text,
      appBarTheme: _appBar(parts.appBar, text),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: _buttonStyle(
          spec,
          background: scheme.surfaceContainerHighest,
          foreground: scheme.onSurface,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: _buttonStyle(
          spec,
          background: scheme.primary,
          foreground: scheme.onPrimary,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _buttonStyle(
          spec,
          background: Colors.transparent,
          foreground: scheme.primary,
          side: BorderSide(
            color: scheme.outline,
            width: spec.shape.borderWidth,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: _buttonStyle(
          spec,
          background: Colors.transparent,
          foreground: scheme.primary,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll<Color>(scheme.onSurface),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: parts.button.elevation,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(spec.shape.radiusLarge),
        ),
      ),
      inputDecorationTheme: _input(parts.input, spec, scheme, text),
      cardTheme: CardThemeData(
        color: _color(parts.card.background),
        elevation: parts.card.elevation,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(parts.card.radius),
          side: BorderSide(
            color: _color(parts.card.borderColor),
            width: spec.shape.borderWidth,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: _color(parts.chip.background),
        selectedColor: _color(parts.chip.selectedBackground),
        labelStyle: text.labelLarge!.copyWith(
          color: _color(parts.chip.foreground),
        ),
        side: BorderSide(
          color: scheme.outlineVariant,
          width: spec.shape.borderWidth,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(parts.chip.radius),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: _color(parts.divider.color),
        thickness: parts.divider.thickness,
        space: spec.spacing.lg,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: _color(parts.snackBar.background),
        contentTextStyle: text.bodyMedium!.copyWith(
          color: _color(parts.snackBar.foreground),
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(parts.snackBar.radius),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: _color(parts.dialog.background),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(parts.dialog.radius),
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodySmall,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(spec.shape.radiusSmall),
        ),
      ),
      iconTheme: IconThemeData(color: scheme.onSurface),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: scheme.surfaceContainerHighest,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: _selected(scheme.onPrimary, scheme.onSurfaceVariant),
        trackColor: _selected(scheme.primary, scheme.surfaceContainerHighest),
        trackOutlineColor: WidgetStatePropertyAll<Color>(scheme.outline),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: _selected(scheme.primary, Colors.transparent),
        checkColor: WidgetStatePropertyAll<Color>(scheme.onPrimary),
        side: BorderSide(
          color: scheme.outline,
          width: spec.shape.borderWidth + 0.4,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(spec.shape.radiusSmall * 0.5),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: _selected(scheme.primary, scheme.outline),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.surfaceContainerHighest,
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.12),
      ),
      // Spacing and radii have no ThemeData slot of their own, so they ride
      // along as extensions and stay reachable from Theme.of(context).
      extensions: <ThemeExtension<Object?>>[
        AppSpacing.fromSpec(spec.spacing),
        AppShape.fromSpec(spec.shape),
      ],
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(spec.shape.radiusSmall),
        ),
        textStyle: text.labelMedium!.copyWith(color: scheme.onInverseSurface),
      ),
    );
  }

  static Color _color(int value) => Color(value);

  /// A property that is one colour when selected and another otherwise.
  static WidgetStateProperty<Color> _selected(Color on, Color off) {
    return WidgetStateProperty.resolveWith<Color>((Set<WidgetState> states) {
      return states.contains(WidgetState.selected) ? on : off;
    });
  }

  static ColorScheme _scheme(ThemeSpec spec) {
    final ColorRoles c = spec.colors;
    return ColorScheme(
      brightness: spec.brightness == ThemeBrightness.dark
          ? Brightness.dark
          : Brightness.light,
      primary: _color(c.primary),
      onPrimary: _color(c.onPrimary),
      primaryContainer: _color(c.primaryContainer),
      onPrimaryContainer: _color(c.onPrimaryContainer),
      secondary: _color(c.secondary),
      onSecondary: _color(c.onSecondary),
      secondaryContainer: _color(c.secondaryContainer),
      onSecondaryContainer: _color(c.onSecondaryContainer),
      // The file does not distinguish a tertiary role; reusing secondary is
      // honest, where inventing a third colour would not be.
      tertiary: _color(c.secondary),
      onTertiary: _color(c.onSecondary),
      error: _color(c.error),
      onError: _color(c.onError),
      errorContainer: _color(c.errorContainer),
      onErrorContainer: _color(c.onErrorContainer),
      surface: _color(c.surface),
      onSurface: _color(c.onSurface),
      surfaceContainer: _color(c.surfaceContainer),
      surfaceContainerHighest: _color(c.surfaceContainerHighest),
      onSurfaceVariant: _color(c.onSurfaceVariant),
      outline: _color(c.outline),
      outlineVariant: _color(c.outlineVariant),
      shadow: _color(c.shadow),
      scrim: _color(c.scrim),
      inverseSurface: _color(c.inverseSurface),
      onInverseSurface: _color(c.onInverseSurface),
      inversePrimary: _color(c.primaryContainer),
    );
  }

  /// Material wants three sizes per role where a document declares one.
  ///
  /// The declared size is the Large step; Medium and Small are derived from it
  /// by a fixed ratio, so a document stays short without this builder
  /// inventing values out of nowhere.
  static const double _mediumStep = 0.875;
  static const double _smallStep = 0.78;

  static TextTheme _textTheme(ThemeSpec spec, ColorScheme scheme) {
    // The family goes on every style rather than being left to ThemeData's
    // fontFamily. Component themes below are built from these styles, and
    // those never pass back through that merge -- so without it a theme that
    // names a font would get it everywhere except its app bar, chips,
    // dialogs, snack bars and list tiles.
    TextStyle style(TextStyleSpec s, double scale, Color color) => TextStyle(
      fontFamily: spec.typography.fontFamily,
      fontSize: s.size * scale,
      fontWeight: _weight(s.weight),
      height: s.height,
      letterSpacing: s.letterSpacing,
      color: color,
    );

    final TypeScale t = spec.typography;
    final Color on = scheme.onSurface;
    final Color variant = scheme.onSurfaceVariant;

    return TextTheme(
      displayLarge: style(t.display, 1, on),
      displayMedium: style(t.display, _mediumStep, on),
      displaySmall: style(t.display, _smallStep, on),
      headlineLarge: style(t.headline, 1, on),
      headlineMedium: style(t.headline, _mediumStep, on),
      headlineSmall: style(t.headline, _smallStep, on),
      titleLarge: style(t.title, 1, on),
      titleMedium: style(t.title, _mediumStep, on),
      titleSmall: style(t.title, _smallStep, on),
      bodyLarge: style(t.body, 1, on),
      bodyMedium: style(t.body, _mediumStep, on),
      bodySmall: style(t.body, _smallStep, variant),
      labelLarge: style(t.label, 1, on),
      labelMedium: style(t.label, _mediumStep, variant),
      labelSmall: style(t.label, _smallStep, variant),
    );
  }

  static FontWeight _weight(int value) {
    const Map<int, FontWeight> weights = <int, FontWeight>{
      100: FontWeight.w100,
      200: FontWeight.w200,
      300: FontWeight.w300,
      400: FontWeight.w400,
      500: FontWeight.w500,
      600: FontWeight.w600,
      700: FontWeight.w700,
      800: FontWeight.w800,
      900: FontWeight.w900,
    };
    // Round to the nearest hundred rather than failing: a weight is a number
    // on a continuum, unlike a missing colour.
    final int rounded = (value / 100).round().clamp(1, 9) * 100;
    return weights[rounded]!;
  }

  static AppBarTheme _appBar(AppBarStyle style, TextTheme text) {
    return AppBarTheme(
      backgroundColor: _color(style.background),
      foregroundColor: _color(style.foreground),
      elevation: style.elevation,
      scrolledUnderElevation: style.elevation,
      centerTitle: style.centerTitle,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.titleLarge!.copyWith(
        color: _color(style.foreground),
      ),
    );
  }

  static ButtonStyle _buttonStyle(
    ThemeSpec spec, {
    required Color background,
    required Color foreground,
    BorderSide? side,
  }) {
    final ButtonStyleSpec b = spec.components.button;
    final Color disabled = foreground.withValues(alpha: 0.38);
    return ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith<Color>((
        Set<WidgetState> states,
      ) {
        if (states.contains(WidgetState.disabled)) {
          return background == Colors.transparent
              ? Colors.transparent
              : background.withValues(alpha: 0.38);
        }
        return background;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((
        Set<WidgetState> states,
      ) =>
          states.contains(WidgetState.disabled) ? disabled : foreground),
      elevation: WidgetStatePropertyAll<double>(b.elevation),
      minimumSize: WidgetStatePropertyAll<Size>(Size(0, b.height)),
      padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: b.horizontalPadding),
      ),
      side: side == null ? null : WidgetStatePropertyAll<BorderSide>(side),
      textStyle: WidgetStatePropertyAll<TextStyle>(
        TextStyle(
          fontFamily: spec.typography.fontFamily,
          fontSize: b.textSize,
          fontWeight: _weight(b.textWeight),
        ),
      ),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(spec.shape.radiusMedium),
        ),
      ),
    );
  }

  static InputDecorationTheme _input(
    InputStyle style,
    ThemeSpec spec,
    ColorScheme scheme,
    TextTheme text,
  ) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(style.radius),
      borderSide: BorderSide(color: color, width: width),
    );

    return InputDecorationTheme(
      filled: style.filled,
      fillColor: _color(style.fill),
      hintStyle: text.bodyMedium!.copyWith(color: _color(style.hint)),
      labelStyle: text.bodyMedium!.copyWith(color: scheme.onSurfaceVariant),
      helperStyle: text.labelMedium,
      errorStyle: text.labelMedium!.copyWith(color: scheme.error),
      prefixIconColor: _color(style.hint),
      suffixIconColor: _color(style.hint),
      contentPadding: EdgeInsets.symmetric(
        horizontal: style.horizontalPadding,
        vertical: style.verticalPadding,
      ),
      border: border(_color(style.border), spec.shape.borderWidth),
      enabledBorder: border(_color(style.border), spec.shape.borderWidth),
      focusedBorder: border(
        _color(style.focusedBorder),
        spec.shape.focusedBorderWidth,
      ),
      errorBorder: border(scheme.error, spec.shape.borderWidth),
      focusedErrorBorder: border(scheme.error, spec.shape.focusedBorderWidth),
      disabledBorder: border(
        _color(style.border).withValues(alpha: 0.5),
        spec.shape.borderWidth,
      ),
    );
  }
}
