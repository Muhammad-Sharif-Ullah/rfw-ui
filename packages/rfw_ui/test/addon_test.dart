import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/formats.dart' show parseLibraryFile;
import 'package:rfw/rfw.dart';
import 'package:rfw_ui/rfw_ui.dart';

const LibraryName _main = LibraryName(<String>['main']);

/// An add-on that records what it is told, takes the events named in
/// [takes], and may lend a widget and a wrapper.
class _Fake extends UiAddon {
  _Fake({this.takes = const <String>{}, this.extra = const <UiWidget>[], this.wrapped = false});

  final Set<String> takes;
  final List<UiWidget> extra;
  final bool wrapped;
  final List<_FakeSession> opened = <_FakeSession>[];

  @override
  List<UiWidget> get widgets => extra;

  @override
  UiAddonSession open(UiAddonScreen screen) {
    final _FakeSession session = _FakeSession(this, screen);
    opened.add(session);
    return session;
  }
}

class _FakeSession extends UiAddonSession {
  _FakeSession(this.addon, this.screen);

  final _Fake addon;
  final UiAddonScreen screen;
  final List<String> observed = <String>[];
  final List<String> asked = <String>[];
  bool disposed = false;

  @override
  void observe(UiAddonEvent event) => observed.add(event.name);

  @override
  bool handle(UiAddonEvent event) {
    asked.add(event.name);
    if (event.name == 'app.fire') {
      event.fire(event.args['then']);
      return true;
    }
    return addon.takes.contains(event.name);
  }

  @override
  Widget wrap(Widget screen) => addon.wrapped ? KeyedSubtree(key: const ValueKey<String>('wrapped'), child: screen) : screen;

  @override
  void dispose() => disposed = true;
}

/// Shows which session it finds from its own scope.
final UiWidget _probe = UiWidget(
  'Probe',
  group: UiGroup.layout,
  doc: 'A test widget.',
  params: const <UiParam>[],
  build: (UiArgs args) => Text('${UiScope.maybeOf(args.context)?.session<_FakeSession>()?.hashCode}'),
);

Future<List<(String, DynamicMap)>> _pump(WidgetTester tester, String source, {List<UiAddon> addons = const <UiAddon>[]}) async {
  final Runtime runtime = createUiRuntime()
    ..update(uiLibraryName, createUiWidgets(addons: addons))
    ..update(_main, parseLibraryFile('import ui;\n$source'));
  addTearDown(runtime.dispose);
  final DynamicContent data = DynamicContent();
  final List<(String, DynamicMap)> events = <(String, DynamicMap)>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: UiRemoteWidget(
          runtime: runtime,
          data: data,
          widget: const FullyQualifiedWidgetName(_main, 'root'),
          onEvent: (String name, DynamicMap args) => events.add((name, args)),
        ),
      ),
    ),
  );
  await tester.pump();
  return events;
}

