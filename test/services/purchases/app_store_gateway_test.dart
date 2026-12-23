import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:regula/services/purchases/app_store_gateway.dart';
import 'package:regula/services/purchases/store_gateway.dart';

const _api = 'dev.flutter.pigeon.in_app_purchase_storekit.InAppPurchase2API';
const _callback =
    'dev.flutter.pigeon.in_app_purchase_storekit.InAppPurchase2CallbackAPI'
    '.onTransactionsUpdated';

/// Runs the real plugin code against a mocked StoreKit 2 channel.
void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late AppStoreGateway gateway;
  late Map<String, Object? Function(List<Object?> arguments)> answers;
  late List<(String, List<Object?>)> calls;

  SK2TransactionMessage transaction(
    String product, {
    DateTime? until,
    SK2PurchaseStatusMessage status = SK2PurchaseStatusMessage.purchased,
    int id = 7,
  }) => SK2TransactionMessage(
    id: id,
    originalId: id,
    productId: product,
    purchaseDate: 0,
    expirationDate: until == null ? null : until.millisecondsSinceEpoch / 1000,
    status: status,
  );

  SK2ProductMessage product(String id) => SK2ProductMessage(
    id: id,
    displayName: 'Name of $id',
    localizedDescription: '',
    price: 9.99,
    displayPrice: '9,99 €',
    type: SK2ProductTypeMessage.autoRenewable,
    priceLocale: SK2PriceLocaleMessage(
      currencyCode: 'EUR',
      currencySymbol: '€',
    ),
  );

  setUpAll(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    gateway = AppStoreGateway(InAppPurchase.instance);
    debugDefaultTargetPlatformOverride = null;
  });

  setUp(() {
    calls = [];
    answers = {
      'canMakePayments': (_) => true,
      'products': (arguments) => [
        for (final id in arguments.single! as List<Object?>)
          product(id! as String),
      ],
      'startListeningToTransactions': (_) => null,
      'stopListeningToTransactions': (_) => null,
      'finish': (_) => null,
    };
    for (final name in [
      ...answers.keys,
      'currentEntitlements',
      'purchase',
      'sync',
    ]) {
      messenger.setMockMessageHandler('$_api.$name', (message) async {
        const codec = InAppPurchase2API.pigeonChannelCodec;
        final arguments =
            codec.decodeMessage(message) as List<Object?>? ?? const [];
        calls.add((name, arguments));
        try {
          return codec.encodeMessage([answers[name]!(arguments)]);
        } on PlatformException catch (e) {
          return codec.encodeMessage([e.code, e.message, e.details]);
        }
      });
    }
  });

  test('keeps a grace period, ignores unknown products', () async {
    // currentEntitlements returns a subscription in a grace period with an end
    // date that is over.
    final until = DateTime.utc(2020, 2, 29);
    answers['currentEntitlements'] = (_) => [
      transaction('regula_pro_yearly', until: until),
      transaction('something_else'),
    ];
    final owned = await gateway.owned();
    expect(owned.single.product, StoreProduct.proYearly);
    expect(owned.single.paidUntil, until);
  });

  test('a purchase carries no user id', () async {
    answers['purchase'] = (_) => SK2ProductPurchaseResultMessage.success;
    expect(await gateway.buy(StoreProduct.proMonthly), isTrue);
    final (_, arguments) = calls.singleWhere((call) => call.$1 == 'purchase');
    expect(arguments.first, 'regula_pro_monthly');
    final options = arguments[1]! as SK2ProductPurchaseOptionsMessage;
    expect(options.appAccountToken, isNull);
  });

  test('offers come in a fixed order with the text of the store', () async {
    final offers = await gateway.offers();
    expect(offers.map((offer) => offer.product), StoreProduct.values);
    expect(offers.first.title, 'Name of regula_plus_yearly');
    expect(offers.first.price, '9,99 €');
  });

  test('store errors leave no details behind', () async {
    Object? fail(_) => throw PlatformException(
      code: 'storekit',
      message: 'someone@example.com',
    );
    answers['products'] = fail;
    answers['sync'] = fail;
    answers['currentEntitlements'] = fail;
    expect(await gateway.canReach(), isFalse);
    for (final call in [
      gateway.offers,
      gateway.owned,
      gateway.sync,
      () => gateway.buy(StoreProduct.plusYearly),
    ]) {
      await expectLater(call, throwsA(isA<StoreUnavailable>()));
    }
  });

  test('translates events and finishes only real transactions', () async {
    final events = <StoreEvent>[];
    final subscription = gateway.events.listen(events.add);
    addTearDown(subscription.cancel);

    await messenger.handlePlatformMessage(
      _callback,
      InAppPurchase2API.pigeonChannelCodec.encodeMessage([
        [
          transaction('regula_plus_yearly', id: 42),
          transaction(
            'regula_plus_yearly',
            id: 0,
            status: SK2PurchaseStatusMessage.pending,
          ),
          transaction(
            'regula_plus_yearly',
            id: 0,
            status: SK2PurchaseStatusMessage.cancelled,
          ),
        ],
      ]),
      (_) {},
    );
    await pumpEventQueue();

    expect(events.map((event) => event.kind), [
      StoreEventKind.changed,
      StoreEventKind.pending,
      StoreEventKind.cancelled,
    ]);
    expect(events.map((event) => event.product).toSet(), {
      StoreProduct.plusYearly,
    });
    expect(events[1].finish, isNull);
    expect(events[2].finish, isNull);
    await events.first.finish!();
    expect(calls.last.$1, 'finish');
    expect(calls.last.$2, [42]);
  });
}
