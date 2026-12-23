import 'dart:async';

import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/purchases/entitlement_store.dart';
import 'package:regula/services/purchases/store_gateway.dart';

enum PurchaseOutcome { purchased, pending, cancelled, failed }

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
  }) {
    _last = _record.read();
    _published = current;
  }

  final StoreGateway _store;
  final EntitlementStore _record;
  final DateTime Function() _now;
  final Duration _timeout;

  final _changes = StreamController<Entitlement>.broadcast();
  final _outcomes = StreamController<PurchaseOutcome>.broadcast();
  StreamSubscription<StoreEvent>? _events;
  LastKnownEntitlement? _last;
  late Entitlement _published;
  Future<void> _queue = Future.value();
  bool _buying = false;
  bool _disposed = false;

  /// Valid at once after the start, also without a network.
  Entitlement get current => _last?.at(_now()) ?? Entitlement.free;

  /// Every change of [current].
  Stream<Entitlement> get changes => _changes.stream;

  /// How a purchase started with [buy] ended.
  Stream<PurchaseOutcome> get outcomes => _outcomes.stream;

  /// Listens to the store and asks it for the first time.
  void start() {
    _events ??= _store.events.listen((event) => unawaited(_onEvent(event)));
    unawaited(refresh());
  }

  Future<List<StoreOffer>> offers() => _store.offers();

  /// The result arrives in [outcomes].
  Future<void> buy(StoreProduct product) async {
    _buying = true;
    try {
      await _store.buy(product);
    } on StoreUnavailable {
      _finishBuying(PurchaseOutcome.failed);
    }
  }

  /// For the restore button. The store can ask for the account password.
  Future<RestoreOutcome> restore() async {
    var synced = true;
    try {
      await _store.sync();
    } on StoreUnavailable {
      synced = false;
    }
    final answered = await refresh();
    if (answered && current != Entitlement.free) return RestoreOutcome.restored;
    return synced && answered
        ? RestoreOutcome.nothingFound
        : RestoreOutcome.storeUnavailable;
  }

  /// Asks the store what is active. Returns whether it gave an answer.
  ///
  /// Calls run one after another, so an older answer never replaces a newer.
  Future<bool> refresh() {
    final result = _queue.then((_) => _refresh());
    _queue = result;
    return result;
  }

  Future<void> dispose() async {
    _disposed = true;
    await _events?.cancel();
    await _changes.close();
    await _outcomes.close();
  }

  Future<bool> _refresh() async {
    if (_disposed) return false;
    // On iOS the file cannot be read while the phone is locked.
    _last ??= _record.read();

    final owned = await _ask();
    if (_disposed) return false;
    if (owned == null) {
      // The last answer may have run out in the meantime.
      _publish();
      return false;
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
    await _record.write(last);
    for (final subscription in owned) {
      await _tell(subscription.acknowledge);
    }
    return true;
  }

  /// Null if the store gave no answer that can be trusted.
  Future<List<OwnedSubscription>?> _ask() async {
    try {
      final owned = await _store.owned().timeout(_timeout);
      final hadPaid = (_last?.entitlement ?? Entitlement.free).index > 0;
      if (owned.isEmpty && hadPaid) {
        if (!await _store.canReach().timeout(_timeout)) return null;
      }
      return owned;
    } on StoreUnavailable {
      return null;
    } on TimeoutException {
      return null;
    }
  }

  Future<void> _onEvent(StoreEvent event) async {
    final answered = await refresh();
    // An unfinished transaction comes back on the next start, so nothing is
    // lost if the store did not answer.
    if (answered) await _tell(event.finish);
    _finishBuying(switch (event.kind) {
      StoreEventKind.changed => PurchaseOutcome.purchased,
      StoreEventKind.pending => PurchaseOutcome.pending,
      StoreEventKind.cancelled => PurchaseOutcome.cancelled,
      StoreEventKind.failed => PurchaseOutcome.failed,
    });
  }

  /// Renewals arrive as events too. Only a purchase of the user has a result.
  void _finishBuying(PurchaseOutcome outcome) {
    if (!_buying || _disposed) return;
    _buying = false;
    _outcomes.add(outcome);
  }

  void _publish() {
    final entitlement = current;
    if (entitlement == _published) return;
    _published = entitlement;
    _changes.add(entitlement);
  }

  /// If the store does not take the message, the next refresh sends it again.
  static Future<void> _tell(Future<void> Function()? message) async {
    try {
      await message?.call();
    } on StoreUnavailable {
      return;
    }
  }

  static DateTime? _latest(Iterable<DateTime?> dates) => dates.nonNulls.fold(
    null,
    (latest, date) => latest == null || date.isAfter(latest) ? date : latest,
  );
}
