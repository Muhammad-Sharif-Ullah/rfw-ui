import 'package:flutter/material.dart';

/// Which part of a walkthrough a hint belongs to: the small caps label on top
/// of the bubble ("STEP 2 OF 4 · NEW RECORD") and its progress dashes.
@immutable
class UiCoachLabel {
  const UiCoachLabel({this.label = '', this.stage, this.of});

  /// The words after the step count.
  final String label;

  /// The part on screen, counted from one, or null when uncounted.
  final int? stage;

  /// How many parts there are, or null when uncounted.
  final int? of;

  /// Whether the parts are counted, which is what draws the dashes.
  bool get counted => stage != null && of != null && of! > 0;

  /// Whether there is anything to put on top of the bubble at all.
  bool get isEmpty => label.isEmpty && !counted;

  /// The label as the bubble draws it, in caps. A leading "Next:" is dropped:
  /// the step count says that already.
  String get caps {
    final String words = label.replaceFirst(RegExp(r'^\s*next:\s*', caseSensitive: false), '');
    return <String>[if (counted) 'STEP $stage OF $of', if (words.isNotEmpty) words].join(' · ').toUpperCase();
  }

  @override
  bool operator ==(Object other) => other is UiCoachLabel && other.label == label && other.stage == stage && other.of == of;

  @override
  int get hashCode => Object.hash(label, stage, of);
}

/// One spot the coach can point at, as a `CoachTarget` registered it.
///
/// The object stays the same for as long as its `CoachTarget` is on screen;
/// its fields follow what the remote file says on each build. A name moved to
/// another widget is another spot, which is how a walk tells "moved on" from
/// "still here".
class UiCoachSpot {
  UiCoachSpot(this.key);

  /// What the hole is measured from.
  final GlobalKey key;

  /// The file's own event for the spot, run when the hole is tapped: the shade
  /// swallows the real tap.
  VoidCallback? onTap;

  /// The hint written in the bubble. `**words**` are bold.
  String text = '';

  /// Whether the spot is typed into: tapping the hole focuses the field under
  /// it and opens the keyboard rather than running [onTap].
  bool input = false;

  /// Whether the spot is one link of a chain the file moves on by itself, by
  /// putting the same name on the next thing.
  bool step = false;

  /// Whether a tap on the shade that lands on this spot runs its [onTap]
  /// rather than being a miss: a way out, such as Back, that is always allowed.
  bool through = false;

  /// The file's event for leaving the spot undone; the bubble offers it.
  VoidCallback? onSkip;

  /// The spot's own label, which wins over the one `CoachLabel` filed.
  UiCoachLabel label = const UiCoachLabel();

  /// Where the spot is in global coordinates, or null when it is not laid out.
  Rect? get box {
    final RenderObject? box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) {
      return null;
    }
    return uiCoachGlobalRect(box);
  }
}

/// [box]'s rect on the screen. Both corners are mapped, not the top-left plus
/// the size, because a scaled ancestor (a phone drawn smaller inside a frame)
/// scales the size too.
Rect uiCoachGlobalRect(RenderBox box) =>
    Rect.fromPoints(box.localToGlobal(Offset.zero), box.localToGlobal(box.size.bottomRight(Offset.zero)));

/// The card of the dialog [spot] sits in, in global coordinates, or null when
/// the spot is on the page itself. The outermost `Material` under the `Dialog`
/// is the card; the `Dialog`'s own box is the whole padded screen.
Rect? uiCoachDialogCard(BuildContext spot) {
  Rect? card;
  bool inDialog = false;
  spot.visitAncestorElements((Element up) {
    final Widget widget = up.widget;
    if (widget is Material) {
      final RenderObject? box = up.findRenderObject();
      if (box is RenderBox && box.hasSize && box.attached) {
        card = uiCoachGlobalRect(box);
      }
    }
    if (widget is Dialog || widget is AlertDialog) {
      inDialog = true;
      return false;
    }
    return true;
  });
  return inDialog ? card : null;
}

