import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';

import '../../services/session/support.dart';
import '../lock/support.dart';
import '../onboarding/support.dart' show WelcomeApp, tr;

/// Every node of the screen reader with its state and what it can do.
List<String> _nodes(WidgetTester tester) {
  final found = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    var label = data.label;
    var flags = data.flagsCollection.toStrings();
    // What the user chose in this very diary, see [settingsTexts].
    for (final title in [tr.screenLabels, tr.screenTrackedTopics]) {
      if (label.startsWith(title)) label = title;
    }
    if (label == tr.showPredictions) {
      flags = [...flags]..remove('isToggled');
    }
    found.add(
      [
        'node $label',
        data.value,
        data.hint,
        ...flags,
        for (final action in SemanticsAction.values)
          if (data.hasAction(action)) action.name,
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
  /// All texts of the settings, without what the open diary says about itself.
  Future<List<String>> settings(WidgetTester tester, WelcomeApp app) async {
    await app.openSettings();
    await app.until(
      () =>
          find.text(tr.pinChange).evaluate().isNotEmpty &&
          find.textContaining('etiket').evaluate().isNotEmpty,
      'the settings',
    );
    return [...settingsTexts(tester), ..._nodes(tester)];
  }

  testWidgets('the settings are the same in both diaries', (tester) async {
    // All rows at once: the tree leaves out what is scrolled away.
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 3000);
    addTearDown(tester.view.reset);
    final handle = tester.ensureSemantics();
    final app = await startWithTwoPins(tester);
    await app.unlock(ownPin);
    await app.io(() => writeEverything(app.diary, 'own'));
    await app.io(() => app.diary.addPeriod(Day(2026, 8, 1), Day(2026, 8, 4)));
    final first = await settings(tester, app);
    await app.lockNow();
    await app.unlock(otherPin);
    expect(await settings(tester, app), first);
    // Whether there is another PIN is not told in either.
    final row = first.indexOf(tr.screenOtherPin);
    expect(first[row + 1], tr.screenReport);
    // The comparison does see the rows.
    for (final title in [tr.screenOtherPin, tr.settingsReminderTime]) {
      expect(
        first,
        contains(allOf(startsWith('node $title'), contains('tap'))),
      );
    }
    handle.dispose();
  });
}
