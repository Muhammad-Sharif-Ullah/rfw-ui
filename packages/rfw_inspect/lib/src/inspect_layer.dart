import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'source_marker.dart';

/// What a pick in inspect mode points at: the call's file, its range as
/// 1-based lines and UTF-16 columns (as Monaco counts them), and the name of
/// the widget it built.
typedef InspectPick = ({
  String file,
  int line,
  int column,
  int endLine,
  int endColumn,
  String widget,
});

/// Inspect mode: while [on], the pointer picks the rfw widget under it instead
/// of using the app.
///
/// [child] is the whole app below the navigator, so a dialog or a page pushed
/// on it is under the pointer too. While [on], a layer covers it that:
///  * takes every pointer event, so a tap never reaches a handler in [child];
///  * outlines the innermost [RfwSourceMarker] under the pointer, with a label
///    `<widget> · <file>:<line>`;
///  * on a click, calls [onPick] with that marker's source;
///  * on Esc, calls [onCancel].
/// Off, the layer draws nothing and [child] lays out exactly as without it.
///
/// Markers exist only when `enableInspect()` ran before the first build. A
/// widget under an absorbing `AbsorbPointer` or `IgnorePointer` cannot be
/// picked: hit testing never reaches it.
///
/// A layer drawn over the app that is no rfw call of its own (a coach mark's
/// shade and bubble) does not block a pick: a point on it with no marker is
/// looked at through it, and a part of it wrapped in a [MetaData] whose
/// `metaData` is a [GlobalKey] picks the call above the widget that key is on.
class InspectLayer extends StatefulWidget {
  const InspectLayer({
    required this.on,
    required this.textOf,
    required this.onPick,
    required this.onCancel,
    required this.child,
    super.key,
  });

  final bool on;

  /// The text of a project file, by the path it was parsed under, so that a
  /// marker's offsets become lines and columns. Null when it is not known.
  final String? Function(String file) textOf;

  final ValueChanged<InspectPick> onPick;
  final VoidCallback onCancel;
  final Widget child;

  /// The layer that covers the app while inspecting.
  static const Key overlayKey = Key('inspect-overlay');

  /// The outline around the widget under the pointer.
  static const Key outlineKey = Key('inspect-outline');

  @override
  State<InspectLayer> createState() => _InspectLayerState();
}

class _InspectLayerState extends State<InspectLayer> {
  final GlobalKey _content = GlobalKey();

  /// Where the pointer last was, globally, and whether a frame is already
  /// due to look under it: the marker search walks the whole tree, so it runs
  /// once a frame however many moves arrive.
  Offset? _pointer;
  bool _due = false;

  /// The outline and label on screen, in this layer's coordinates.
  ({Rect rect, String label})? _hover;

  @override
  void initState() {
    super.initState();
    if (widget.on) {
      HardwareKeyboard.instance.addHandler(_key);
    }
  }

