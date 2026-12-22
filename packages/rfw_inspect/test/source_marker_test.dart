import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/formats.dart';
import 'package:rfw/rfw.dart';
import 'package:rfw_inspect/rfw_inspect.dart';
import 'package:rfw_ui/rfw_ui.dart';

const String file = 'page.rfwtxt';

const String text = '''
import ui;
widget root = Column(
  children: [
    Row(
      children: [
        Expanded(flex: 2, child: SizedBox(height: 10.0, child: ColoredBox(color: 0xFF00FF00))),
        SizedBox(width: 100.0, height: 10.0),
        Spacer(),
      ],
    ),
    SizedBox(
      height: 100.0,
      child: Stack(
        children: [
          Positioned(start: 10.0, top: 20.0, width: 30.0, height: 40.0, child: ColoredBox(color: 0xFF0000FF)),
        ],
      ),
    ),
    Padding(padding: [8.0], child: SizedBox(width: 50.0, height: 50.0, child: ColoredBox(color: 0xFFFF0000))),
    Rotation(turns: 0.0, child: Scale(scale: 1.0, child: SizedBox(width: 20.0, height: 20.0, child: ColoredBox(color: 0xFFFFFF00)))),
  ],
);
''';

Future<void> pumpPage(WidgetTester tester, {required bool markers}) async {
  UiRuntime.decorateLocal = null;
  if (markers) {
    enableInspect();
  }
  addTearDown(() => UiRuntime.decorateLocal = null);
  final Runtime runtime = createUiRuntime()
    ..update(uiLibraryName, createUiWidgets())
    ..update(
      const LibraryName(<String>['test']),
      parseLibraryFile(text, sourceIdentifier: file),
    );
  addTearDown(runtime.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: UiRemoteWidget(
        runtime: runtime,
        data: DynamicContent(),
        widget: const FullyQualifiedWidgetName(
          LibraryName(<String>['test']),
          'root',
        ),
      ),
    ),
  );
}

/// Every render object under the page, with its type and its rectangle on screen.
List<String> layout(WidgetTester tester) {
  final out = <String>[];
  void visit(RenderObject node) {
    if (node is RenderBox) {
      out.add(
        '${node.runtimeType} ${MatrixUtils.transformRect(node.getTransformTo(null), Offset.zero & node.size)}',
      );
    } else {
      out.add('${node.runtimeType}');
    }
    node.visitChildren(visit);
  }

  visit(tester.renderObject(find.byType(UiRemoteWidget)));
  return out;
}

