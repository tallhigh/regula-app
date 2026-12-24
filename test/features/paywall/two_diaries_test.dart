import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/features/paywall/paywall_screen.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/purchases/store_gateway.dart';

import '../../services/purchases/fake_store.dart';
import '../../services/session/support.dart';
import '../lock/support.dart';
import '../onboarding/support.dart' show tr;

void main() {
  testWidgets('the plans are the same in both diaries', (tester) async {
    // All of it at once: the tree leaves out what is scrolled away.
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 3000);
    addTearDown(tester.view.reset);
    final handle = tester.ensureSemantics();
    final app = await startWithTwoPins(tester);
    final screens = <String, List<String>>{};
    for (final digits in [ownPin, otherPin]) {
      await app.unlock(digits);
      // Records in only one of them.
      if (digits == ownPin) {
        await app.io(() => writeEverything(app.diary, 'own'));
      }
      await app.openSettings();
      await app.press(tr.settingsPlanFree);
      await app.expectScreen(PaywallScreen);
      await app.until(
        () => find.text(tr.paywallYearly).evaluate().isNotEmpty,
        'the prices',
      );
      screens[digits] = [...textsOn(tester), ...settingsNodes(tester)];
      await app.lockNow();
    }
    expect(screens[otherPin], screens[ownPin]);
    expect(screens[ownPin], contains(tr.paywallAlwaysFree));
    handle.dispose();
  });

  testWidgets('a waiting payment looks the same in both diaries', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 3000);
    addTearDown(tester.view.reset);
    final handle = tester.ensureSemantics();
    final app = await startWithTwoPins(tester);
    final store = app.container.read(storeGatewayProvider) as FakeStore;
    final screens = <String, List<String>>{};
    for (final digits in [ownPin, otherPin]) {
      await app.unlock(digits);
      await app.openSettings();
      await app.press(tr.settingsPlanFree);
      if (digits == ownPin) {
        await app.press(tr.paywallSubscribe);
        store.emit(StoreEventKind.pending, product: StoreProduct.proYearly);
      }
      await app.until(
        () =>
            find.text(tr.paywallPendingTitle).evaluate().isNotEmpty &&
            find.text(tr.paywallYearly).evaluate().isNotEmpty,
        'the notice',
      );
      await app.settle();
      screens[digits] = [...textsOn(tester), ...settingsNodes(tester)];
      await app.lockNow();
    }
    expect(screens[otherPin], screens[ownPin]);
    expect(store.log.where((line) => line.startsWith('buy')), hasLength(1));
    handle.dispose();
  });
}
