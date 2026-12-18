import 'value.dart';

/// Per-component styling the colour roles alone cannot express: the height of
/// a button, how round an input is, whether an app bar centres its title.
class ComponentStyles extends ThemeValue {
  const ComponentStyles({
    required this.appBar,
    required this.button,
    required this.input,
    required this.card,
    required this.chip,
    required this.divider,
    required this.snackBar,
    required this.dialog,
  });

  final AppBarStyle appBar;
  final ButtonStyleSpec button;
  final InputStyle input;
  final CardStyle card;
  final ChipStyle chip;
  final DividerStyle divider;
  final SnackBarStyle snackBar;
  final DialogStyle dialog;

  @override
  List<Object?> get props => <Object?>[
    appBar,
    button,
    input,
    card,
    chip,
    divider,
    snackBar,
    dialog,
  ];
}

class AppBarStyle extends ThemeValue {
  const AppBarStyle({
    required this.background,
    required this.foreground,
    required this.elevation,
    required this.centerTitle,
  });

  final int background;
  final int foreground;
  final double elevation;
  final bool centerTitle;

  @override
  List<Object?> get props => <Object?>[
    background,
    foreground,
    elevation,
    centerTitle,
  ];
}

class ButtonStyleSpec extends ThemeValue {
  const ButtonStyleSpec({
    required this.height,
    required this.horizontalPadding,
    required this.textSize,
    required this.textWeight,
    required this.elevation,
  });

  final double height;
  final double horizontalPadding;
  final double textSize;
  final int textWeight;
  final double elevation;

  @override
  List<Object?> get props => <Object?>[
    height,
    horizontalPadding,
    textSize,
    textWeight,
    elevation,
  ];
}

class InputStyle extends ThemeValue {
  const InputStyle({
    required this.fill,
    required this.filled,
    required this.hint,
    required this.border,
    required this.focusedBorder,
    required this.radius,
    required this.verticalPadding,
    required this.horizontalPadding,
  });

  final int fill;
  final bool filled;
  final int hint;
  final int border;
  final int focusedBorder;
  final double radius;
  final double verticalPadding;
  final double horizontalPadding;

  @override
  List<Object?> get props => <Object?>[
    fill,
    filled,
    hint,
    border,
    focusedBorder,
    radius,
    verticalPadding,
    horizontalPadding,
  ];
}

class CardStyle extends ThemeValue {
  const CardStyle({
    required this.background,
    required this.radius,
    required this.elevation,
    required this.borderColor,
  });

  final int background;
  final double radius;
  final double elevation;
  final int borderColor;

  @override
  List<Object?> get props => <Object?>[
    background,
    radius,
    elevation,
    borderColor,
  ];
}

class ChipStyle extends ThemeValue {
  const ChipStyle({
    required this.background,
    required this.selectedBackground,
    required this.foreground,
    required this.radius,
  });

  final int background;
  final int selectedBackground;
  final int foreground;
  final double radius;

  @override
  List<Object?> get props => <Object?>[
    background,
    selectedBackground,
    foreground,
    radius,
  ];
}

class DividerStyle extends ThemeValue {
  const DividerStyle({required this.color, required this.thickness});

  final int color;
  final double thickness;

  @override
  List<Object?> get props => <Object?>[color, thickness];
}

class SnackBarStyle extends ThemeValue {
  const SnackBarStyle({
    required this.background,
    required this.foreground,
    required this.radius,
  });

  final int background;
  final int foreground;
  final double radius;

  @override
  List<Object?> get props => <Object?>[background, foreground, radius];
}

class DialogStyle extends ThemeValue {
  const DialogStyle({required this.background, required this.radius});

  final int background;
  final double radius;

  @override
  List<Object?> get props => <Object?>[background, radius];
}
