import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/formats.dart' show parseLibraryFile;
import 'package:rfw/rfw.dart';
import 'package:rfw_coach/rfw_coach.dart';
// The painter is not exported; its hole is what the scaled test measures.
import 'package:rfw_coach/src/coach_overlay.dart' show UiCoachLayer, UiCoachShadePainter;
import 'package:rfw_ui/rfw_ui.dart';

const LibraryName _main = LibraryName(<String>['main']);

class _Harness {
  _Harness(this.store, this.events);

  final UiStore store;
  final List<(String, DynamicMap)> events;

  List<String> get names => <String>[for (final (String name, DynamicMap _) in events) name];
}

Future<_Harness> _pump(WidgetTester tester, String source, {Map<String, Object?> seed = const <String, Object?>{}}) async {
  final Runtime runtime = createUiRuntime()
    ..update(uiLibraryName, createUiWidgets(addons: const <UiAddon>[UiCoachAddon()]))
    ..update(_main, parseLibraryFile('import ui;\n$source'));
  addTearDown(runtime.dispose);
  final DynamicContent data = DynamicContent();
  final UiStore store = UiStore(data)..setAll(seed);
  final List<(String, DynamicMap)> events = <(String, DynamicMap)>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: UiRemoteWidget(
          runtime: runtime,
          data: data,
          store: store,
          widget: const FullyQualifiedWidgetName(_main, 'root'),
          onEvent: (String name, DynamicMap args) => events.add((name, args)),
        ),
      ),
    ),
  );
  await tester.pump();
  return _Harness(store, events);
}

/// Lets the coach's post-frame waits run out.
Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

final Finder _hint = find.text('Tap here please', findRichText: true);

const String _coachPage = '''
  widget root = Column(children: [
    CoachTarget(
      id: "go",
      text: "Tap **here** please",
      label: "Practice",
      onTap: event "went" {},
      child: TextButton(child: "Go", onPressed: event "went" {}),
    ),
    TextButton(child: "Show", onPressed: event "ui.coach" { ids: ["missing", "go"] }),
    TextButton(child: "Hide", onPressed: event "ui.coach" { ids: [] }),
    TextButton(child: "Elsewhere", onPressed: event "ui.set" { key: "x", value: 1 }),
    CoachTarget(id: "next", child: TextButton(child: "Next", onPressed: event "ui.step" { key: "page", value: "b" })),
    TextButton(child: "Back", onPressed: event "ui.undo" { else: event "nav.back" { from: "undo" } }),
  ]);
''';

/// The coach add-on, keeping the session it opened so a test can ask it.
class _Spy extends UiCoachAddon {
  UiCoachSession? session;

  @override
  UiCoachSession open(UiAddonScreen screen) => session = super.open(screen);
}

