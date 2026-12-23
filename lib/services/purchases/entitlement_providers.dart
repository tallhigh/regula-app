import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/purchases/entitlement_service.dart';
import 'package:regula/services/purchases/entitlement_store.dart';
import 'package:regula/services/purchases/plugin_gateway.dart';
import 'package:regula/services/purchases/store_gateway.dart';

final storeGatewayProvider = Provider<StoreGateway>(
  (ref) => PluginGateway.forThisPhone(),
);

final entitlementStoreProvider = Provider<EntitlementStore>(
  (ref) => FileEntitlementStore.onDevice(),
);

/// Starts with the first reader and asks the store again whenever the app
/// comes back to the front.
final entitlementServiceProvider = Provider<EntitlementService>((ref) {
  final service = EntitlementService(
    store: ref.watch(storeGatewayProvider),
    record: ref.watch(entitlementStoreProvider),
  )..start();
  final lifecycle = AppLifecycleListener(
    onResume: () => unawaited(service.refresh()),
  );
  ref.onDispose(() {
    lifecycle.dispose();
    unawaited(service.dispose());
  });
  return service;
});

/// What the user has paid for. The same in every diary on the device.
final entitlementProvider = NotifierProvider<EntitlementNotifier, Entitlement>(
  EntitlementNotifier.new,
);

class EntitlementNotifier extends Notifier<Entitlement> {
  @override
  Entitlement build() {
    final service = ref.watch(entitlementServiceProvider);
    final changes = service.changes.listen((value) => state = value);
    ref.onDispose(() => unawaited(changes.cancel()));
    return service.current;
  }
}
