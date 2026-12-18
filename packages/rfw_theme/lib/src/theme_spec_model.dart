import 'component_styles.dart';
import 'theme_spec.dart';

/// Raised when a theme document is missing a key, or holds the wrong type or
/// an impossible value for one.
///
/// The message carries the full key path, because the document it refers to is
/// data nobody compiled -- typed into a console or edited by hand -- and a
/// bare "null is not an int" would send whoever edited it hunting.
class ThemeFormatException implements Exception {
  ThemeFormatException(this.path, this.detail);

  final String path;
  final String detail;

  @override
  String toString() => 'theme.$path: $detail';
}

/// Reads an untyped document, remembering where it is so failures can say so.
class _Reader {
  const _Reader(this._map, this._path);

  final Map<String, Object?> _map;
  final String _path;

  String _at(String key) => _path.isEmpty ? key : '$_path.$key';

  Never _fail(String key, String detail) =>
      throw ThemeFormatException(_at(key), detail);

  _Reader child(String key) {
    final Object? value = _map[key];
    if (value is! Map<String, Object?>) {
      _fail(key, value == null ? 'missing section' : 'expected a map');
    }
    return _Reader(value, _at(key));
  }

  int integer(String key) {
    final Object? value = _map[key];
    if (value is! int) {
      _fail(key, value == null ? 'missing' : 'expected an integer');
    }
    return value;
  }

  /// An ARGB colour: an integer, bounded where [integer] is not.
  ///
  /// `Color` masks whatever it is handed down to 32 bits, so a value one bit
  /// too wide -- or a negative one, which is how a colour written in decimal
  /// by something that thought it was signed arrives -- paints a colour nobody
  /// wrote. The app would come up looking almost right, which is the failure
  /// this parser exists to prevent. The console's schema bounds these too;
  /// this is the same bound for a document that did not come from a console.
  int color(String key) {
    final int value = integer(key);
    if (value < 0 || value > 0xFFFFFFFF) {
      _fail(key, 'expected a 32-bit ARGB colour (0..4294967295), got $value');
    }
    return value;
  }

  /// Accepts an int too: `0.0` and `0` are the same number to whoever is
  /// editing the document, and both JSON and RFW keep them distinct.
  double number(String key) {
    final Object? value = _map[key];
    return switch (value) {
      final double v => v,
      final int v => v.toDouble(),
      null => _fail(key, 'missing'),
      _ => _fail(key, 'expected a number'),
    };
  }

  bool boolean(String key) {
    final Object? value = _map[key];
    if (value is! bool) {
      _fail(key, value == null ? 'missing' : 'expected true or false');
    }
    return value;
  }

  String string(String key) {
    final Object? value = _map[key];
    if (value is! String) {
      _fail(key, value == null ? 'missing' : 'expected a string');
    }
    return value;
  }

  /// A string the document is allowed to declare as `null`, or omit.
  String? optionalString(String key) {
    final Object? value = _map[key];
    if (value == null) {
      return null;
    }
    if (value is! String) {
      _fail(key, 'expected a string or null');
    }
    return value;
  }
}

/// Builds a [ThemeSpec] from a decoded theme document.
///
/// The document is whatever a decode produced: the map `parseDataFile` or
/// `decodeDataBlob` returns for an RFW data file, or the one `jsonDecode`
/// returns for the JSON a console serves. The two shapes are the same shape,
/// which is why this takes a map and not bytes.
///
/// Every key is required but `typography.fontFamily`. A theme that silently
/// falls back to defaults is worse than one that refuses to load: the app
/// would come up looking almost right and nobody would know which half came
/// from the document.
abstract final class ThemeSpecModel {
  static ThemeSpec fromRfw(Map<String, Object?> raw) {
    final _Reader root = _Reader(raw, '');
    return ThemeSpec(
      name: root.string('name'),
      brightness: _brightness(root.string('brightness')),
      colors: _colors(root.child('colors')),
      typography: _typography(root.child('typography')),
      shape: _shape(root.child('shape')),
      spacing: _spacing(root.child('spacing')),
      components: _components(root.child('components')),
    );
  }

  static ThemeBrightness _brightness(String value) => switch (value) {
    'light' => ThemeBrightness.light,
    'dark' => ThemeBrightness.dark,
    _ => throw ThemeFormatException(
      'brightness',
      'expected "light" or "dark", got "$value"',
    ),
  };

