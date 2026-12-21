import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/formats.dart' show parseLibraryFile;
import 'package:rfw/rfw.dart';
import 'package:rfw_ui/rfw_ui.dart';

const LibraryName _main = LibraryName(<String>['main']);

/// An add-on that records what it is told, takes `app.take`, and fires the
/// `then` argument of `app.fire`.
class _Fake extends UiAddon {
  final List<_FakeSession> opened = <_FakeSession>[];

  @override
  UiAddonSession open(UiAddonScreen screen) {
    final _FakeSession session = _FakeSession();
    opened.add(session);
    return session;
  }
}

class _FakeSession extends UiAddonSession {
  final List<String> observed = <String>[];
  final List<String> asked = <String>[];

  @override
  void observe(UiAddonEvent event) => observed.add(event.name);

  @override
  bool handle(UiAddonEvent event) {
    asked.add(event.name);
    if (event.name == 'app.fire') {
      event.fire(event.args['then']);
      return true;
    }
    return event.name == 'app.take';
  }
}

/// Holds the screen's runtime and data, and builds a [UiRemoteWidget] over
/// them with whichever controller the test hands it.
class _Harness {
  _Harness(WidgetTester tester, String source, {List<UiAddon> addons = const <UiAddon>[]})
    : runtime = createUiRuntime()
        ..update(uiLibraryName, createUiWidgets(addons: addons))
        ..update(_main, parseLibraryFile('import ui;\n$source')) {
    addTearDown(runtime.dispose);
  }

  final Runtime runtime;
  final DynamicContent data = DynamicContent();
  final List<(String, DynamicMap)> events = <(String, DynamicMap)>[];

  Widget build(UiRemoteController? controller) => MaterialApp(
    home: Scaffold(
      body: UiRemoteWidget(
        runtime: runtime,
        data: data,
        widget: const FullyQualifiedWidgetName(_main, 'root'),
        controller: controller,
        onEvent: (String name, DynamicMap args) => events.add((name, args)),
      ),
    ),
  );
}

void main() {
  testWidgets('fire("ui.set") writes the store, as the screen would', (WidgetTester tester) async {
    final _Harness harness = _Harness(tester, 'widget root = Text(text: data.a);');
    final UiRemoteController controller = UiRemoteController();
    await tester.pumpWidget(harness.build(controller));

    expect(controller.attached, isTrue);
    expect(controller.fire('ui.set', <String, Object?>{'key': 'a', 'value': 'one'}), isTrue);
    await tester.pump();

    expect(find.text('one'), findsOneWidget);
    expect(harness.events, isEmpty);
  });

  testWidgets('an event that is not ui.* reaches onEvent with its args', (WidgetTester tester) async {
    final _Harness harness = _Harness(tester, 'widget root = Text(text: "Screen");');
    final UiRemoteController controller = UiRemoteController();
    await tester.pumpWidget(harness.build(controller));

    expect(controller.fire('app.go', <String, Object?>{'to': 'home'}), isTrue);

    expect(harness.events.single.$1, 'app.go');
    expect(harness.events.single.$2, <String, Object?>{'to': 'home'});
  });

  testWidgets('the screen\'s add-on sessions observe and handle a fired event', (WidgetTester tester) async {
    final _Fake addon = _Fake();
    final _Harness harness = _Harness(tester, 'widget root = Text(text: "Screen");', addons: <UiAddon>[addon]);
    final UiRemoteController controller = UiRemoteController();
    await tester.pumpWidget(harness.build(controller));

    expect(controller.fire('app.take'), isTrue);
    expect(controller.fire('app.fire', <String, Object?>{'then': 'nav.back'}), isTrue);

    final _FakeSession session = addon.opened.single;
    expect(session.observed, <String>['app.take', 'app.fire', 'nav.back']);
    expect(session.asked, <String>['app.take', 'app.fire', 'nav.back']);
    expect(harness.events.single.$1, 'nav.back', reason: 'app.take was taken; the name fired by app.fire was not');
  });

  testWidgets('ui.undo without an add-on that takes it reaches onEvent unchanged', (WidgetTester tester) async {
    final _Harness harness = _Harness(tester, 'widget root = Text(text: "Screen");');
    final UiRemoteController controller = UiRemoteController();
    await tester.pumpWidget(harness.build(controller));

    expect(controller.fire('ui.undo', <String, Object?>{'else': 'nav.back'}), isTrue);

    expect(harness.events.single.$1, 'ui.undo');
    expect(harness.events.single.$2, <String, Object?>{'else': 'nav.back'});
  });

  testWidgets('ui.focus looks the key up in the screen\'s own scope', (WidgetTester tester) async {
    final _Harness harness = _Harness(tester, 'widget root = TextField(key: "email");');
    final UiRemoteController controller = UiRemoteController();
    await tester.pumpWidget(harness.build(controller));

    controller.fire('ui.focus', <String, Object?>{'key': 'email'});
    await tester.pump();

    expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);
    expect(harness.events, isEmpty);
  });

  testWidgets('a controller never attached, or whose screen has gone, fires nothing', (WidgetTester tester) async {
    final UiRemoteController controller = UiRemoteController();
    expect(controller.attached, isFalse);
    expect(controller.fire('app.go'), isFalse);

    final _Harness harness = _Harness(tester, 'widget root = Text(text: "Screen");');
    await tester.pumpWidget(harness.build(controller));
    expect(controller.attached, isTrue);
    await tester.pumpWidget(const SizedBox());

    expect(controller.attached, isFalse);
    expect(controller.fire('app.go'), isFalse);
    expect(harness.events, isEmpty);
  });

  testWidgets('a new controller takes over from the old one', (WidgetTester tester) async {
    final _Harness harness = _Harness(tester, 'widget root = Text(text: "Screen");');
    final UiRemoteController old = UiRemoteController();
    final UiRemoteController next = UiRemoteController();
    await tester.pumpWidget(harness.build(old));
    await tester.pumpWidget(harness.build(next));

    expect(old.attached, isFalse);
    expect(old.fire('app.old'), isFalse);
    expect(next.attached, isTrue);
    expect(next.fire('app.next'), isTrue);
    expect(harness.events.single.$1, 'app.next');

    await tester.pumpWidget(harness.build(null));
    expect(next.attached, isFalse);
  });
}