/// The shade, the hole and the bubble for one step, laid over everything in
/// the overlay.
///
/// A step naming several spots is a choice (Yes or Not now), so one hole is
/// cut around all of them and the tap goes to the spot it landed on. A spot
/// inside a dialog lights the whole card, so the dialog can be read; the
/// bubble still points at the spot, and a tap on the card away from it is a
/// miss.
class UiCoachLayer extends StatelessWidget {
  const UiCoachLayer({super.key, required this.spots, required this.label, required this.onTap, required this.onMiss, this.onSkip});

  /// The spots of the step, first the one the bubble points at.
  final List<MapEntry<String, UiCoachSpot>> spots;

  final UiCoachLabel label;
  final ValueChanged<String> onTap;
  /// The shade was tapped away from the hole, at this global position.
  final ValueChanged<Offset> onMiss;

  /// Offered as a pill, when the first spot may be left undone.
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final UiCoachSpot first = spots.first.value;
    final Rect? target = first.box;
    final RenderObject? overlay = Overlay.of(context).context.findRenderObject();
    if (target == null || overlay is! RenderBox || !overlay.hasSize) {
      return const SizedBox.shrink();
    }
    // Everything below is in the overlay's own space, which need not start at
    // the top of the screen, nor be at the screen's scale: a phone drawn
    // smaller inside a frame (the studio's preview) is scaled, and a plain
    // shift would put the hole off its target by more the further it is from
    // the corner.
    Rect toLocal(Rect global) =>
        Rect.fromPoints(overlay.globalToLocal(global.topLeft), overlay.globalToLocal(global.bottomRight));
    final BuildContext? seat = first.key.currentContext;
    final Rect? card = seat == null ? null : uiCoachDialogCard(seat);
    final Rect globalHole = card ?? _around() ?? target.inflate(first.input ? 6 : 2);
    final Rect hole = toLocal(globalHole);
    final Rect local = toLocal(target);
    final Size screen = overlay.size;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final UiCoachPlacement place = UiCoachPlacement.of(
      target: local,
      screen: screen,
      padding: MediaQuery.paddingOf(context),
      avoid: card == null ? null : toLocal(card),
    );
    final bool bubble = first.text.isNotEmpty || !label.isEmpty || onSkip != null;
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (TapUpDetails tap) => _tapped(tap.globalPosition, globalHole, card != null),
            child: CustomPaint(
              painter: UiCoachShadePainter(hole: hole, color: scheme.scrim.withValues(alpha: 0.75)),
            ),
          ),
        ),
        if (bubble && card != null) _connector(place, local, toLocal(card), screen, scheme.inversePrimary),
        if (bubble)
          Positioned(
            left: place.left,
            width: place.width,
            top: place.below ? place.edge : null,
            bottom: place.below ? null : place.edge,
            // Names the spot the bubble belongs to: an inspector that finds
            // the bubble under its pointer can show the `CoachTarget` that
            // wrote it. It changes nothing else.
            child: MetaData(
              metaData: first.key,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: place.maxHeight),
                child: UiCoachBubble(text: first.text, label: label, below: place.below, arrowLeft: place.arrowLeft, onSkip: onSkip),
              ),
            ),
          ),
      ],
    );
  }

  /// The box around every spot of a choice, or null for one spot.
  Rect? _around() {
    if (spots.length < 2) {
      return null;
    }
    Rect? around;
    for (final MapEntry<String, UiCoachSpot> spot in spots) {
      final Rect? box = spot.value.box;
      if (box != null) {
        around = around == null ? box : around.expandToInclude(box);
      }
    }
    return around;
  }

  void _tapped(Offset where, Rect hole, bool inCard) {
    if (!hole.contains(where)) {
      onMiss(where);
      return;
    }
    for (final MapEntry<String, UiCoachSpot> spot in spots) {
      if (spot.value.box?.inflate(8).contains(where) ?? false) {
        onTap(spot.key);
        return;
      }
    }
    // One spot, and the hole is only its own box grown a little.
    if (spots.length == 1 && !inCard) {
      onTap(spots.first.key);
      return;
    }
    onMiss(where);
  }
}

