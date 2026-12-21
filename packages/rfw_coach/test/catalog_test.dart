import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rfw_coach/rfw_coach.dart';

/// `catalog.json` is what the studio's editor reads for hover and completion
/// of the coach's widgets and actions. It is generated from the code, and
/// this test fails when it is stale:
///
///     UPDATE_CATALOG=1 flutter test test/catalog_test.dart
void main() {
  const JsonEncoder encoder = JsonEncoder.withIndent('  ');
  final bool update = Platform.environment['UPDATE_CATALOG'] == '1';

  test('catalog.json is current', () {
    final String expected = '${encoder.convert(coachCatalog())}\n';
    final File file = File('catalog.json');
    if (update) {
      file.writeAsStringSync(expected);
      return;
    }
    expect(file.existsSync(), isTrue, reason: 'catalog.json is missing; run with UPDATE_CATALOG=1');
    expect(file.readAsStringSync(), expected, reason: 'catalog.json is stale; run with UPDATE_CATALOG=1');
  });
}
