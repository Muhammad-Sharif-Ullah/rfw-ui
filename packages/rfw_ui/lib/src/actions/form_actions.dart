import 'package:flutter/foundation.dart';
import 'package:rfw/rfw.dart';

import 'check_rules.dart';
import 'store.dart';

/// `ui.after { delay, key, value }`: writes [args]' value to its key once
/// the delay has passed. [wait] runs the write later; [UiRemoteWidget]'s
/// waits are dropped with the screen.
void uiAfter(UiStore store, DynamicMap args, void Function(Duration, VoidCallback) wait) {
  final Object? key = args['key'];
  if (key is! String || key.isEmpty) {
    return;
  }
  final Object? value = args['value'];
  final Object? delay = args['delay'];
  wait(Duration(milliseconds: delay is num ? delay.toInt() : 0), () => store.set(key, value));
}

/// `ui.filter { from, into, text }`: the rows of `from` with a string that
/// contains `text` (or `value`), written to `into`; empty text, all of them.
void uiFilter(UiStore store, DynamicMap args) {
  final Object? from = args['from'];
  final Object? into = args['into'];
  if (from is! String || into is! String || from.isEmpty || into.isEmpty) {
    return;
  }
  final Object? all = store.get(from);
  if (all is! List) {
    return;
  }
  final Object? typed = args['text'] ?? args['value'];
  final String text = (typed is String ? typed : '').trim().toLowerCase();
  store.set(
    into,
    text.isEmpty
        ? all
        : <Object?>[
            for (final Object? row in all)
              if (row is Map && row.values.any((Object? cell) => cell is String && cell.toLowerCase().contains(text))) row,
          ],
  );
}

/// The writing half of `ui.check { key, value, rule }`: masks the value for
/// its rule, writes it to `key` -- 12 months or more carrying into the
/// `...Years` key beside a `...Months` key -- and returns whether it passes.
/// What becomes of the verdict is the caller's.
bool uiCheckWrite(UiStore store, DynamicMap args) {
  final Object? key = args['key'];
  final String rule = args['rule'] is String ? args['rule']! as String : 'text';
  String value = uiCheckMask(rule, args['value'] is String ? args['value']! as String : '');
  if (key is! String || key.isEmpty) {
    return uiCheckPasses(rule, value);
  }
  final int? typedMonths = rule == 'months' ? int.tryParse(value) : null;
  if (typedMonths != null && typedMonths >= 12 && key.endsWith('Months')) {
    final String yearsKey = '${key.substring(0, key.length - 'Months'.length)}Years';
    final int years = int.tryParse('${store.get(yearsKey) ?? ''}') ?? 0;
    store.set(yearsKey, '${years + typedMonths ~/ 12}');
    value = '${typedMonths % 12}';
  }
  store.set(key, value);
  return uiCheckPasses(rule, value);
}

/// `ui.check` as the kit carries it out: the value written, its verdict
/// written to `ok` at once, and a passing fixed-length field given a
/// [uiSaveMark] at `saved` (not when `live`).
void uiCheck(UiStore store, DynamicMap args, void Function(Duration, VoidCallback) wait) {
  final bool passed = uiCheckWrite(store, args);
  final Object? ok = args['ok'];
  if (ok is! String || ok.isEmpty) {
    return;
  }
  store.set(ok, passed);
  if (passed && args['live'] != true && uiCheckFixedLength.contains(args['rule'])) {
    uiSaveMark(store, args['saved'], wait);
  }
}

/// A field's saving mark at [key]: `saving`, `saved` 700 ms later, and
/// nothing 2200 ms after it started.
void uiSaveMark(UiStore store, Object? key, void Function(Duration, VoidCallback) wait) {
  if (key is! String || key.isEmpty) {
    return;
  }
  store.set(key, 'saving');
  wait(const Duration(milliseconds: 700), () => store.set(key, 'saved'));
  wait(const Duration(milliseconds: 2200), () => store.set(key, ''));
}
