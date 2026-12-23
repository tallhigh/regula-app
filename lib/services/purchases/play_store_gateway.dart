import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:regula/services/purchases/plugin_gateway.dart';
import 'package:regula/services/purchases/store_gateway.dart';

/// Google Play Billing.
class PlayStoreGateway extends PluginGateway {
  PlayStoreGateway(super.plugin);

  Future<void>? _connecting;

  @override
  bool get closesSheetFirst => false;

  /// The plugin connects once at the start and never tries again if that
  /// failed. Setting the billing mode, here to the default, connects anew.
  ///
  /// Asking without a connection would make the plugin retry without a pause,
  /// and a second attempt during the first one would hang it.
  @override
  Future<void> ensureReady() async {
    if (await plugin.isAvailable()) return;
    await (_connecting ??= _addition
        .setBillingChoice(BillingChoiceMode.playBillingOnly)
        .whenComplete(() => _connecting = null));
    await super.ensureReady();
  }

  InAppPurchaseAndroidPlatformAddition get _addition =>
      plugin.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();

  /// `queryPurchasesAsync`: active subscriptions and those in a grace period.
  /// Expired, refunded and suspended ones (account hold) are left out.
  @override
  Future<List<OwnedSubscription>> owned() => guardStore(() async {
    return [
      for (final purchase in await _purchases())
        ?ownedFrom(purchase, () => plugin.completePurchase(purchase)),
    ];
  });

  /// Play always answers from the current account, there is nothing to sync.
  @override
  Future<void> sync() async {}

  /// Google Play would run and charge both subscriptions if the new one did not
  /// name the one it replaces.
  @override
  Future<PurchaseParam> purchaseParam(ProductDetails details) async =>
      replacing(details, await _purchases());

  Future<List<GooglePlayPurchaseDetails>> _purchases() async {
    await ensureReady();
    final response = await _addition.queryPastPurchases();
    if (response.error != null) throw const StoreUnavailable();
    return response.pastPurchases;
  }

  @visibleForTesting
  static OwnedSubscription? ownedFrom(
    GooglePlayPurchaseDetails purchase,
    Future<void> Function() acknowledge,
  ) {
    final product = StoreProduct.fromId(purchase.productID);
    if (product == null || purchase.status != PurchaseStatus.purchased) {
      return null;
    }
    return OwnedSubscription(
      product,
      // Play refunds a purchase that is not acknowledged within three days.
      acknowledge: purchase.pendingCompletePurchase
          ? () => guardStore(acknowledge)
          : null,
    );
  }

  /// The default replacement mode of Play: the change starts at once and the
  /// unused time is credited.
  @visibleForTesting
  static GooglePlayPurchaseParam replacing(
    ProductDetails details,
    List<GooglePlayPurchaseDetails> purchases,
  ) {
    final old = purchases
        .where((purchase) => purchase.status == PurchaseStatus.purchased)
        .where((purchase) => StoreProduct.fromId(purchase.productID) != null)
        .where((purchase) => purchase.productID != details.id)
        .firstOrNull;
    return GooglePlayPurchaseParam(
      productDetails: details,
      changeSubscriptionParam: old == null
          ? null
          : ChangeSubscriptionParam(oldPurchaseDetails: old),
    );
  }
}
