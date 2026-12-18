import 'component_styles.dart';
import 'value.dart';

/// A theme as the package understands it: plain numbers and strings.
///
/// Deliberately free of Flutter. Colours are ARGB ints and weights are the
/// usual 100-900 scale, so a spec can be read, compared and stored without a
/// widget binding, and `ThemeBuilder` is the one explicit step from here to
/// Flutter rather than a mapping smeared through an app.
class ThemeSpec extends ThemeValue {
  const ThemeSpec({
    required this.name,
    required this.brightness,
    required this.colors,
    required this.typography,
    required this.shape,
    required this.spacing,
    required this.components,
  });

  final String name;
  final ThemeBrightness brightness;
  final ColorRoles colors;
  final TypeScale typography;
  final ShapeScale shape;
  final SpacingScale spacing;
  final ComponentStyles components;

  @override
  List<Object?> get props => <Object?>[
    name,
    brightness,
    colors,
    typography,
    shape,
    spacing,
    components,
  ];
}

enum ThemeBrightness { light, dark }

class ColorRoles extends ThemeValue {
  const ColorRoles({
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondary,
    required this.onSecondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.surface,
    required this.onSurface,
    required this.surfaceContainer,
    required this.surfaceContainerHighest,
    required this.onSurfaceVariant,
    required this.background,
    required this.onBackground,
    required this.error,
    required this.onError,
    required this.errorContainer,
    required this.onErrorContainer,
    required this.outline,
    required this.outlineVariant,
    required this.shadow,
    required this.scrim,
    required this.inverseSurface,
    required this.onInverseSurface,
  });

  final int primary;
  final int onPrimary;
  final int primaryContainer;
  final int onPrimaryContainer;
  final int secondary;
  final int onSecondary;
  final int secondaryContainer;
  final int onSecondaryContainer;
  final int surface;
  final int onSurface;
  final int surfaceContainer;
  final int surfaceContainerHighest;
  final int onSurfaceVariant;
  final int background;
  final int onBackground;
  final int error;
  final int onError;
  final int errorContainer;
  final int onErrorContainer;
  final int outline;
  final int outlineVariant;
  final int shadow;
  final int scrim;
  final int inverseSurface;
  final int onInverseSurface;

  @override
  List<Object?> get props => <Object?>[
    primary,
    onPrimary,
    primaryContainer,
    onPrimaryContainer,
    secondary,
    onSecondary,
    secondaryContainer,
    onSecondaryContainer,
    surface,
    onSurface,
    surfaceContainer,
    surfaceContainerHighest,
    onSurfaceVariant,
    background,
    onBackground,
    error,
    onError,
    errorContainer,
    onErrorContainer,
    outline,
    outlineVariant,
    shadow,
    scrim,
    inverseSurface,
    onInverseSurface,
  ];
}

class TextStyleSpec extends ThemeValue {
  const TextStyleSpec({
    required this.size,
    required this.weight,
    required this.height,
    required this.letterSpacing,
  });

  final double size;

  /// 100-900, as in CSS and [FontWeight].
  final int weight;
  final double height;
  final double letterSpacing;

  @override
  List<Object?> get props => <Object?>[size, weight, height, letterSpacing];
}

class TypeScale extends ThemeValue {
  const TypeScale({
    required this.fontFamily,
    required this.display,
    required this.headline,
    required this.title,
    required this.body,
    required this.label,
  });

  /// Null means "the platform default".
  final String? fontFamily;
  final TextStyleSpec display;
  final TextStyleSpec headline;
  final TextStyleSpec title;
  final TextStyleSpec body;
  final TextStyleSpec label;

  @override
  List<Object?> get props => <Object?>[
    fontFamily,
    display,
    headline,
    title,
    body,
    label,
  ];
}

class ShapeScale extends ThemeValue {
  const ShapeScale({
    required this.radiusSmall,
    required this.radiusMedium,
    required this.radiusLarge,
    required this.borderWidth,
    required this.focusedBorderWidth,
  });

  final double radiusSmall;
  final double radiusMedium;
  final double radiusLarge;
  final double borderWidth;
  final double focusedBorderWidth;

  @override
  List<Object?> get props => <Object?>[
    radiusSmall,
    radiusMedium,
    radiusLarge,
    borderWidth,
    focusedBorderWidth,
  ];
}

class SpacingScale extends ThemeValue {
  const SpacingScale({
    required this.xs,
    required this.sm,
    required this.md,
    required this.lg,
    required this.xl,
  });

  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;

  @override
  List<Object?> get props => <Object?>[xs, sm, md, lg, xl];
}
