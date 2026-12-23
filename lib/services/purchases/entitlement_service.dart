import 'dart:async';

import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/purchases/entitlement_store.dart';
import 'package:regula/services/purchases/store_gateway.dart';

enum PurchaseOutcome {
  /// The store lists the product as active.
  purchased,

  /// Waits for a payment or for a parent.
  pending,
  cancelled,
  failed,

  /// The payment sheet is closed, but the store does not list the product yet
  /// or gave no answer. Every later refresh looks again. This is also the
  /// result of a change that begins at the next renewal.
  unconfirmed,
}

/// A purchase that has no result yet.
class _Purchase {
  _Purchase(this.product);

  final StoreProduct product;
}

enum RestoreOutcome { restored, nothingFound, storeUnavailable }

/// Knows what the user has paid for.
///
/// The list of active subscriptions from the store is the only thing that
/// grants or takes away. Events only say that it is time to read it again.
/// The rules are in `docs/entitlement.md`. Nothing here is logged.
class EntitlementService {
  EntitlementService({
    required this._store,
    required this._record,
    this._now = DateTime.now,
    this._timeout = const Duration(seconds: 20),
    this._signInTimeout = const Duration(minutes: 5),
  }) {
    _last = _read();
    _published = current;
  }

  final StoreGateway _store;
  final EntitlementStore _record;
  final DateTime Function() _now;
  final Duration _timeout;
  final Duration _signInTimeout;

  final _changes = StreamController<Entitlement>.broadcast();
  final _outcomes = StreamController<PurchaseOutcome>.broadcast();
  StreamSubscription<StoreEvent>? _events;
  LastKnownEntitlement? _last;
  late Entitlement _published;
  Future<void> _queue = Future.value();
  _Purchase? _buying;
  bool _disposed = false;

  /// Valid at once after the start, also without a network.
  Entitlement get current => _last?.at(_now()) ?? Entitlement.free;

  /// Every change of [current].
  Stream<Entitlement> get changes => _changes.stream;

  /// How a purchase started with [buy] ended.
  Stream<PurchaseOutcome> get outcomes => _outcomes.stream;

  /// Listens to the store and asks it for the first time.
  void start() {
    _events ??= _store.events.listen(
      (event) => unawaited(_onEvent(event)),
      // The text of the error stays here. The next refresh asks again.
      onError: (Object _) {},
    );
    unawaited(refresh());
  }

  /// Throws [StoreUnavailable] if the store gives no answer.
  Future<List<StoreOffer>> offers() async =>
      await _guard(_store.offers) ?? (throw const StoreUnavailable());

  /// The result arrives in [outcomes].
  Future<void> buy(StoreProduct product) async {
    final purchase = _buying = _Purchase(product);
    final bool closed;
    try {
      // No time limit: the user reads and pays here.
      closed = await _store.buy(product);
    } on Object {
      _settle(purchase, PurchaseOutcome.failed);
      return;
    }
    if (!closed || _buying != purchase) return;
    // A cancellation arrives as an event while the list is read.
    final owned = await _enqueue();
    _settle(
      purchase,
      _lists(owned, product)
          ? PurchaseOutcome.purchased
          : PurchaseOutcome.unconfirmed,
    );
  }

  /// For the restore button. The store can ask for the account password.
  Future<RestoreOutcome> restore() async {
    final synced =
        await _guard(() async {
          await _store.sync();
          return true;
        }, limit: _signInTimeout) ??
        false;
    final answered = await refresh();
    if (answered && current != Entitlement.free) return RestoreOutcome.restored;
    return synced && answered
        ? RestoreOutcome.nothingFound
        : RestoreOutcome.storeUnavailable;
  }

  /// Asks the store what is active. Returns whether it gave an answer.
  ///
  /// Calls run one after another, so an older answer never replaces a newer.
  Future<bool> refresh() async => await _enqueue() != null;

