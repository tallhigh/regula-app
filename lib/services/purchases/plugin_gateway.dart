import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:regula/services/purchases/app_store_gateway.dart';
import 'package:regula/services/purchases/play_store_gateway.dart';
import 'package:regula/services/purchases/store_gateway.dart';

/// The part of [StoreGateway] that both stores share.
abstract class PluginGateway implements StoreGateway {
  PluginGateway(this.plugin);

  /// The store of this phone.
  static StoreGateway forThisPhone() {
    final plugin = InAppPurchase.instance;
    return defaultTargetPlatform == TargetPlatform.iOS
        ? AppStoreGateway(plugin)
        : PlayStoreGateway(plugin);
  }

  @protected
  final InAppPurchase plugin;

  /// Never set an `applicationUserName`: a purchase carries no user id.
  @protected
  Future<PurchaseParam> purchaseParam(ProductDetails details);

  @override
  Stream<StoreEvent> get events => plugin.purchaseStream.expand(
    (purchases) => purchases.map(
      (purchase) => StoreEvent(
        switch (purchase.status) {
          PurchaseStatus.purchased ||
          PurchaseStatus.restored => StoreEventKind.changed,
          PurchaseStatus.pending => StoreEventKind.pending,
          PurchaseStatus.canceled => StoreEventKind.cancelled,
          PurchaseStatus.error => StoreEventKind.failed,
        },
        finish:
            purchase.status == PurchaseStatus.purchased &&
                purchase.pendingCompletePurchase
            ? () => guardStore(() => plugin.completePurchase(purchase))
            : null,
      ),
    ),
  );

  @override
  Future<List<StoreOffer>> offers() => guardStore(() async {
    final details = await _details();
    return [
      for (final product in StoreProduct.values)
        if (details[product] case final found?)
          StoreOffer(product: product, title: found.title, price: found.price),
    ];
  });

  @override
  Future<bool> canReach() async {
    try {
      return (await guardStore(_details)).isNotEmpty;
    } on StoreUnavailable {
      return false;
    }
  }

  @override
  Future<void> buy(StoreProduct product) => guardStore(() async {
    final details = (await _details())[product];
    if (details == null) throw const StoreUnavailable();
    final started = await plugin.buyNonConsumable(
      purchaseParam: await purchaseParam(details),
    );
    if (!started) throw const StoreUnavailable();
  });

  Future<Map<StoreProduct, ProductDetails>> _details() async {
    if (!await plugin.isAvailable()) throw const StoreUnavailable();
    final response = await plugin.queryProductDetails(StoreProduct.ids);
    if (response.error != null) throw const StoreUnavailable();
    final result = <StoreProduct, ProductDetails>{};
    for (final details in response.productDetails) {
      final product = StoreProduct.fromId(details.id);
      if (product != null) result.putIfAbsent(product, () => details);
    }
    return result;
  }
}

/// Store errors can name the product, the account or the payment. Only the
/// fact that there was no answer leaves this file.
Future<T> guardStore<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on Exception {
    throw const StoreUnavailable();
  }
}
