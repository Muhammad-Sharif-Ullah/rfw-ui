import 'package:flutter/widgets.dart';
import 'package:rfw/rfw.dart';
import 'package:rfw_ui/rfw_ui.dart';

import 'source_marker.dart';

/// Marks every widget the kit builds from a call with a source, in every
/// [UiRuntime], with an [RfwSourceMarker].
///
/// Call it once, before the first build (before `runApp`): a later call
/// does not rebuild what is on screen, and the screens built after it would
/// lose the state below every widget.
void enableInspect() {
  UiRuntime.decorateLocal = (ConstructorCall call, Widget built) {
    final SourceRange? source = call.source;
    return source == null
        ? built
        : RfwSourceMarker(name: call.name, source: source, child: built);
  };
}
