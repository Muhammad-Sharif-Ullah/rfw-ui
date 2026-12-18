/// Flutter theming delivered as data.
///
/// Three things, and nothing else:
///
///  * [ThemeSpec] and the entities under it -- a whole theme as plain numbers
///    and strings, free of Flutter;
///  * [ThemeSpecModel], which reads one out of a theme document (the map a
///    JSON or RFW decode produces) and names the key when the document is
///    wrong;
///  * [ThemeBuilder], which turns a spec into a Flutter `ThemeData`, and the two
///    `ThemeExtension`s that carry the spacing and radii Material has no slot
///    for.
///
/// Fetching is the caller's: the package is handed a decoded map, so an app
/// can read its theme from an asset, an HTTP endpoint, a database or a test
/// fixture without the package having an opinion about it.
library;

export 'src/component_styles.dart';
export 'src/theme_builder.dart';
export 'src/theme_extensions.dart';
export 'src/theme_spec.dart';
export 'src/theme_spec_model.dart';
