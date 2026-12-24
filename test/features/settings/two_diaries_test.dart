import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';

import '../../services/session/support.dart';
import '../lock/support.dart';
import '../onboarding/support.dart' show WelcomeApp, tr;

void main() {
  /// All texts of the settings, without what the open diary says about itself.
  Future<List<String>> settings(WidgetTester tester, WelcomeApp app) async {
    await app.openSettings();
    await app.until(
      () => find.textContaining('etiket').evaluate().isNotEmpty,
      'the settings',
    );
    return [...settingsTexts(tester), ...settingsNodes(tester)];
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
    // The comparison does see the rows.
    for (final title in [tr.screenPrivacy, tr.settingsReminderTime]) {
      expect(
        first,
        contains(allOf(startsWith('node $title'), contains('tap'))),
      );
    }
    handle.dispose();
  });
}
