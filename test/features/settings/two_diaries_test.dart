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
      () =>
          find.text(tr.pinChange).evaluate().isNotEmpty &&
          find.textContaining('etiket').evaluate().isNotEmpty,
      'the settings',
    );
    return settingsTexts(tester);
  }

  testWidgets('the settings are the same in both diaries', (tester) async {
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
  });
}