/// The line from the bubble's arrow, across a dialog, to the spot in it.
Widget _connector(UiCoachPlacement place, Rect target, Rect dialog, Size screen, Color color) {
  const double thickness = 3;
  const double stop = 6;
  final double x = place.left + place.arrowLeft + UiCoachPlacement.arrowWidth / 2 - thickness / 2;
  final double start = place.below ? dialog.bottom + UiCoachPlacement.gap : dialog.top - UiCoachPlacement.gap;
  final double end = place.below ? target.bottom + stop : target.top - stop;
  final double length = (end - start).abs();
  if (length <= 0) {
    return const SizedBox.shrink();
  }
  return Positioned(
    left: x,
    top: place.below ? end : null,
    bottom: place.below ? null : screen.height - end,
    width: thickness,
    height: length,
    child: ColoredBox(color: color),
  );
}

/// Shades everything but [hole], a rounded rectangle.
class UiCoachShadePainter extends CustomPainter {
  const UiCoachShadePainter({required this.hole, required this.color});

  final Rect hole;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Path shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(hole, const Radius.circular(12)));
    canvas.drawPath(shade, Paint()..color = color);
  }

  @override
  bool shouldRepaint(UiCoachShadePainter old) => old.hole != hole || old.color != color;
}

/// Where the bubble goes for one target: clamped inside the safe area, on
/// whichever side of the target has more room, its arrow at the target.
@immutable
class UiCoachPlacement {
  const UiCoachPlacement({
    required this.left,
    required this.width,
    required this.edge,
    required this.below,
    required this.maxHeight,
    required this.arrowLeft,
  });

  /// The bubble's left edge and width.
  final double left;
  final double width;

  /// Its top edge when it hangs below the target, or its bottom edge
  /// (measured up from the bottom) when it sits above.
  final double edge;

  /// Whether it is under the target, arrow pointing up.
  final bool below;

  /// The tallest it may grow before its words scroll.
  final double maxHeight;

  /// The arrow's left edge, inside the bubble.
  final double arrowLeft;

  static const double maxWidth = 340;
  static const double margin = 12;
  static const double gap = 4;
  static const double arrowWidth = 20;
  static const double arrowHeight = 10;
  static const double radius = 14;

  /// The least room a bubble is given; a target leaving less on both sides
  /// is overlapped rather than the bubble shrunk to nothing.
  static const double minHeight = 120;

  /// Places the bubble for [target] on a [screen] inset by [padding]. [avoid]
  /// is a dialog the target sits in: the bubble goes clear of it.
  factory UiCoachPlacement.of({required Rect target, required Size screen, required EdgeInsets padding, Rect? avoid}) {
    final Rect anchor = avoid ?? target;
    final Rect safe = Rect.fromLTRB(
      padding.left + margin,
      padding.top + margin,
      screen.width - padding.right - margin,
      screen.height - padding.bottom - margin,
    );
    final double width = safe.width < maxWidth ? safe.width.clamp(0, maxWidth) : maxWidth;
    final double left = (target.center.dx - width / 2).clamp(safe.left, (safe.right - width).clamp(safe.left, double.infinity));
    final bool below = safe.bottom - anchor.bottom >= anchor.top - safe.top;
    final double room = below ? safe.bottom - (anchor.bottom + gap) : (anchor.top - gap) - safe.top;
    final double maxHeight = (room < minHeight ? minHeight : room).clamp(0, safe.height.clamp(0, double.infinity));
    final double edgeY = below
        ? (anchor.bottom + gap).clamp(safe.top, (safe.bottom - maxHeight).clamp(safe.top, double.infinity))
        : (anchor.top - gap).clamp((safe.top + maxHeight).clamp(double.negativeInfinity, safe.bottom), safe.bottom);
    return UiCoachPlacement(
      left: left,
      width: width,
      edge: below ? edgeY : screen.height - edgeY,
      below: below,
      maxHeight: maxHeight,
      arrowLeft: (target.center.dx - left - arrowWidth / 2).clamp(
        radius,
        (width - radius - arrowWidth).clamp(radius, double.infinity),
      ),
    );
  }
}

