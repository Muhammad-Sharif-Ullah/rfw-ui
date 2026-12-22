import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rfw/formats.dart' show parseLibraryFile;
import 'package:rfw/rfw.dart';
import 'package:rfw_ui/rfw_ui.dart';

const LibraryName _main = LibraryName(<String>['main']);

// The first Text is a constant call, which the screen caches; the second
// reads data, so it is not.
const String _source = '''
import ui;

widget root = Column(
  children: [
    Text(text: 'fixed'),
    Text(text: data.label),
  ],
);
''';

Future<void> _pump(WidgetTester tester) async {
  final Runtime runtime = createUiRuntime()
    ..update(uiLibraryName, createUiWidgets())
    ..update(_main, parseLibraryFile(_source, sourceIdentifier: 'main.rfwtxt'));
  addTearDown(runtime.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: UiRemoteWidget(
        runtime: runtime,
        data: DynamicContent(<String, Object?>{'label': 'bound'}),
        widget: const FullyQualifiedWidgetName(_main, 'root'),
      ),
    ),
  );
}

/// What a test hook wraps with, so the wrapper can be found in the tree.
class _Wrapped extends StatelessWidget {
  const _Wrapped(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

void main() {
  tearDown(() => UiRuntime.decorateLocal = null);

  testWidgets('no hook: the widgets as built', (WidgetTester tester) async {
    expect(UiRuntime.decorateLocal, isNull);
    await _pump(tester);
    expect(find.text('fixed'), findsOne);
    expect(find.text('bound'), findsOne);
    expect(find.byType(_Wrapped), findsNothing);
  });

  testWidgets('a hook is called once per local call, with its source', (
    WidgetTester tester,
  ) async {
    final List<ConstructorCall> calls = <ConstructorCall>[];
    UiRuntime.decorateLocal = (ConstructorCall call, Widget built) {
      calls.add(call);
      return _Wrapped(built);
    };
    await _pump(tester);

    expect(calls.map((ConstructorCall c) => c.name), <String>[
      'Column',
      'Text',
      'Text',
    ]);
    final List<String> spans = <String>[
      for (final ConstructorCall c in calls)
        _source.substring(c.source!.start.offset, c.source!.end.offset),
    ];
    expect(spans[1], "Text(text: 'fixed')");
    expect(spans[2], 'Text(text: data.label)');
    expect(
      calls.every(
        (ConstructorCall c) => c.source!.start.source == 'main.rfwtxt',
      ),
      isTrue,
    );
    expect(find.byType(_Wrapped), findsNWidgets(3));
    expect(
      find.descendant(
        of: find.byType(_Wrapped).at(1),
        matching: find.text('fixed'),
      ),
      findsOne,
    );
  });
}