  @override
  void didUpdateWidget(InspectLayer old) {
    super.didUpdateWidget(old);
    if (old.on == widget.on) {
      return;
    }
    if (widget.on) {
      HardwareKeyboard.instance.addHandler(_key);
    } else {
      HardwareKeyboard.instance.removeHandler(_key);
      _pointer = null;
      _hover = null;
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  bool _key(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onCancel();
      return true;
    }
    return false;
  }

  void _moved(Offset global) {
    _pointer = global;
    if (_due) {
      return;
    }
    _due = true;
    SchedulerBinding.instance
      ..scheduleFrameCallback((Duration _) {
        _due = false;
        final Offset? at = _pointer;
        if (!mounted || !widget.on || at == null) {
          return;
        }
        final (RfwSourceMarker, Rect)? hit = _markerAt(at);
        setState(
          () => _hover = hit == null
              ? null
              : (rect: hit.$2, label: _label(_pick(hit.$1))),
        );
      })
      ..scheduleFrame();
  }

  void _left() {
    _pointer = null;
    setState(() => _hover = null);
  }

  void _up(PointerUpEvent event) {
    final (RfwSourceMarker, Rect)? hit = _markerAt(event.position);
    if (hit != null) {
      widget.onPick(_pick(hit.$1));
    }
  }

  /// The innermost marker under [global], and its outline in this layer's
  /// coordinates.
  ///
  /// The app itself is hit-tested, not the window: the window's hit test
  /// stops at this layer, which covers it. Then, in order:
  ///  * a [MetaData] in the hit path whose `metaData` is a [GlobalKey] stands
  ///    for the widget that key is on: what is under it picks the nearest
  ///    marker above that widget, outlined as the [MetaData]'s own box. A
  ///    layer drawn for a widget, away from it (a coach mark's bubble), points
  ///    back at the call that wrote it this way;
  ///  * otherwise, the innermost marker in the hit path;
  ///  * when there is none, the point is looked at through what caught it
  ///    (a shade drawn over the screen in an overlay): the nearest thing
  ///    painted below that, which the point hits, is hit-tested in its place.
  (RfwSourceMarker, Rect)? _markerAt(Offset global) {
    final BuildContext? root = _content.currentContext;
    final RenderObject? box = root?.findRenderObject();
    if (root == null || box is! RenderBox || !box.hasSize) {
      return null;
    }
    final BoxHitTestResult result = BoxHitTestResult();
    box.hitTest(result, position: box.globalToLocal(global));

    final List<HitTestEntry> path = result.path.toList();
    for (int i = 0; i < path.length; i++) {
      final HitTestTarget target = path[i].target;
      if (target is! RenderMetaData) {
        continue;
      }
      final Object? key = target.metaData;
      final BuildContext? stand = key is GlobalKey ? key.currentContext : null;
      if (stand == null) {
        continue;
      }
      // A marker inside the stand-in itself is still the one under the point.
      final BoxHitTestResult inside = BoxHitTestResult();
      path.take(i).forEach(inside.add);
      final (RfwSourceMarker, Rect)? within = _first(root, inside);
      if (within != null) {
        return within;
      }
      final RfwSourceMarker? above = _markerAbove(stand);
      final Rect? rect = _rectOf(target);
      if (above != null && rect != null) {
        return (above, rect);
      }
    }

    return _first(root, result) ?? _first(root, _beneath(path, global));
  }

  /// The innermost marker in [result]'s path, and its outline.
  (RfwSourceMarker, Rect)? _first(BuildContext root, HitTestResult result) {
    final List<RfwSourceMarker> markers = RfwSourceMarker.markersAt(
      root,
      result,
    );
    if (markers.isEmpty) {
      return null;
    }
    final RfwSourceMarker marker = markers.first;
    final Rect? rect = _outline(root as Element, marker);
    return rect == null ? null : (marker, rect);
  }

  /// The nearest marker at or above [context].
  static RfwSourceMarker? _markerAbove(BuildContext context) {
    if (context.widget is RfwSourceMarker) {
      return context.widget as RfwSourceMarker;
    }
    RfwSourceMarker? found;
    context.visitAncestorElements((Element element) {
      final Widget widget = element.widget;
      if (widget is RfwSourceMarker) {
        found = widget;
        return false;
      }
      return true;
    });
    return found;
  }

  /// The hit test of what is painted below the innermost thing in [path]
  /// that has something below it: its earlier siblings, last painted first,
  /// the first one [global] hits. Empty when nothing is.
  ///
  /// The search stops at the first sibling hit, markers or not, as a real hit
  /// test would: a page covering the screen hides what is below it, such as
  /// the routes an overlay keeps offstage.
  static BoxHitTestResult _beneath(List<HitTestEntry> path, Offset global) {
    for (final HitTestEntry entry in path) {
      final HitTestTarget target = entry.target;
      if (target is! RenderBox) {
        continue;
      }
      RenderBox? sibling = _previous(target);
      while (sibling != null) {
        final BoxHitTestResult under = BoxHitTestResult();
        if (sibling.hasSize &&
            sibling.hitTest(under, position: sibling.globalToLocal(global))) {
          return under;
        }
        sibling = _previous(sibling);
      }
    }
    return BoxHitTestResult();
  }

  /// The child painted just before [child] by its parent, if the parent
  /// keeps its children in a list.
  static RenderBox? _previous(RenderBox child) {
    final ParentData? data = child.parentData;
    if (data is ContainerParentDataMixin<RenderBox>) {
      return data.previousSibling;
    }
    return null;
  }

  /// The bounds of the render object [marker]'s widget made: the marker has
  /// none of its own, so this is the nearest one below it -- the box the
  /// widget lays out as.
  Rect? _outline(Element root, RfwSourceMarker marker) {
    Element? find(Element element) {
      if (identical(element.widget, marker)) {
        return element;
      }
      Element? found;
      element.visitChildren((Element child) => found ??= find(child));
      return found;
    }

    final RenderObject? drawn = find(root)?.renderObject;
    return drawn == null ? null : _rectOf(drawn);
  }

  /// [drawn]'s paint bounds, through every transform above it (a rotated
  /// device, a scaled frame), as the rectangle around them in this layer's
  /// coordinates.
  Rect? _rectOf(RenderObject drawn) {
    final RenderObject? self = context.findRenderObject();
    if (!drawn.attached || self is! RenderBox) {
      return null;
    }
    final Rect global = MatrixUtils.transformRect(
      drawn.getTransformTo(null),
      drawn.paintBounds,
    );
    return global.shift(-self.localToGlobal(Offset.zero));
  }

  InspectPick _pick(RfwSourceMarker marker) {
    final String file = marker.source.start.source.toString();
    final String text = widget.textOf(file) ?? '';
    final ({int line, int column}) start = RfwSourceMarker.lineAndColumn(
      text,
      marker.source.start.offset,
    );
    final ({int line, int column}) end = RfwSourceMarker.lineAndColumn(
      text,
      marker.source.end.offset,
    );
    return (
      file: file,
      line: start.line,
      column: start.column,
      endLine: end.line,
      endColumn: end.column,
      widget: marker.name,
    );
  }

  static String _label(InspectPick pick) =>
      '${pick.widget} · ${pick.file}:${pick.line}';

  static const Color _accent = Color(0xFF2F80ED);

  @override
  Widget build(BuildContext context) {
    final ({Rect rect, String label})? hover = _hover;
    // passthrough: the app is laid out under exactly the constraints it had
    // without this layer around it.
    return Stack(
      fit: StackFit.passthrough,
      textDirection: TextDirection.ltr,
      children: <Widget>[
        KeyedSubtree(key: _content, child: widget.child),
        if (widget.on)
          Positioned.fill(
            child: MouseRegion(
              key: InspectLayer.overlayKey,
              cursor: SystemMouseCursors.precise,
              onHover: (PointerHoverEvent event) => _moved(event.position),
              onExit: (PointerExitEvent _) => _left(),
              // Opaque: the layer is the only thing under the pointer, so no
              // tap, drag, scroll or hover reaches the app.
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (PointerDownEvent event) =>
                    _moved(event.position),
                onPointerMove: (PointerMoveEvent event) =>
                    _moved(event.position),
                onPointerUp: _up,
                child: Stack(
                  textDirection: TextDirection.ltr,
                  children: <Widget>[
                    if (hover != null) ...<Widget>[
                      Positioned.fromRect(
                        key: InspectLayer.outlineKey,
                        rect: hover.rect,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: _accent.withValues(alpha: 0.12),
                            border: Border.all(color: _accent, width: 1.5),
                          ),
                        ),
                      ),
                      Positioned(
                        left: hover.rect.left < 0 ? 0 : hover.rect.left,
                        top: hover.rect.top >= 20
                            ? hover.rect.top - 20
                            : hover.rect.bottom + 2,
                        child: _Label(hover.label),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _InspectLayerState._accent,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          text,
          textDirection: TextDirection.ltr,
          maxLines: 1,
          style: const TextStyle(
            inherit: false,
            color: Color(0xFFFFFFFF),
            fontSize: 11,
            height: 1.3,
            fontFamily: 'Roboto',
          ),
        ),
      ),
    );
  }
}