void main() {
  test('lineAndColumn counts from one, in UTF-16 code units', () {
    expect(RfwSourceMarker.lineAndColumn('ab\ncd', 0), (line: 1, column: 1));
    expect(RfwSourceMarker.lineAndColumn('ab\ncd', 2), (line: 1, column: 3));
    expect(RfwSourceMarker.lineAndColumn('ab\ncd', 3), (line: 2, column: 1));
    expect(RfwSourceMarker.lineAndColumn('ab\r\ncd', 5), (line: 2, column: 2));
    expect(RfwSourceMarker.lineAndColumn('ab\ncd', 5), (line: 2, column: 3));
  });

  test('lineAndColumn clamps an offset outside the text', () {
    expect(RfwSourceMarker.lineAndColumn('ab\ncd', 99), (line: 2, column: 3));
    expect(RfwSourceMarker.lineAndColumn('ab\ncd', -4), (line: 1, column: 1));
    expect(RfwSourceMarker.lineAndColumn('', 7), (line: 1, column: 1));
  });

  testWidgets('not enabled: no marker in the tree', (
    WidgetTester tester,
  ) async {
    expect(UiRuntime.decorateLocal, isNull);
    await pumpPage(tester, markers: false);
    expect(find.byType(RfwSourceMarker), findsNothing);
    expect(find.byType(ColoredBox), findsNWidgets(4));
  });

  testWidgets(
    'enabled: a marker per call, with its name, file, line and column',
    (WidgetTester tester) async {
      await pumpPage(tester, markers: true);
      final List<RfwSourceMarker> markers = tester
          .widgetList<RfwSourceMarker>(find.byType(RfwSourceMarker))
          .toList();
      expect(markers.map((RfwSourceMarker m) => m.name), <String>[
        'Column',
        'Row',
        'Expanded',
        'SizedBox',
        'ColoredBox',
        'SizedBox',
        'Spacer',
        'SizedBox',
        'Stack',
        'Positioned',
        'ColoredBox',
        'Padding',
        'SizedBox',
        'ColoredBox',
        'Rotation',
        'Scale',
        'SizedBox',
        'ColoredBox',
      ]);
      for (final m in markers) {
        expect(m.source.start.source, file);
        expect(text.substring(m.source.start.offset), startsWith('${m.name}('));
      }
      final RfwSourceMarker padding = markers.singleWhere(
        (RfwSourceMarker m) => m.name == 'Padding',
      );
      expect(RfwSourceMarker.lineAndColumn(text, padding.source.start.offset), (
        line: 19,
        column: 5,
      ));
      expect(RfwSourceMarker.lineAndColumn(text, padding.source.end.offset), (
        line: 19,
        column: 110,
      ));
      final RfwSourceMarker expanded = markers.singleWhere(
        (RfwSourceMarker m) => m.name == 'Expanded',
      );
      expect(
        RfwSourceMarker.lineAndColumn(text, expanded.source.start.offset),
        (line: 6, column: 9),
      );
    },
  );

  testWidgets(
    'enabled: Expanded, Spacer and Positioned lay out exactly as with it off',
    (WidgetTester tester) async {
      await pumpPage(tester, markers: false);
      final List<String> off = layout(tester);
      final Rect greenOff = tester.getRect(find.byType(ColoredBox).first);
      await tester.pumpWidget(const SizedBox());
      await pumpPage(tester, markers: true);
      expect(tester.takeException(), isNull);
      expect(layout(tester), off);
      expect(tester.getRect(find.byType(ColoredBox).first), greenOff);
      // Expanded(flex: 2) beside a 100 wide box and Spacer(flex: 1) on an 800 wide screen.
      expect(greenOff.width, (800.0 - 100.0) * 2 / 3);
      final Rect blue = tester.getRect(find.byType(ColoredBox).at(1));
      expect(
        blue.topLeft - tester.getTopLeft(find.byType(Stack)),
        const Offset(10.0, 20.0),
      );
      expect(blue.size, const Size(30.0, 40.0));
    },
  );

  testWidgets('markersAt: innermost marker first', (WidgetTester tester) async {
    await pumpPage(tester, markers: true);
    final Offset red = tester.getCenter(find.byType(ColoredBox).at(2));
    final result = HitTestResult();
    tester.binding.hitTestInView(result, red, tester.view.viewId);
    final List<RfwSourceMarker> picked = RfwSourceMarker.markersAt(
      tester.element(find.byType(UiRemoteWidget)),
      result,
    );
    expect(picked.map((RfwSourceMarker m) => m.name), <String>[
      'ColoredBox',
      'SizedBox',
      'Padding',
      'Column',
    ]);
    // The red ColoredBox inside the Padding, not the green or blue one.
    expect(
      RfwSourceMarker.lineAndColumn(text, picked.first.source.start.offset),
      (line: 19, column: 79),
    );
  });

  testWidgets(
    'markersAt: widgets whose render object does not hit-test itself are found',
    (WidgetTester tester) async {
      await pumpPage(tester, markers: true);
      final Offset yellow = tester.getCenter(find.byType(ColoredBox).last);
      final result = HitTestResult();
      tester.binding.hitTestInView(result, yellow, tester.view.viewId);
      final List<RfwSourceMarker> picked = RfwSourceMarker.markersAt(
        tester.element(find.byType(UiRemoteWidget)),
        result,
      );
      // Rotation and Scale build a RenderTransform, which never adds itself to the path.
      expect(picked.map((RfwSourceMarker m) => m.name), <String>[
        'ColoredBox',
        'SizedBox',
        'Scale',
        'Rotation',
        'Column',
      ]);
      expect(
        RfwSourceMarker.lineAndColumn(text, picked[3].source.start.offset),
        (line: 20, column: 5),
      );
    },
  );

  testWidgets(
    'markersAt: a widget with no render object of its own sorts inside its parent',
    (WidgetTester tester) async {
      await pumpPage(tester, markers: true);
      final Offset green = tester.getCenter(find.byType(ColoredBox).first);
      final result = HitTestResult();
      tester.binding.hitTestInView(result, green, tester.view.viewId);
      final List<RfwSourceMarker> picked = RfwSourceMarker.markersAt(
        tester.element(find.byType(UiRemoteWidget)),
        result,
      );
      // Expanded has no render object; its nearest one is the SizedBox's, so it
      // comes straight after the SizedBox, before the Row.
      expect(picked.map((RfwSourceMarker m) => m.name), <String>[
        'ColoredBox',
        'SizedBox',
        'Expanded',
        'Row',
        'Column',
      ]);
    },
  );

  testWidgets('markersAt: nothing when not enabled', (
    WidgetTester tester,
  ) async {
    await pumpPage(tester, markers: false);
    final result = HitTestResult();
    tester.binding.hitTestInView(
      result,
      tester.getCenter(find.byType(ColoredBox).last),
      tester.view.viewId,
    );
    expect(
      RfwSourceMarker.markersAt(
        tester.element(find.byType(UiRemoteWidget)),
        result,
      ),
      isEmpty,
    );
  });
}
