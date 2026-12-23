import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/purchases/store_gateway.dart';

import 'fake_store.dart';

void main() {
  test('follows the store and asks again when the app returns', () async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    final store = FakeStore()
      ..active = [const OwnedSubscription(StoreProduct.plusYearly)];
    final record = MemoryEntitlementStore();
    final container = ProviderContainer(
      overrides: [
        storeGatewayProvider.overrideWithValue(store),
        entitlementStoreProvider.overrideWithValue(record),
      ],
    );
    addTearDown(container.dispose);

    final seen = <Entitlement>[];
    container.listen(
      entitlementProvider,
      (_, value) => seen.add(value),
      fireImmediately: true,
    );
    await pumpEventQueue();
    expect(seen, [Entitlement.free, Entitlement.plus]);

    store.active = [];
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    await pumpEventQueue();
    expect(seen.last, Entitlement.free);
  });

  test('the last answer is there on the first read', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final record = MemoryEntitlementStore()
      ..last = LastKnownEntitlement(
        entitlement: Entitlement.pro,
        paidUntil: null,
        confirmedAt: DateTime.now(),
      );
    final container = ProviderContainer(
      overrides: [
        storeGatewayProvider.overrideWithValue(FakeStore()..down = true),
        entitlementStoreProvider.overrideWithValue(record),
      ],
    );
    addTearDown(container.dispose);
    expect(container.read(entitlementProvider), Entitlement.pro);
  });
}
