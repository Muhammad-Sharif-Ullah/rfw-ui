import 'package:rfw_ui/rfw_ui.dart';

import 'addon.dart';
import 'widgets.dart';

/// The coach's widgets and actions as JSON, in the shape of the kit's
/// `uiCatalog()`, for an editor to merge into it.
///
/// `catalog.json` beside this package is this, written by
/// `UPDATE_CATALOG=1 flutter test test/catalog_test.dart` and checked by the
/// same test.
Map<String, Object?> coachCatalog() => <String, Object?>{
  'library': uiLibraryName.toString(),
  'version': 1,
  'widgets': <Map<String, Object?>>[for (final UiWidget w in coachWidgets) w.toJson()],
  'actions': <Map<String, Object?>>[for (final UiAction a in coachActions) a.toJson()],
};
