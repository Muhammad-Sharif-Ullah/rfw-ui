import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/formats.dart' show parseLibraryFile;
import 'package:rfw/rfw.dart';
import 'package:rfw_ui/rfw_ui.dart';
// The painter is not public; its hole is what the scaled test measures.
// ignore: implementation_imports
import 'package:rfw_ui/src/actions/coach_overlay.dart' show UiCoachShadePainter;

const LibraryName _main = LibraryName(<String>['main']);

class _Harness {
  _Harness(this.store, this.events);

  final UiStore store;
  final List<(String, DynamicMap)> events;

  List<String> get names => <String>[for (final (String name, DynamicMap _) in events) name];
}

Future<_Harness> _pump(WidgetTester tester, String source, {Map<String, Object?> seed = const <String, Object?>{}}) async {
  final Runtime runtime = createUiRuntime()
    ..update(uiLibraryName, createUiWidgets())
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

void main() {
  testWidgets('ui.after writes once the delay has passed', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, '''
      widget root = TextButton(child: "Run", onPressed: event "ui.after" { delay: 500, key: "check.done", value: true });
    ''');
    await tester.tap(find.text('Run'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(h.store.get('check.done'), isNull);
    await tester.pump(const Duration(milliseconds: 200));
    expect(h.store.get('check.done'), true);
  });

  testWidgets('ui.after waits are dropped with the screen', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, '''
      widget root = TextButton(child: "Run", onPressed: event "ui.after" { delay: 500, key: "late", value: 1 });
    ''');
    await tester.tap(find.text('Run'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(h.store.get('late'), isNull);
  });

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

  testWidgets('ui.check masks, judges and carries months into years', (WidgetTester tester) async {
    final _Harness h = await _pump(
      tester,
      '''
      widget root = Column(children: [
        TextField(key: "zip", onChanged: event "ui.check" { key: "f.zip", rule: "zip", ok: "f.zipOk" }),
        TextField(key: "dob", onChanged: event "ui.check" { key: "f.dob", rule: "date", ok: "f.dobOk" }),
        TextField(key: "months", onChanged: event "ui.check" { key: "f.timeMonths", rule: "months", ok: "f.monthsOk" }),
        TextField(key: "mail", onChanged: event "ui.check" { key: "f.email", rule: "email", ok: "f.emailOk", live: true }),
        TextField(key: "name", onChanged: event "ui.check" { key: "f.name", rule: "name", ok: "f.nameOk" }),
      ]);
    ''',
      seed: <String, Object?>{
        'f': <String, Object?>{'timeYears': '2'},
      },
    );
    Finder field(String key) => find.byWidgetPredicate((Widget w) => UiKey.matches(w.key, key));

    await tester.enterText(field('zip'), '1234');
    expect(h.store.get('f.zipOk'), false);
    await tester.enterText(field('zip'), '12345');
    expect(h.store.get('f.zip'), '12345');
    expect(h.store.get('f.zipOk'), true);

    await tester.enterText(field('dob'), '01011990');
    expect(h.store.get('f.dob'), '01/01/1990');
    expect(h.store.get('f.dobOk'), true);

    await tester.enterText(field('months'), '15');
    expect(h.store.get('f.timeYears'), '3');
    expect(h.store.get('f.timeMonths'), '3');

    await tester.enterText(field('mail'), 'ada@');
    expect(h.store.get('f.emailOk'), false);
    await tester.enterText(field('mail'), 'ada@example.com');
    expect(h.store.get('f.emailOk'), true);

    // Free text holds its verdict until the field is finished.
    await tester.enterText(field('name'), 'Jo');
    expect(h.store.get('f.name'), 'Jo');
    expect(h.store.get('f.nameOk'), isNull);
    await tester.pump();
  });

  test('the rule table', () {
    expect(uiCheckMask('phone', '8004444444'), '(800) 444-4444');
    expect(uiCheckMask('ssn', '512447781'), '512-44-7781');
    expect(uiCheckMask('expiry', '1229'), '12/29');
    expect(uiCheckMask('initial', ' q'), 'Q');
    expect(uiCheckMask('name', 'Ada'), 'Ada');

    final Map<String, List<String>> pass = <String, List<String>>{
      'name': <String>['Jo', "O'Neil"],
      'initial': <String>['', 'Q'],
      'state': <String>['CA'],
      'zip': <String>['90210'],
      'address': <String>['12 Main'],
      'phone': <String>['', '(800) 444-4444'],
      'requiredPhone': <String>['(800) 444-4444'],
      'email': <String>['', 'a.b@x.co'],
      'requiredEmail': <String>['a@x.io'],
      'date': <String>['01/01/1990'],
      'dob': <String>['01/01/1990'],
      'ssn': <String>['512-44-7781'],
      'driverLicense': <String>['D12345'],
      'employer': <String>['7-Eleven'],
      'number': <String>['12.5'],
      'years': <String>['3'],
      'months': <String>['', '11'],
      'routing': <String>['011000015'],
      'account': <String>['1234'],
      'card': <String>['4111111111111111'],
      'expiry': <String>['12/29'],
      'cvv': <String>['123'],
      'text': <String>['x'],
      'unknown': <String>[''],
    };
    final Map<String, List<String>> fail = <String, List<String>>{
      'name': <String>['J', '1Jo'],
      'initial': <String>['QQ'],
      'state': <String>['C'],
      'zip': <String>['9021'],
      'address': <String>['Main'],
      'phone': <String>['800'],
      'requiredPhone': <String>['', '+1 800 444 4444'],
      'email': <String>['a@b', '.a@x.co', 'a..b@x.co'],
      'requiredEmail': <String>[''],
      'date': <String>['02/30/1990', '01/01/2020', '1/1/1990'],
      'dob': <String>['01/01/1890'],
      'ssn': <String>['512-44'],
      'driverLicense': <String>['D1'],
      'employer': <String>['12345', 'AB'],
      'number': <String>['', 'x'],
      'years': <String>['123'],
      'months': <String>['12'],
      'routing': <String>['011000016'],
      'account': <String>['123'],
      'card': <String>['4111'],
      'expiry': <String>['13/29'],
      'cvv': <String>['12'],
      'text': <String>['  '],
    };
    pass.forEach((String rule, List<String> values) {
      for (final String v in values) {
        expect(uiCheckPasses(rule, v), isTrue, reason: '$rule should pass "$v"');
      }
    });
    fail.forEach((String rule, List<String> values) {
      for (final String v in values) {
        expect(uiCheckPasses(rule, v), isFalse, reason: '$rule should fail "$v"');
      }
    });
  });

  testWidgets('ui.filter keeps the rows containing the text, from text or a field value', (WidgetTester tester) async {
    final _Harness h = await _pump(
      tester,
      '''
      widget root = Column(children: [
        TextField(onChanged: event "ui.filter" { from: "all", into: "shown" }),
        TextButton(child: "Bob", onPressed: event "ui.filter" { from: "all", into: "shown", text: " BOB " }),
      ]);
    ''',
      seed: <String, Object?>{
        'all': <Object?>[
          <String, Object?>{'name': 'Ada', 'city': 'London'},
          <String, Object?>{'name': 'Bob', 'city': 'Paris'},
        ],
      },
    );
    await tester.enterText(find.byType(TextField), 'lon');
    expect(h.store.get('shown'), <Object?>[
      <String, Object?>{'name': 'Ada', 'city': 'London'},
    ]);
    await tester.tap(find.text('Bob'));
    expect((h.store.get('shown')! as List<Object?>).single, <String, Object?>{'name': 'Bob', 'city': 'Paris'});
    await tester.enterText(find.byType(TextField), '');
    expect(h.store.get('shown'), hasLength(2));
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
      ..update(uiLibraryName, createUiWidgets())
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
      ..update(uiLibraryName, createUiWidgets())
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
}