void main() {
  testWidgets('ui.step records, ui.undo restores, and fires else when there is nothing left', (WidgetTester tester) async {
    final _Harness h = await _pump(
      tester,
      '''
      widget root = Column(children: [
        TextButton(child: "B", onPressed: event "ui.step" { key: "page", value: "b" }),
        TextButton(child: "C", onPressed: event "ui.step" { key: "page", value: "c" }),
        TextButton(child: "Fresh", onPressed: event "ui.step" { key: "never", value: 1 }),
        TextButton(child: "Back", onPressed: event "ui.undo" { else: event "nav.back" { from: "undo" } }),
        Text(text: data.page),
      ]);
    ''',
      seed: <String, Object?>{'page': 'a'},
    );
    await tester.tap(find.text('B'));
    await tester.tap(find.text('B'));
    await tester.tap(find.text('C'));
    // A key that held nothing before has nothing to go back to.
    await tester.tap(find.text('Fresh'));
    await tester.pump();
    expect(find.text('c'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pump();
    expect(h.store.get('page'), 'b');
    await tester.tap(find.text('Back'));
    await tester.pump();
    expect(h.store.get('page'), 'a', reason: 'the second tap on B changed nothing and was not a step');
    expect(h.events, isEmpty);

    await tester.tap(find.text('Back'));
    await tester.pump();
    expect(h.names, <String>['nav.back']);
    expect(h.events.single.$2['from'], 'undo');
  });

  testWidgets('ui.coach shades a CoachTarget, and its hole runs onTap', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, _coachPage, seed: <String, Object?>{'page': 'a'});
    expect(_hint, findsNothing);
    await tester.tap(find.text('Show'));
    await _settle(tester);
    expect(_hint, findsOneWidget, reason: 'the first id on screen wins: "missing" is skipped');
    expect(find.text('PRACTICE'), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.text('Go')));
    await tester.pump();
    expect(h.names, <String>['went']);
    expect(_hint, findsNothing);
  });

  testWidgets('a shade put away before it is first drawn leaves nothing behind', (WidgetTester tester) async {
    final _Spy spy = _Spy();
    final Runtime runtime = createUiRuntime()
      ..update(uiLibraryName, createUiWidgets(addons: <UiAddon>[spy]))
      ..update(_main, parseLibraryFile('import ui;\n$_coachPage'));
    addTearDown(runtime.dispose);
    final DynamicContent data = DynamicContent();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UiRemoteWidget(
            runtime: runtime,
            data: data,
            store: UiStore(data)..setAll(<String, Object?>{'page': 'a'}),
            widget: const FullyQualifiedWidgetName(_main, 'root'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Show'));
    // Frame by frame, until the shade has been put up but not yet drawn.
    for (int i = 0; i < 40 && !spy.session!.coach.showing; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(spy.session!.coach.showing, isTrue);
    expect(find.byType(UiCoachLayer), findsNothing);

    // A page asking again in that frame, the way a lesson re-points its coach.
    await tester.tap(find.text('Hide'));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(UiCoachLayer), findsNothing);
    expect(_hint, findsNothing);
  });

  testWidgets('a wrong tap puts the hint away and the next brings it back; ui.coach with no ids disarms', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _coachPage, seed: <String, Object?>{'page': 'a'});
    await tester.tap(find.text('Show'));
    await _settle(tester);
    expect(_hint, findsOneWidget);

    // The shade.
    await tester.tapAt(const Offset(400, 560));
    await tester.pump();
    expect(_hint, findsNothing);

    // A tap that does not move the walkthrough on.
    await tester.tap(find.text('Elsewhere'));
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);
    expect(_hint, findsOneWidget);

    await tester.tapAt(const Offset(400, 560));
    await tester.pump();
    await tester.tap(find.text('Hide'));
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);
    expect(_hint, findsNothing);
    await tester.tap(find.text('Elsewhere'));
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);
    expect(_hint, findsNothing);
  });

  testWidgets('ui.undo points the coach back where the step left it', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, _coachPage, seed: <String, Object?>{'page': 'a'});
    await tester.tap(find.text('Show'));
    await _settle(tester);
    await tester.tapAt(const Offset(400, 560));
    await tester.pump();

    await tester.tap(find.text('Next'));
    await _settle(tester);
    expect(h.store.get('page'), 'b');
    expect(_hint, findsNothing);

    await tester.tap(find.text('Back'));
    await _settle(tester);
    expect(h.store.get('page'), 'a');
    expect(_hint, findsOneWidget);
    expect(h.events, isEmpty);
  });

  testWidgets('CoachTarget and CoachLabel under a plain RemoteWidget only show the child', (WidgetTester tester) async {
    final Runtime runtime = createUiRuntime()
      ..update(uiLibraryName, createUiWidgets(addons: const <UiAddon>[UiCoachAddon()]))
      ..update(
        _main,
        parseLibraryFile(
          'import ui;\nwidget root = Column(children: [CoachLabel(label: "x"), CoachTarget(id: "a", child: Text(text: "kid"))]);',
        ),
      );
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: RemoteWidget(runtime: runtime, data: DynamicContent(), widget: const FullyQualifiedWidgetName(_main, 'root')),
      ),
    );
    expect(find.text('kid'), findsOneWidget);
  });

  testWidgets('a through target runs its onTap from under the shade', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, '''
      widget root = Column(children: [
        CoachTarget(id: "go", text: "Tap here please", onTap: event "went" {}, child: Text(text: "Go")),
        TextButton(child: "Show", onPressed: event "ui.coach" { ids: ["go"] }),
        // Well clear of the bubble, which sits under the target.
        SizedBox(height: 400),
        CoachTarget(id: "back", through: true, onTap: event "backed" {}, child: Text(text: "Away")),
      ]);
    ''');
    await tester.tap(find.text('Show'));
    await _settle(tester);
    expect(_hint, findsOneWidget);

    await tester.tapAt(tester.getCenter(find.text('Away')));
    await tester.pump();
    expect(h.names, <String>['backed'], reason: 'not a miss: the through target ran');
    expect(_hint, findsNothing);
  });

  testWidgets('the hole sits on its target when the screen is drawn scaled', (WidgetTester tester) async {
    // The studio draws the phone smaller inside a frame, with the navigator
    // (and so the overlay) inside the scaled part.
    final Runtime runtime = createUiRuntime()
      ..update(uiLibraryName, createUiWidgets(addons: const <UiAddon>[UiCoachAddon()]))
      ..update(
        _main,
        parseLibraryFile('''import ui;
          widget root = Padding(padding: { start: 120, top: 300 }, child: Column(crossAxisAlignment: .start, children: [
            CoachTarget(id: "go", text: "Tap here please", child: SizedBox(width: 80, height: 40, child: Text(text: "Go"))),
            TextButton(child: "Show", onPressed: event "ui.coach" { ids: ["go"] }),
          ]));'''),
      );
    addTearDown(runtime.dispose);
    final DynamicContent data = DynamicContent();
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.bottomRight,
          child: Transform.scale(
            scale: 0.5,
            alignment: Alignment.bottomRight,
            child: SizedBox(
              width: 400,
              height: 800,
              child: Navigator(
                onGenerateRoute: (RouteSettings settings) => MaterialPageRoute<void>(
                  builder: (BuildContext context) => Material(
                    child: UiRemoteWidget(
                      runtime: runtime,
                      data: data,
                      store: UiStore(data),
                      widget: const FullyQualifiedWidgetName(_main, 'root'),
                      onEvent: (String name, DynamicMap args) {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Show'));
    await _settle(tester);

    final Finder shade = find.byWidgetPredicate((Widget w) => w is CustomPaint && w.painter is UiCoachShadePainter);
    final Rect hole = ((tester.widget(shade) as CustomPaint).painter! as UiCoachShadePainter).hole;
    final RenderBox paint = tester.renderObject(shade);
    final Rect drawn = Rect.fromPoints(paint.localToGlobal(hole.topLeft), paint.localToGlobal(hole.bottomRight));
    final Rect target = tester.getRect(find.ancestor(of: find.text('Go'), matching: find.byType(SizedBox)).first);
    expect(drawn.contains(target.center), isTrue, reason: 'hole $drawn, target $target');
    expect(drawn.width, lessThan(target.width * 1.5), reason: 'the hole is the target\'s size on screen, not its unscaled size');
  });

  testWidgets('ui.coach finds a CoachTarget inside a dialog', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, '''
      widget Inner = AlertDialog(content: Column(mainAxisSize: "min", children: [
        CoachTarget(id: "inner", text: "Tap here please", onTap: event "inner" {}, child: Text(text: "Inside")),
        TextButton(child: "Point", onPressed: event "ui.coach" { ids: ["inner"] }),
      ]));
      widget root = TextButton(child: "Open", onPressed: event "ui.dialog" { widget: "Inner" });
    ''');
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Point'));
    await _settle(tester);
    expect(_hint, findsOneWidget, reason: 'the dialog\'s target is filed with the screen\'s coach');

    await tester.tapAt(tester.getCenter(find.text('Inside')));
    await tester.pump();
    expect(h.names, <String>['inner']);
  });

  testWidgets('a page change takes the last page\'s shade and step away', (WidgetTester tester) async {
    final Runtime runtime = createUiRuntime()
      ..update(uiLibraryName, createUiWidgets(addons: const <UiAddon>[UiCoachAddon()]))
      ..update(_main, parseLibraryFile('import ui;\n$_coachPage\nwidget other = Column(children: [CoachTarget(id: "go", '
          'text: "Tap here please", child: TextButton(child: "Go", onPressed: event "went" {})), '
          'TextButton(child: "Elsewhere", onPressed: event "ui.set" { key: "x", value: 2 })]);'));
    addTearDown(runtime.dispose);
    final DynamicContent data = DynamicContent();
    final UiStore store = UiStore(data)..setAll(<String, Object?>{'page': 'a'});
    Future<void> show(String page) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UiRemoteWidget(runtime: runtime, data: data, store: store, widget: FullyQualifiedWidgetName(_main, page)),
        ),
      ),
    );

    await show('root');
    await tester.tap(find.text('Show'));
    await _settle(tester);
    expect(_hint, findsOneWidget);

    // The next page files a target of the same name, which the last page's
    // step must not point at: that page never asked for it.
    await show('other');
    await _settle(tester);
    expect(find.byType(UiCoachLayer), findsNothing);
    await tester.tap(find.text('Elsewhere'));
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);
    expect(_hint, findsNothing, reason: 'a wrong tap brings back only this page\'s step');
  });

  testWidgets('ui.undo after a page change undoes that page\'s steps', (WidgetTester tester) async {
    final Runtime runtime = createUiRuntime()
      ..update(uiLibraryName, createUiWidgets(addons: const <UiAddon>[UiCoachAddon()]))
      ..update(
        _main,
        parseLibraryFile('''import ui;
          widget root = Column(children: [
            TextButton(child: "Step", onPressed: event "ui.step" { key: "page", value: "b" }),
            TextButton(child: "Back", onPressed: event "ui.undo" { else: event "nav.back" {} }),
          ]);
          widget other = Column(children: [
            TextButton(child: "Step", onPressed: event "ui.step" { key: "tab", value: "y" }),
            TextButton(child: "Back", onPressed: event "ui.undo" { else: event "nav.back" {} }),
          ]);'''),
      );
    addTearDown(runtime.dispose);
    final DynamicContent data = DynamicContent();
    final UiStore store = UiStore(data)..setAll(<String, Object?>{'page': 'a', 'tab': 'x'});
    final List<String> events = <String>[];
    Future<void> show(String page) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UiRemoteWidget(
            runtime: runtime,
            data: data,
            store: store,
            widget: FullyQualifiedWidgetName(_main, page),
            onEvent: (String name, DynamicMap args) => events.add(name),
          ),
        ),
      ),
    );

    await show('root');
    await tester.tap(find.text('Step'));
    await show('other');
    await tester.tap(find.text('Step'));
    expect(store.get('page'), 'b');
    expect(store.get('tab'), 'y');

    await tester.tap(find.text('Back'));
    expect(store.get('tab'), 'x');
    expect(store.get('page'), 'b', reason: 'root\'s step is not this page\'s');
    await tester.tap(find.text('Back'));
    expect(events, <String>['nav.back']);

    await show('root');
    await tester.tap(find.text('Back'));
    expect(store.get('page'), 'a');
    expect(events, <String>['nav.back']);
  });

  testWidgets('ui.check free text holds its verdict until ui.coachNext while a step is armed', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, '''
      widget root = Column(children: [
        CoachTarget(id: "f", text: "Tap here please", step: true, input: true, child: TextField(
          key: "name",
          onChanged: event "ui.check" { key: "f.name", rule: "name", ok: "f.nameOk", saved: "f.saved" },
          onSubmitted: event "ui.coachNext" {},
        )),
        TextButton(child: "Show", onPressed: event "ui.coach" { ids: ["f"] }),
      ]);
    ''');
    await tester.tap(find.text('Show'));
    await _settle(tester);
    expect(_hint, findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Jo');
    expect(h.store.get('f.name'), 'Jo');
    expect(h.store.get('f.nameOk'), isNull, reason: '"Jo" is a name, and so is "Joanna": not yet');

    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(h.store.get('f.nameOk'), true);
    expect(h.store.get('f.saved'), 'saving');
    await tester.pump(const Duration(milliseconds: 700));
    expect(h.store.get('f.saved'), 'saved');
    await tester.pump(const Duration(milliseconds: 1500));
    expect(h.store.get('f.saved'), '');
    await _settle(tester);
  });

  testWidgets('ui.check free text with no armed step writes its verdict at once', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, '''
      widget root = TextField(onChanged: event "ui.check" { key: "f.name", rule: "name", ok: "f.nameOk" });
    ''');
    await tester.enterText(find.byType(TextField), 'J');
    expect(h.store.get('f.nameOk'), false);
    await tester.enterText(find.byType(TextField), 'Jo');
    expect(h.store.get('f.name'), 'Jo');
    expect(h.store.get('f.nameOk'), true);
  });

  testWidgets('ui.check on a fixed-length rule moves an armed step on once right', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, '''
      widget root = Column(children: [
        CoachTarget(
          id: switch data.f.zipOk { true: "zipDone", default: "f" },
          text: "Type the zip",
          step: true,
          input: true,
          child: TextField(onChanged: event "ui.check" { key: "f.zip", rule: "zip", ok: "f.zipOk", saved: "f.saved" }),
        ),
        CoachTarget(
          id: switch data.f.zipOk { true: "f", default: "later" },
          text: "Next hint",
          step: true,
          child: Text(text: "Second"),
        ),
        TextButton(child: "Show", onPressed: event "ui.coach" { ids: ["f"] }),
      ]);
    ''');
    final Finder next = find.text('Next hint', findRichText: true);
    await tester.tap(find.text('Show'));
    await _settle(tester);
    expect(find.text('Type the zip', findRichText: true), findsOneWidget);

    await tester.enterText(find.byType(TextField), '1234');
    await _settle(tester);
    expect(h.store.get('f.zipOk'), false);
    expect(h.store.get('f.saved'), isNull);
    expect(next, findsNothing);

    await tester.enterText(find.byType(TextField), '12345');
    expect(h.store.get('f.zipOk'), true);
    expect(h.store.get('f.saved'), 'saving');
    await _settle(tester);
    expect(next, findsOneWidget, reason: 'the page moved the name on, and the coach followed it');
    await tester.pump(const Duration(seconds: 3));
    expect(h.store.get('f.saved'), '');
    await _settle(tester);
  });

  testWidgets('a held verdict is written, not advanced, when the step moves on', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, '''
      widget root = Column(children: [
        CoachTarget(id: "f", text: "Tap here please", step: true, input: true, child: TextField(
          onChanged: event "ui.check" { key: "f.name", rule: "name", ok: "f.nameOk" },
          onSubmitted: [event "ui.step" { key: "page", value: "b" }, event "ui.coach" { ids: ["g"] }],
        )),
        CoachTarget(id: "g", text: "Next hint", step: true, onTap: event "ui.coachNext" {}, child: Text(text: "Gee")),
        TextButton(child: "Show", onPressed: event "ui.coach" { ids: ["f"] }),
      ]);
    ''', seed: <String, Object?>{'page': 'a'});
    await tester.tap(find.text('Show'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'Jo');
    expect(h.store.get('f.nameOk'), isNull, reason: 'held');

    // The field is left by a step, not by ui.coachNext: the verdict is written,
    // and the coach goes where the file sent it, not on from the field.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _settle(tester);
    expect(h.store.get('page'), 'Jo', reason: 'the step took the field\'s value');
    expect(h.store.get('f.nameOk'), isTrue, reason: 'the held verdict is written when the step moves on');
    expect(find.text('Next hint', findRichText: true), findsOneWidget);

    // The next step's ui.coachNext has no verdict of its own to write.
    h.store.set('f.nameOk', 'left alone');
    await tester.tapAt(tester.getCenter(find.text('Gee')));
    await _settle(tester);
    expect(h.store.get('f.nameOk'), 'left alone', reason: 'written once, not again by the next step');
    expect(h.store.get('page'), 'Jo', reason: 'nothing else moved');
    expect(find.text('Next hint', findRichText: true), findsOneWidget, reason: 'the same step is asked for again');
  });
}