void main() {
  testWidgets('add-on observes every event and may take one', (WidgetTester tester) async {
    final _Fake first = _Fake(takes: <String>{'app.x'});
    final _Fake second = _Fake();
    final List<(String, DynamicMap)> events = await _pump(tester, '''
      widget root = Column(children: [
        TextButton(child: "Set", onPressed: event "ui.set" { key: "a", value: 1 }),
        TextButton(child: "X", onPressed: event "app.x" {}),
      ]);
    ''', addons: <UiAddon>[first, second]);
    await tester.tap(find.text('Set'));
    await tester.tap(find.text('X'));
    await tester.pump();

    expect(first.opened.single.observed, <String>['ui.set', 'app.x']);
    expect(second.opened.single.observed, <String>['ui.set', 'app.x']);
    expect(second.opened.single.asked, <String>['ui.set'], reason: 'the first add-on took app.x');
    expect(events, isEmpty);
  });

  testWidgets('an add-on fires an event written as an argument through the same dispatch', (WidgetTester tester) async {
    final _Fake addon = _Fake();
    final List<(String, DynamicMap)> events = await _pump(tester, '''
      widget root = Column(children: [
        TextButton(
          child: "Fire",
          onPressed: event "app.fire" { then: [event "ui.set" { key: "a", value: "set" }, event "app.y" {}] },
        ),
        Text(text: data.a),
      ]);
    ''', addons: <UiAddon>[addon]);
    await tester.tap(find.text('Fire'));
    await tester.pump();
    expect(find.text('set'), findsOneWidget);
    expect(events.single.$1, 'app.y');
    expect(addon.opened.single.observed, <String>['app.fire', 'ui.set', 'app.y']);
  });

  testWidgets('add-on widgets join the ui library and find their session from a dialog', (WidgetTester tester) async {
    final _Fake addon = _Fake(extra: <UiWidget>[_probe]);
    await _pump(tester, '''
      widget root = Column(children: [
        Probe(),
        TextButton(child: "Open", onPressed: event "ui.dialog" { widget: "Box" }),
      ]);
      widget Box = AlertDialog(content: Probe());
    ''', addons: <UiAddon>[addon]);
    final String screen = '${addon.opened.single.hashCode}';
    expect(find.text(screen), findsOneWidget);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text(screen), findsNWidgets(2), reason: 'the dialog finds the screen\'s session');
    expect(addon.opened, hasLength(1));
  });

  testWidgets('add-on wrap surrounds the screen once', (WidgetTester tester) async {
    final _Fake addon = _Fake(wrapped: true);
    await _pump(tester, '''
      widget root = TextButton(child: "Open", onPressed: event "ui.dialog" { widget: "Box" });
      widget Box = AlertDialog(content: Text(text: "In"));
    ''', addons: <UiAddon>[addon]);
    expect(find.byKey(const ValueKey<String>('wrapped')), findsOneWidget);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('In'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('wrapped')), findsOneWidget, reason: 'dialogs are not wrapped');
  });

  testWidgets('session disposed with the screen', (WidgetTester tester) async {
    final _Fake addon = _Fake();
    await _pump(tester, 'widget root = Text(text: "Hi");', addons: <UiAddon>[addon]);
    final _FakeSession session = addon.opened.single;
    expect(session.screen.page, 'main:root');
    expect(session.disposed, isFalse);
    await tester.pumpWidget(const SizedBox());
    expect(session.disposed, isTrue);
  });

  testWidgets('a new widget on the same screen is a new page, told once', (WidgetTester tester) async {
    final _Fake addon = _Fake();
    final Runtime runtime = createUiRuntime()
      ..update(uiLibraryName, createUiWidgets(addons: <UiAddon>[addon]))
      ..update(_main, parseLibraryFile('import ui;\nwidget A = Text(text: "a");\nwidget B = Text(text: "b");'));
    addTearDown(runtime.dispose);
    final DynamicContent data = DynamicContent();
    Widget screen(String name) => MaterialApp(
      home: UiRemoteWidget(runtime: runtime, data: data, widget: FullyQualifiedWidgetName(_main, name)),
    );
    await tester.pumpWidget(screen('A'));
    final UiAddonScreen page = addon.opened.single.screen;
    expect(page.page, 'main:A');
    int told = 0;
    page.pageChanges.addListener(() => told += 1);
    await tester.pumpWidget(screen('B'));
    expect(page.page, 'main:B');
    expect(told, 1);
    expect(addon.opened, hasLength(1), reason: 'the session lives on');
  });

  test('an add-on widget may not take a name already taken', () {
    final UiWidget text = uiWidgets.firstWhere((UiWidget w) => w.name == 'Text');
    expect(() => createUiWidgets(addons: <UiAddon>[_Fake(extra: <UiWidget>[text])]), throwsAssertionError);
    expect(
      () => createUiWidgets(addons: <UiAddon>[_Fake(extra: <UiWidget>[_probe]), _Fake(extra: <UiWidget>[_probe])]),
      throwsAssertionError,
    );
    expect(
      () => checkUiLibrary(parseLibraryFile('import ui;'), '', addons: <UiAddon>[_Fake(extra: <UiWidget>[text])]),
      throwsAssertionError,
    );
  });

  testWidgets('no add-ons: kit actions run, unknown events reach onEvent', (WidgetTester tester) async {
    final List<(String, DynamicMap)> events = await _pump(tester, '''
      widget root = Column(children: [
        TextButton(child: "Set", onPressed: event "ui.set" { key: "a", value: "written" }),
        TextButton(child: "X", onPressed: event "app.x" { n: 1 }),
        Text(text: data.a),
      ]);
    ''');
    await tester.tap(find.text('Set'));
    await tester.tap(find.text('X'));
    await tester.pump();
    expect(find.text('written'), findsOneWidget);
    expect(events.single.$1, 'app.x');
    expect(events.single.$2['n'], 1);
  });
}
