import 'package:regula/domain/entitlement.dart';

/// The subscriptions on sale. Name and price come from the store.
enum StoreProduct {
  plusYearly('regula_plus_yearly', Entitlement.plus),
  proYearly('regula_pro_yearly', Entitlement.pro),
  proMonthly('regula_pro_monthly', Entitlement.pro);

  const StoreProduct(this.id, this.entitlement);

  final String id;
  final Entitlement entitlement;

  static final ids = {for (final product in values) product.id};

  /// Null for a product this version does not know.
  static StoreProduct? fromId(String id) {
    for (final product in values) {
      if (product.id == id) return product;
    }
    return null;
  }
}

/// A product as the store shows it, already in the user's currency.
class StoreOffer {
  const StoreOffer({
    required this.product,
    required this.title,
    required this.price,
  });

  final StoreProduct product;
  final String title;
  final String price;
}

/// A subscription the store counts as active right now. That includes a
/// cancelled one that is still paid for and one in a grace period.
class OwnedSubscription {
  const OwnedSubscription(this.product, {this.paidUntil, this.acknowledge});

  final StoreProduct product;

  /// Null if the store does not tell. In a grace period it is in the past.
  final DateTime? paidUntil;

  /// Set while the store still waits to hear that the purchase was delivered.
  final Future<void> Function()? acknowledge;
}

enum StoreEventKind {
  /// Something was bought, renewed, refunded or taken back. The event does not
  /// say which, so it never grants anything by itself.
  changed,

  /// Waits for a payment or for a parent. Grants nothing yet.
  pending,
  cancelled,
  failed,
}

class StoreEvent {
  const StoreEvent(this.kind, {this.product, this.finish});

  final StoreEventKind kind;

  /// Null if the store does not name a product this version knows.
  final StoreProduct? product;

  /// Tells the store that the transaction was handled.
  final Future<void> Function()? finish;
}

/// The store gave no answer. It carries no details, so none can be logged.
class StoreUnavailable implements Exception {
  const StoreUnavailable();
}

/// App Store or Google Play. Every method throws [StoreUnavailable] if the
/// store gives no answer.
abstract interface class StoreGateway {
  Stream<StoreEvent> get events;

  Future<List<StoreOffer>> offers();

  /// Every active subscription. Pending, expired, refunded and suspended ones
  /// are left out.
  Future<List<OwnedSubscription>> owned();

  /// Whether the store can be reached now. An empty [owned] can also mean that
  /// the phone is offline and has not heard of a renewal yet.
  Future<bool> canReach();

  /// Fetches the purchases again. The store can ask for the account password,
  /// so this runs only when the user asks for it.
  Future<void> sync();

  /// Opens the payment sheet. The result arrives in [events].
  ///
  /// Returns true if the sheet is closed again. An App Store change that
  /// begins at the next renewal brings no event for the new product, so this
  /// is the only sign that the purchase is over.
  Future<bool> buy(StoreProduct product);
}
