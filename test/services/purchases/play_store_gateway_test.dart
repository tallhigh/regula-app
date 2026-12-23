import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
// Comes with in_app_purchase, see docs/dependencies.md.
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:regula/services/purchases/play_store_gateway.dart';
import 'package:regula/services/purchases/store_gateway.dart';

GooglePlayPurchaseDetails _purchase(
  String product, {
  PurchaseStateWrapper state = PurchaseStateWrapper.purchased,
  bool acknowledged = true,
}) => GooglePlayPurchaseDetails.fromPurchase(
  PurchaseWrapper(
    orderId: '',
    packageName: '',
    purchaseTime: 0,
    purchaseToken: 'token of $product',
    signature: '',
    products: [product],
    isAutoRenewing: false,
    originalJson: '',
    isAcknowledged: acknowledged,
    purchaseState: state,
  ),
).single;

ProductDetails _details(String id) => ProductDetails(
  id: id,
  title: '',
  description: '',
  price: '',
  rawPrice: 0,
  currencyCode: '',
);

void main() {
  Future<void> nothing() async {}

  test('an active subscription counts, also when it was cancelled', () {
    final owned = PlayStoreGateway.ownedFrom(
      _purchase('regula_plus_yearly'),
      nothing,
    )!;
    expect(owned.product, StoreProduct.plusYearly);
    expect(owned.paidUntil, isNull);
    expect(owned.acknowledge, isNull);
  });

  test('a new purchase must be acknowledged', () {
    final owned = PlayStoreGateway.ownedFrom(
      _purchase('regula_pro_yearly', acknowledged: false),
      nothing,
    )!;
    expect(owned.acknowledge, isNotNull);
  });

  test('pending and unknown purchases do not count', () {
    for (final purchase in [
      _purchase('regula_pro_yearly', state: PurchaseStateWrapper.pending),
      _purchase(
        'regula_pro_yearly',
        state: PurchaseStateWrapper.unspecified_state,
      ),
      _purchase('something_else'),
    ]) {
      expect(PlayStoreGateway.ownedFrom(purchase, nothing), isNull);
    }
  });

  test('plus to pro replaces the running subscription', () {
    final old = _purchase('regula_plus_yearly');
    final param = PlayStoreGateway.replacing(_details('regula_pro_yearly'), [
      old,
    ]);
    expect(param.changeSubscriptionParam!.oldPurchaseDetails, same(old));
  });

  test('a first purchase replaces nothing and carries no user id', () {
    final param = PlayStoreGateway.replacing(_details('regula_pro_yearly'), [
      _purchase('regula_plus_yearly', state: PurchaseStateWrapper.pending),
      _purchase('regula_pro_yearly'),
    ]);
    expect(param.changeSubscriptionParam, isNull);
    expect(param.applicationUserName, isNull);
    expect(param.obfuscatedProfileId, isNull);
  });
}