/// The hint card: a rounded card in the theme's inverse surface with an arrow
/// at the target, the label and dashes, the hint, and a skip pill.
class UiCoachBubble extends StatelessWidget {
  const UiCoachBubble({
    super.key,
    required this.text,
    required this.label,
    required this.below,
    required this.arrowLeft,
    this.onSkip,
  });

  final String text;
  final UiCoachLabel label;
  final bool below;
  final double arrowLeft;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color card = scheme.inverseSurface;
    final Color on = scheme.onInverseSurface;
    final Widget arrow = Semantics(
      identifier: below ? 'coach_arrow_up' : 'coach_arrow_down',
      child: Row(
        children: <Widget>[
          SizedBox(width: arrowLeft),
          CustomPaint(
            size: const Size(UiCoachPlacement.arrowWidth, UiCoachPlacement.arrowHeight),
            painter: UiCoachArrowPainter(color: card, up: below),
          ),
        ],
      ),
    );
    final Widget body = Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: card,
          borderRadius: const BorderRadius.all(Radius.circular(UiCoachPlacement.radius)),
          boxShadow: <BoxShadow>[
            BoxShadow(color: scheme.shadow.withValues(alpha: 0.3), blurRadius: 32, offset: const Offset(0, 12)),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (!label.isEmpty) ...<Widget>[
                _LabelRow(label: label, scheme: scheme),
                if (text.isNotEmpty) const SizedBox(height: 10),
              ],
              if (text.isNotEmpty)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.touch_app, size: 32, color: on),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: uiCoachSpans(text)),
                        style: TextStyle(color: on, fontSize: 16, height: 1.4),
                      ),
                    ),
                  ],
                ),
              if (onSkip != null) ...<Widget>[
                const SizedBox(height: 12),
                Semantics(
                  identifier: 'coach_skip',
                  child: FilledButton(
                    onPressed: onSkip,
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.inversePrimary,
                      foregroundColor: card,
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('SKIP', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    // An overlay entry has no Material above it, and Text without one is
    // drawn in the debug style.
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[if (below) arrow, body, if (!below) arrow],
      ),
    );
  }
}

/// The caps label and, when the parts are counted, one dash per part.
class _LabelRow extends StatelessWidget {
  const _LabelRow({required this.label, required this.scheme});

  final UiCoachLabel label;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final int of = label.of ?? 0;
    final double dash = of > 6 ? 8 : 14;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Text(
            label.caps,
            style: TextStyle(color: scheme.inversePrimary, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.5),
          ),
        ),
        if (label.counted)
          for (int part = 1; part <= of; part++)
            Container(
              key: ValueKey<String>('coach_dash_${part <= label.stage! ? 'done' : 'todo'}_$part'),
              width: dash,
              height: 4,
              margin: const EdgeInsets.only(left: 4, top: 5),
              decoration: BoxDecoration(
                color: part <= label.stage! ? scheme.inversePrimary : scheme.onInverseSurface.withValues(alpha: 0.3),
                borderRadius: const BorderRadius.all(Radius.circular(2)),
              ),
            ),
      ],
    );
  }
}

/// [text] split on `**`, the words between the marks bold.
List<InlineSpan> uiCoachSpans(String text) {
  final List<String> parts = text.split('**');
  return <InlineSpan>[
    for (int index = 0; index < parts.length; index++)
      if (parts[index].isNotEmpty)
        TextSpan(
          text: parts[index],
          style: index.isOdd ? const TextStyle(fontWeight: FontWeight.w800) : null,
        ),
  ];
}

/// The bubble's arrow, a triangle in the card's colour.
class UiCoachArrowPainter extends CustomPainter {
  const UiCoachArrowPainter({required this.color, required this.up});

  final Color color;

  /// Whether the point is at the top.
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = up
        ? (Path()
            ..moveTo(0, size.height)
            ..lineTo(size.width / 2, 0)
            ..lineTo(size.width, size.height))
        : (Path()
            ..moveTo(0, 0)
            ..lineTo(size.width / 2, size.height)
            ..lineTo(size.width, 0));
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(UiCoachArrowPainter old) => old.color != color || old.up != up;
}
