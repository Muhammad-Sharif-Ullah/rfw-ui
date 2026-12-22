import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/formats.dart';
import 'package:rfw/rfw.dart';
import 'package:rfw_inspect/rfw_inspect.dart';
import 'package:rfw_ui/rfw_ui.dart';

const String file = 'pages/home.rfwtxt';

/// A tappable text inside a Container: the `Text(` call is on line 7, columns
/// 12 to 34.
const String text = '''
import ui;

widget root = Container(
  padding: [24.0],
  child: GestureDetector(
    onTap: event "tapped" {},
    child: Text(text: ['Tap me']),
  ),
);
''';

/// The page under an [InspectLayer] above the app's navigator, as an
/// authoring tool mounts it, with what it reports.
class _Harness {
  final List<InspectPick> picks = <InspectPick>[];
  final List<String> events = <String>[];
  int cancels = 0;
  bool on = false;
  late StateSetter setState;

  Future<void> pump(WidgetTester tester) async {
    enableInspect();
    addTearDown(() => UiRuntime.decorateLocal = null);
    final Runtime runtime = createUiRuntime()
      ..update(uiLibraryName, createUiWidgets())
      ..update(
        const LibraryName(<String>['main']),
        parseLibraryFile(text, sourceIdentifier: file),
      );
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (BuildContext context, StateSetter set) {
          setState = set;
          return MaterialApp(
            builder: (BuildContext context, Widget? child) => InspectLayer(
              on: on,
              textOf: (String path) => path == file ? text : null,
              onPick: (InspectPick pick) => set(() {
                picks.add(pick);
                on = false;
              }),
              onCancel: () => set(() {
                cancels++;
                on = false;
              }),
              child: child!,
            ),
            home: UiRemoteWidget(
              runtime: runtime,
              data: DynamicContent(),
              widget: const FullyQualifiedWidgetName(
                LibraryName(<String>['main']),
                'root',
              ),
              onEvent: (String name, DynamicMap _) => events.add(name),
            ),
          );
        },
      ),
    );
  }

  Future<void> turn(WidgetTester tester, bool value) async {
    setState(() => on = value);
    await tester.pump();
  }
}

void main() {
  testWidgets('off: no layer, taps reach the page', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness();
    await harness.pump(tester);
    expect(find.byKey(InspectLayer.overlayKey), findsNothing);
    await tester.tap(find.text('Tap me'));
    expect(harness.events, <String>['tapped']);
  });

  testWidgets('hover outlines the widget and labels it', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness();
    await harness.pump(tester);
    await harness.turn(tester, true);

    final TestGesture mouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Tap me')));
    await tester.pump();

    expect(find.text('Text · $file:7'), findsOne);
    expect(find.byKey(InspectLayer.outlineKey), findsOne);
    expect(
      tester.getRect(find.byKey(InspectLayer.outlineKey)),
      tester.getRect(find.text('Tap me')),
    );
  });

  testWidgets('a click picks the innermost call and never reaches the page', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness();
    await harness.pump(tester);
    await harness.turn(tester, true);

    await tester.tap(find.text('Tap me'), warnIfMissed: false);
    await tester.pump();

    expect(harness.picks, <InspectPick>[
      (
        file: file,
        line: 7,
        column: 12,
        endLine: 7,
        endColumn: 34,
        widget: 'Text',
      ),
    ]);
    expect(harness.events, isEmpty);
    expect(find.byKey(InspectLayer.overlayKey), findsNothing);

    await tester.tap(find.text('Tap me'));
    expect(harness.events, <String>['tapped']);
  });

  testWidgets('Esc cancels without a pick', (WidgetTester tester) async {
    final _Harness harness = _Harness();
    await harness.pump(tester);
    await harness.turn(tester, true);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(harness.cancels, 1);
    expect(harness.picks, isEmpty);

    // Off, Esc is not the layer's.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(harness.cancels, 1);
  });

  group('a layer drawn over the page', () {
    /// The page wraps its text in `Spot`, a local widget whose box carries
    /// [spotKey]: the call is on line 4.
    const String spotted = '''
import ui;
import spots;

widget root = Spot(
  child: Container(
    padding: [24.0],
    child: Text(text: ['Tap me']),
  ),
);
''';
    final GlobalKey spotKey = GlobalKey();

    /// The page with [cover] put over it in the navigator's overlay, as a
    /// coach mark puts its shade and bubble, and inspect mode on.
    Future<List<InspectPick>> pumpCovered(
      WidgetTester tester,
      Widget cover,
    ) async {
      final List<InspectPick> picks = <InspectPick>[];
      enableInspect();
      addTearDown(() => UiRuntime.decorateLocal = null);
      final Runtime runtime = createUiRuntime()
        ..update(uiLibraryName, createUiWidgets())
        ..update(
          const LibraryName(<String>['spots']),
          LocalWidgetLibrary(<String, LocalWidgetBuilder>{
            'Spot': (BuildContext context, DataSource source) =>
                SizedBox(key: spotKey, child: source.child(<Object>['child'])),
          }),
        )
        ..update(
          const LibraryName(<String>['main']),
          parseLibraryFile(spotted, sourceIdentifier: file),
        );
      addTearDown(runtime.dispose);
      final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          builder: (BuildContext context, Widget? child) => InspectLayer(
            on: true,
            textOf: (String path) => path == file ? spotted : null,
            onPick: picks.add,
            onCancel: () {},
            child: child!,
          ),
          home: UiRemoteWidget(
            runtime: runtime,
            data: DynamicContent(),
            widget: const FullyQualifiedWidgetName(
              LibraryName(<String>['main']),
              'root',
            ),
          ),
        ),
      );
      final OverlayEntry entry = OverlayEntry(
        builder: (BuildContext _) => cover,
      );
      navigator.currentState!.overlay!.insert(entry);
      addTearDown(
        () => entry
          ..remove()
          ..dispose(),
      );
      await tester.pump();
      return picks;
    }

    testWidgets('a shade over the page is looked through', (
      WidgetTester tester,
    ) async {
      final List<InspectPick> picks = await pumpCovered(
        tester,
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: const SizedBox.expand(),
        ),
      );

      await tester.tapAt(tester.getCenter(find.text('Tap me')));
      await tester.pump();

      expect(picks.single.widget, 'Text');
      expect(picks.single.line, 7);
    });

    testWidgets('a bubble that names a spot picks the call above it', (
      WidgetTester tester,
    ) async {
      final List<InspectPick> picks = await pumpCovered(
        tester,
        Stack(
          children: <Widget>[
            const Positioned.fill(child: ColoredBox(color: Color(0x80000000))),
            Positioned(
              left: 0,
              top: 300,
              width: 200,
              height: 40,
              child: MetaData(
                metaData: spotKey,
                behavior: HitTestBehavior.opaque,
                child: const SizedBox.expand(key: Key('bubble')),
              ),
            ),
          ],
        ),
      );

      // Hovering it outlines the bubble, labelled with the spot's call.
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byKey(const Key('bubble'))));
      await tester.pump();
      expect(find.text('Spot · $file:4'), findsOne);
      expect(
        tester.getRect(find.byKey(InspectLayer.outlineKey)),
        tester.getRect(find.byKey(const Key('bubble'))),
      );

      await tester.tapAt(tester.getCenter(find.byKey(const Key('bubble'))));
      await tester.pump();
      expect(picks.single.widget, 'Spot');
      expect(picks.single.line, 4);

      // Away from the bubble, the shade is looked through.
      await tester.tapAt(tester.getCenter(find.text('Tap me')));
      await tester.pump();
      expect(picks.last.widget, 'Text');
    });
  });
}
