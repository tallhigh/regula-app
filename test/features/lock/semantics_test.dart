import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/services/session/session.dart';

import '../onboarding/support.dart';
import 'support.dart';

/// Every text a screen reader can get, node by node.
List<String> _spoken(WidgetTester tester) {
  final found = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    found.add(
      [
        data.label,
        data.value,
        data.hint,
        data.tooltip,
        data.increasedValue,
        data.decreasedValue,
        data.identifier,
      ].join('|'),
    );
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

void main() {
  /// Walks to [stages] entries and notes the tree after every digit.
  Future<List<List<String>>> walk(
    WidgetTester tester,
    ScriptedSession session,
    List<String> path,
    int stages,
    String digits,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpScripted(tester, session);
    for (final text in path) {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }
    final trees = <List<String>>[];
    for (var stage = 0; stage < stages; stage++) {
      for (var i = 0; i < digits.length; i++) {
        await tapDigits(tester, digits[i]);
        await tester.pumpAndSettle();
        trees.add(_spoken(tester));
        for (final text in trees.last) {
          for (var length = 2; length <= i + 1; length++) {
            expect(
              text.replaceAll(RegExp('[^0-9]'), ''),
              isNot(contains(digits.substring(0, length))),
            );
          }
        }
      }
      await tester.tap(confirmKey);
      await tester.pumpAndSettle();
      trees.add(_spoken(tester));
    }
    await tester.pumpWidget(const SizedBox());
    return trees;
  }

  for (final (name, make, path, stages) in [
    ('lock', () => ScriptedSession(open: false), <String>[], 1),
    (
      'first PIN',
      () => ScriptedSession(open: true)..pinSet = false,
      [tr.screenAppLock, tr.pinCreate],
      2,
    ),
    ('change', () => ScriptedSession(open: true), [tr.screenAppLock], 3),
    (
      'second PIN',
      () => ScriptedSession(open: true)
        ..other = true
        ..change = const ChangeNotAccepted(Duration.zero),
      [tr.screenOtherPin, tr.otherPinChange],
      3,
    ),
  ]) {
    testWidgets('$name: no digit reaches the screen reader', (tester) async {
      // Whatever depends on the digits differs between two PINs.
      final one = await walk(tester, make(), path, stages, '739182');
      final two = await walk(tester, make(), path, stages, '264058');
      expect(two, one);
    });
  }
}
