import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'theme_spec.dart';

/// The spacing scale from the theme document.
///
/// ThemeData has no slot for spacing, so it rides along as an extension. That
/// keeps `Theme.of(context)` the single source for everything a screen needs
/// and leaves no reason for a widget to hard-code a gap.
@immutable
class AppSpacing extends ThemeExtension<AppSpacing> {
  /// What the shorthands use under a theme this package did not build.
  ///
  /// Material's own 4dp grid, so a widget drawn with it looks deliberate
  /// rather than collapsed while a theme is on its way.
  static const AppSpacing fallback = AppSpacing(xs: 4, sm: 8, md: 16, lg: 24, xl: 32);

  const AppSpacing({
    required this.xs,
    required this.sm,
    required this.md,
    required this.lg,
    required this.xl,
  });

  factory AppSpacing.fromSpec(SpacingScale scale) => AppSpacing(
    xs: scale.xs,
    sm: scale.sm,
    md: scale.md,
    lg: scale.lg,
    xl: scale.xl,
  );

  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;

  @override
  AppSpacing copyWith({
    double? xs,
    double? sm,
    double? md,
    double? lg,
    double? xl,
  }) => AppSpacing(
    xs: xs ?? this.xs,
    sm: sm ?? this.sm,
    md: md ?? this.md,
    lg: lg ?? this.lg,
    xl: xl ?? this.xl,
  );

  @override
  AppSpacing lerp(AppSpacing? other, double t) {
    if (other == null) {
      return this;
    }
    return AppSpacing(
      xs: lerpDouble(xs, other.xs, t)!,
      sm: lerpDouble(sm, other.sm, t)!,
      md: lerpDouble(md, other.md, t)!,
      lg: lerpDouble(lg, other.lg, t)!,
      xl: lerpDouble(xl, other.xl, t)!,
    );
  }
}

/// The corner radii from the theme document, for the handful of surfaces that
/// are not already covered by a component theme.
@immutable
class AppShape extends ThemeExtension<AppShape> {
  /// What the shorthands use under a theme this package did not build.
  /// See [AppSpacing.fallback].
  static const AppShape fallback = AppShape(small: 4, medium: 8, large: 16, borderWidth: 1);

  const AppShape({
    required this.small,
    required this.medium,
    required this.large,
    required this.borderWidth,
  });

  factory AppShape.fromSpec(ShapeScale scale) => AppShape(
    small: scale.radiusSmall,
    medium: scale.radiusMedium,
    large: scale.radiusLarge,
    borderWidth: scale.borderWidth,
  );

  final double small;
  final double medium;
  final double large;
  final double borderWidth;

  @override
  AppShape copyWith({
    double? small,
    double? medium,
    double? large,
    double? borderWidth,
  }) => AppShape(
    small: small ?? this.small,
    medium: medium ?? this.medium,
    large: large ?? this.large,
    borderWidth: borderWidth ?? this.borderWidth,
  );

  @override
  AppShape lerp(AppShape? other, double t) {
    if (other == null) {
      return this;
    }
    return AppShape(
      small: lerpDouble(small, other.small, t)!,
      medium: lerpDouble(medium, other.medium, t)!,
      large: lerpDouble(large, other.large, t)!,
      borderWidth: lerpDouble(borderWidth, other.borderWidth, t)!,
    );
  }
}

/// Shorthands so a widget reads `context.spacing.md`, not a two-line lookup.
extension ThemeShorthands on BuildContext {
  ThemeData get theme => Theme.of(this);

  ColorScheme get colors => Theme.of(this).colorScheme;

  TextTheme get text => Theme.of(this).textTheme;

  /// The spacing scale of the theme in scope, or [AppSpacing.fallback] when
  /// that theme did not come from [ThemeBuilder].
  ///
  /// It falls back rather than refusing because a widget legitimately renders
  /// under a theme this package did not build: [MaterialApp] animates between
  /// themes, and the first frame of that animation is the OLD one — which,
  /// the first time a document arrives, is [ThemeData.light]. Throwing there
  /// took down the whole screen on the frame before the new theme landed. A
  /// preview that flickers is a nuisance; one that crashes is a bug report.
  AppSpacing get spacing => Theme.of(this).extension<AppSpacing>() ?? AppSpacing.fallback;

  /// The shape scale of the theme in scope, or [AppShape.fallback]. See
  /// [spacing] for why this does not refuse.
  AppShape get shape => Theme.of(this).extension<AppShape>() ?? AppShape.fallback;
}
