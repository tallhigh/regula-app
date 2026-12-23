import 'package:in_app_purchase/in_app_purchase.dart';
// Comes with in_app_purchase, see docs/dependencies.md.
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:regula/services/purchases/plugin_gateway.dart';
import 'package:regula/services/purchases/store_gateway.dart';

/// StoreKit 2.
class AppStoreGateway extends PluginGateway {
  AppStoreGateway(super.plugin);

  /// `Transaction.currentEntitlements`: active subscriptions and those in a
  /// billing grace period. Expired, refunded and retried ones are left out.
  @override
  Future<List<OwnedSubscription>> owned() => guardStore(() async {
    return [
      for (final transaction in await SK2Transaction.currentEntitlements())
        if (StoreProduct.fromId(transaction.productId) case final product?)
          // The end date is not compared with the clock here: in a grace
          // period it is in the past and the subscription still counts.
          OwnedSubscription(
            product,
            paidUntil: _date(transaction.expirationDate),
          ),
    ];
  });

  @override
  Future<void> sync() => guardStore(() => AppStore().sync());

  /// Plus and Pro share a subscription group, so the App Store itself replaces
  /// the old subscription.
  @override
  Future<PurchaseParam> purchaseParam(ProductDetails details) async =>
      PurchaseParam(productDetails: details);

  static DateTime? _date(String? milliseconds) {
    final value = int.tryParse(milliseconds ?? '');
    return value == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
  }
}