  static ColorRoles _colors(_Reader r) => ColorRoles(
    primary: r.color('primary'),
    onPrimary: r.color('onPrimary'),
    primaryContainer: r.color('primaryContainer'),
    onPrimaryContainer: r.color('onPrimaryContainer'),
    secondary: r.color('secondary'),
    onSecondary: r.color('onSecondary'),
    secondaryContainer: r.color('secondaryContainer'),
    onSecondaryContainer: r.color('onSecondaryContainer'),
    surface: r.color('surface'),
    onSurface: r.color('onSurface'),
    surfaceContainer: r.color('surfaceContainer'),
    surfaceContainerHighest: r.color('surfaceContainerHighest'),
    onSurfaceVariant: r.color('onSurfaceVariant'),
    background: r.color('background'),
    onBackground: r.color('onBackground'),
    error: r.color('error'),
    onError: r.color('onError'),
    errorContainer: r.color('errorContainer'),
    onErrorContainer: r.color('onErrorContainer'),
    outline: r.color('outline'),
    outlineVariant: r.color('outlineVariant'),
    shadow: r.color('shadow'),
    scrim: r.color('scrim'),
    inverseSurface: r.color('inverseSurface'),
    onInverseSurface: r.color('onInverseSurface'),
  );

  static TextStyleSpec _textStyle(_Reader r) => TextStyleSpec(
    size: r.number('size'),
    weight: r.integer('weight'),
    height: r.number('height'),
    letterSpacing: r.number('letterSpacing'),
  );

  static TypeScale _typography(_Reader r) => TypeScale(
    fontFamily: r.optionalString('fontFamily'),
    display: _textStyle(r.child('display')),
    headline: _textStyle(r.child('headline')),
    title: _textStyle(r.child('title')),
    body: _textStyle(r.child('body')),
    label: _textStyle(r.child('label')),
  );

  static ShapeScale _shape(_Reader r) => ShapeScale(
    radiusSmall: r.number('radiusSmall'),
    radiusMedium: r.number('radiusMedium'),
    radiusLarge: r.number('radiusLarge'),
    borderWidth: r.number('borderWidth'),
    focusedBorderWidth: r.number('focusedBorderWidth'),
  );

  static SpacingScale _spacing(_Reader r) => SpacingScale(
    xs: r.number('xs'),
    sm: r.number('sm'),
    md: r.number('md'),
    lg: r.number('lg'),
    xl: r.number('xl'),
  );

  static ComponentStyles _components(_Reader r) => ComponentStyles(
    appBar: _appBar(r.child('appBar')),
    button: _button(r.child('button')),
    input: _input(r.child('input')),
    card: _card(r.child('card')),
    chip: _chip(r.child('chip')),
    divider: _divider(r.child('divider')),
    snackBar: _snackBar(r.child('snackBar')),
    dialog: _dialog(r.child('dialog')),
  );

  static AppBarStyle _appBar(_Reader r) => AppBarStyle(
    background: r.color('background'),
    foreground: r.color('foreground'),
    elevation: r.number('elevation'),
    centerTitle: r.boolean('centerTitle'),
  );

  static ButtonStyleSpec _button(_Reader r) => ButtonStyleSpec(
    height: r.number('height'),
    horizontalPadding: r.number('horizontalPadding'),
    textSize: r.number('textSize'),
    textWeight: r.integer('textWeight'),
    elevation: r.number('elevation'),
  );

  static InputStyle _input(_Reader r) => InputStyle(
    fill: r.color('fill'),
    filled: r.boolean('filled'),
    hint: r.color('hint'),
    border: r.color('border'),
    focusedBorder: r.color('focusedBorder'),
    radius: r.number('radius'),
    verticalPadding: r.number('verticalPadding'),
    horizontalPadding: r.number('horizontalPadding'),
  );

  static CardStyle _card(_Reader r) => CardStyle(
    background: r.color('background'),
    radius: r.number('radius'),
    elevation: r.number('elevation'),
    borderColor: r.color('borderColor'),
  );

  static ChipStyle _chip(_Reader r) => ChipStyle(
    background: r.color('background'),
    selectedBackground: r.color('selectedBackground'),
    foreground: r.color('foreground'),
    radius: r.number('radius'),
  );

  static DividerStyle _divider(_Reader r) =>
      DividerStyle(color: r.color('color'), thickness: r.number('thickness'));

  static SnackBarStyle _snackBar(_Reader r) => SnackBarStyle(
    background: r.color('background'),
    foreground: r.color('foreground'),
    radius: r.number('radius'),
  );

  static DialogStyle _dialog(_Reader r) =>
      DialogStyle(background: r.color('background'), radius: r.number('radius'));
}