  Future<List<OwnedSubscription>?> _enqueue() {
    final result = _queue.then((_) => _refresh());
    // One failed read must not stop the ones after it.
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> dispose() async {
    _disposed = true;
    await _events?.cancel();
    await _changes.close();
    await _outcomes.close();
  }

  /// The active subscriptions, or null without an answer.
  Future<List<OwnedSubscription>?> _refresh() async {
    if (_disposed) return null;
    // On iOS the file cannot be read while the phone is locked.
    _last ??= _read();

    final owned = await _ask();
    if (_disposed) return null;
    if (owned == null) {
      // The last answer may have run out in the meantime.
      _publish();
      return null;
    }

    final entitlement = highestEntitlement(
      owned.map((subscription) => subscription.product.entitlement),
    );
    final last = LastKnownEntitlement(
      entitlement: entitlement,
      paidUntil: _latest(
        owned
            .where((s) => s.product.entitlement == entitlement)
            .map((s) => s.paidUntil),
      ),
      confirmedAt: _now(),
    );
    _last = last;
    _publish();
    await _guard(() => _record.write(last));
    for (final subscription in owned) {
      await _tell(subscription.acknowledge);
    }
    return owned;
  }

  /// Null if the store gave no answer that can be trusted.
  Future<List<OwnedSubscription>?> _ask() async {
    final owned = await _guard(_store.owned);
    final hadPaid = (_last?.entitlement ?? Entitlement.free).index > 0;
    if (owned != null && owned.isEmpty && hadPaid) {
      if (await _guard(_store.canReach) != true) return null;
    }
    return owned;
  }

  Future<void> _onEvent(StoreEvent event) async {
    final purchase = _buying;
    final mine =
        purchase != null &&
        (event.product == null || event.product == purchase.product);
    if (mine) {
      // These are certain at once, whatever the store lists.
      switch (event.kind) {
        case StoreEventKind.pending:
          _settle(purchase, PurchaseOutcome.pending);
        case StoreEventKind.cancelled:
          _settle(purchase, PurchaseOutcome.cancelled);
        case StoreEventKind.failed:
          _settle(purchase, PurchaseOutcome.failed);
        case StoreEventKind.changed:
      }
    }

    final owned = await _enqueue();
    // An unfinished transaction comes back on the next start, so nothing is
    // lost if the store did not answer.
    if (owned != null) await _tell(event.finish);

    if (!mine || event.kind != StoreEventKind.changed) return;
    if (_lists(owned, purchase.product)) {
      _settle(purchase, PurchaseOutcome.purchased);
    } else if (owned == null || event.product != null) {
      _settle(purchase, PurchaseOutcome.unconfirmed);
    }
    // Otherwise the event was about something else: the purchase goes on.
  }

  static bool _lists(List<OwnedSubscription>? owned, StoreProduct product) =>
      owned?.any((subscription) => subscription.product == product) ?? false;

  /// Each purchase has exactly one result. A later one is ignored.
  void _settle(_Purchase purchase, PurchaseOutcome outcome) {
    if (_buying != purchase || _disposed) return;
    _buying = null;
    _outcomes.add(outcome);
  }

  void _publish() {
    final entitlement = current;
    if (entitlement == _published) return;
    _published = entitlement;
    _changes.add(entitlement);
  }

  /// If the store does not take the message, the next refresh sends it again.
  Future<void> _tell(Future<void> Function()? message) async {
    if (message != null) await _guard(message);
  }

  LastKnownEntitlement? _read() {
    try {
      return _record.read();
    } on Object {
      return null;
    }
  }

  /// Null if [action] fails or takes too long. Defects of the plugin count as
  /// a store without an answer. The error itself is dropped, because its text
  /// can name the account or the payment.
  Future<T?> _guard<T>(Future<T> Function() action, {Duration? limit}) async {
    try {
      return await action().timeout(limit ?? _timeout);
    } on Object {
      return null;
    }
  }

  static DateTime? _latest(Iterable<DateTime?> dates) => dates.nonNulls.fold(
    null,
    (latest, date) => latest == null || date.isAfter(latest) ? date : latest,
  );
}
