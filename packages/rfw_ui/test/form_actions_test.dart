import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/formats.dart' show parseLibraryFile;
import 'package:rfw/rfw.dart';
import 'package:rfw_ui/rfw_ui.dart';

const LibraryName _main = LibraryName(<String>['main']);

class _Harness {
  _Harness(this.store);

  final UiStore store;
}

Future<_Harness> _pump(WidgetTester tester, String source, {Map<String, Object?> seed = const <String, Object?>{}}) async {
  final Runtime runtime = createUiRuntime()
    ..update(uiLibraryName, createUiWidgets())
    ..update(_main, parseLibraryFile('import ui;\n$source'));
  addTearDown(runtime.dispose);
  final DynamicContent data = DynamicContent();
  final UiStore store = UiStore(data)..setAll(seed);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: UiRemoteWidget(runtime: runtime, data: data, store: store, widget: const FullyQualifiedWidgetName(_main, 'root')),
      ),
    ),
  );
  await tester.pump();
  return _Harness(store);
}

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


  testWidgets('ui.check masks, judges and carries months into years', (WidgetTester tester) async {
    final _Harness h = await _pump(
      tester,
      '''
      widget root = Column(children: [
        TextField(key: "zip", onChanged: event "ui.check" { key: "f.zip", rule: "zip", ok: "f.zipOk" }),
        TextField(key: "dob", onChanged: event "ui.check" { key: "f.dob", rule: "date", ok: "f.dobOk" }),
        TextField(key: "months", onChanged: event "ui.check" { key: "f.timeMonths", rule: "months", ok: "f.monthsOk" }),
        TextField(key: "mail", onChanged: event "ui.check" { key: "f.email", rule: "email", ok: "f.emailOk", live: true }),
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

  testWidgets('ui.check free text writes its verdict without a coach', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, '''
      widget root = TextField(onChanged: event "ui.check" { key: "f.name", rule: "name", ok: "f.ok" });
    ''');
    await tester.enterText(find.byType(TextField), 'Jo');
    await tester.pump();
    expect(h.store.get('f.name'), 'Jo');
    expect(h.store.get('f.ok'), true);
  });

  testWidgets('ui.check marks a passing fixed-length field saving, then saved, then nothing', (WidgetTester tester) async {
    final _Harness h = await _pump(tester, '''
      widget root = TextField(onChanged: event "ui.check" { key: "f.zip", rule: "zip", ok: "f.ok", saved: "f.mark" });
    ''');
    await tester.enterText(find.byType(TextField), '1234');
    expect(h.store.get('f.mark'), isNull, reason: 'a failing field is not saved');
    await tester.enterText(find.byType(TextField), '12345');
    expect(h.store.get('f.mark'), 'saving');
    await tester.pump(const Duration(milliseconds: 700));
    expect(h.store.get('f.mark'), 'saved');
    await tester.pump(const Duration(milliseconds: 1500));
    expect(h.store.get('f.mark'), '');
  });
}
