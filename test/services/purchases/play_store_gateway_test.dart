import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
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

class _FakeAddition extends Fake
    implements InAppPurchaseAndroidPlatformAddition {
  _FakeAddition(this.plugin);

  final _FakePlugin plugin;
  List<GooglePlayPurchaseDetails> purchases = [];
  IAPError? error;

  @override
  Future<QueryPurchaseDetailsResponse> queryPastPurchases({
    String? applicationUserName,
  }) async =>
      QueryPurchaseDetailsResponse(pastPurchases: purchases, error: error);

  @override
  Future<void> setBillingChoice(BillingChoiceMode billingChoiceMode) async {
    expect(billingChoiceMode, BillingChoiceMode.playBillingOnly);
    plugin.connects++;
    // A second connection attempt during the first one would hang the plugin.
    expect(plugin.connecting, isFalse);
    plugin.connecting = true;
    await pumpEventQueue();
    plugin
      ..connecting = false
      ..ready = plugin.playIsBack;
  }
}

class _FakePlugin extends Fake implements InAppPurchase {
  late final addition = _FakeAddition(this);
  bool ready = true;
  bool playIsBack = false;
  bool connecting = false;
  int connects = 0;

  @override
  Future<bool> isAvailable() async => ready;

  // The bound of its type parameter is not exported by the plugin.
  @override
  Object? noSuchMethod(Invocation invocation) =>
      invocation.memberName == #getPlatformAddition
      ? addition
      : super.noSuchMethod(invocation);

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(
        productDetails: [for (final id in ids) _details(id)],
        notFoundIDs: [],
      );
}

void main() {
  group('asking Play', () {
    late _FakePlugin plugin;
    late PlayStoreGateway gateway;

    setUp(() {
      plugin = _FakePlugin();
      gateway = PlayStoreGateway(plugin);
      plugin.addition.purchases = [_purchase('regula_plus_yearly')];
    });

    test('reads the active subscriptions', () async {
      expect((await gateway.owned()).single.product, StoreProduct.plusYearly);
      expect(plugin.connects, 0);
    });

    test('an error is no answer, even with a list', () async {
      plugin.addition.error = IAPError(
        source: '',
        code: 'secret',
        message: 'secret',
      );
      await expectLater(gateway.owned, throwsA(isA<StoreUnavailable>()));
    });

    test('without Play it tries to connect once and gives up', () async {
      plugin.ready = false;
      await expectLater(gateway.owned, throwsA(isA<StoreUnavailable>()));
      expect(plugin.connects, 1);
      expect(await gateway.canReach(), isFalse);
      await expectLater(
        () => gateway.buy(StoreProduct.proYearly),
        throwsA(isA<StoreUnavailable>()),
      );
    });

    test('connects again when Play is back', () async {
      plugin
        ..ready = false
        ..playIsBack = true;
      expect(await gateway.owned(), hasLength(1));
      expect(plugin.connects, 1);
    });

    test('restore connects again too', () async {
      plugin
        ..ready = false
        ..playIsBack = true;
      await gateway.sync();
      expect(await gateway.owned(), hasLength(1));
    });

    test('calls at the same time share one attempt', () async {
      plugin
        ..ready = false
        ..playIsBack = true;
      await Future.wait([gateway.owned(), gateway.offers()]);
      expect(plugin.connects, 1);
    });
  });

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
