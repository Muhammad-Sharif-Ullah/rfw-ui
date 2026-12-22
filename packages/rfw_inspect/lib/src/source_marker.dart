import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:rfw/rfw.dart';

/// Marks the widget a [ConstructorCall] built with the part of the source
/// file that call came from.
///
/// After `enableInspect()`, the kit's runtime adds one above each local widget
/// it builds whose call has a [BlobNode.source] (that is, the library was
/// parsed with a `sourceIdentifier`). Without it, no marker is built.
///
/// The marker has no render object of its own: it builds [child] as it is,
/// so layout, paint, hit testing and parent data (under [Expanded],
/// [Positioned], a sliver list and so on) are exactly as without it. Use
/// [markersAt] to find the markers under a point.
class RfwSourceMarker extends StatelessWidget {
  /// Marks [child] as built by the call named [name] at [source].
  const RfwSourceMarker({
    super.key,
    required this.name,
    required this.source,
    required this.child,
  });

  /// The name of the widget the call built, as written in the call, for
  /// example `Text` or `ListView.builder`.
  final String name;

  /// Where the call is in its file.
  ///
  /// `source.start.source` is the `sourceIdentifier` the library was parsed
  /// with, usually its file name. The offsets are in UTF-16 code units; see
  /// [lineAndColumn].
  final SourceRange source;

  /// The widget the call built.
  final Widget child;

  @override
  Widget build(BuildContext context) => child;

  /// The markers in [root]'s subtree, [root] included, whose widget is under
  /// the point [result] was hit-tested at, innermost first.
  ///
  /// A marker is under the point when any render object in its subtree is in
  /// [result]'s path. That is not only its nearest render object: a
  /// `RenderTransform` (from `Rotation` or `Scale`) hit-tests its child but
  /// never adds itself to the path. Markers are ordered by the innermost
  /// path entry found under each (innermost first), then by depth, deepest
  /// first, so of an [Expanded] and the widget inside it, the inner one comes
  /// first.
  static List<RfwSourceMarker> markersAt(
    BuildContext root,
    HitTestResult result,
  ) {
    final Map<HitTestTarget, int> place = <HitTestTarget, int>{};
    int index = 0;
    for (final HitTestEntry entry in result.path) {
      place.putIfAbsent(entry.target, () => index);
      index += 1;
    }
    final List<(int, int, RfwSourceMarker)> found =
        <(int, int, RfwSourceMarker)>[];
    // Returns the smallest path index of a render object under [element], or
    // null when none of them is in the path.
    int? visit(Element element, int depth) {
      int? at = element is RenderObjectElement
          ? place[element.renderObject]
          : null;
      element.visitChildren((Element child) {
        final int? below = visit(child, depth + 1);
        if (below != null && (at == null || below < at!)) {
          at = below;
        }
      });
      final Widget widget = element.widget;
      if (at != null && widget is RfwSourceMarker) {
        found.add((at!, depth, widget));
      }
      return at;
    }

    visit(root as Element, 0);
    found.sort(
      ((int, int, RfwSourceMarker) a, (int, int, RfwSourceMarker) b) =>
          a.$1 != b.$1 ? a.$1 - b.$1 : b.$2 - a.$2,
    );
    return <RfwSourceMarker>[
      for (final (int, int, RfwSourceMarker) f in found) f.$3,
    ];
  }

  /// The line and column of [offset] in [text], both counted from 1.
  ///
  /// [offset] is in UTF-16 code units, as [SourceLocation.offset] is, and so
  /// is the column. A line ends at `\n`, so `\r\n` works too. An offset
  /// outside the text (a file edited since it was parsed) is clamped to it.
  static ({int line, int column}) lineAndColumn(String text, int offset) {
    offset = offset.clamp(0, text.length);
    int line = 1;
    int lineStart = 0;
    for (int i = 0; i < offset; i += 1) {
      if (text.codeUnitAt(i) == 0x0A) {
        line += 1;
        lineStart = i + 1;
      }
    }
    return (line: line, column: offset - lineStart + 1);
  }
}
