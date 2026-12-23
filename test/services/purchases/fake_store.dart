import 'dart:async';

import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/purchases/entitlement_store.dart';
import 'package:regula/services/purchases/store_gateway.dart';

/// A store without a network. [active] is what it counts as active.
class FakeStore implements StoreGateway {
  final _events = StreamController<StoreEvent>.broadcast();
  final log = <String>[];

  List<OwnedSubscription> active = [];

  /// The store answers nothing at all.
  bool down = false;

  /// The store answers from its cache but has no connection.
  bool offline = false;
  bool syncFails = false;
  bool neverAnswers = false;
  bool syncHangs = false;

  /// Like the App Store: [buy] returns after the payment sheet is closed.
  bool closesSheetFirst = false;
  bool finishFails = false;

  /// Thrown by the next call of [owned], once.
  Object? nextError;

  /// Thrown by [buy].
  Object? buyError;

  void emit(
    StoreEventKind kind, {
    StoreProduct? product,
    String? transaction,
  }) => _events.add(
    StoreEvent(
      kind,
      product: product,
      finish: transaction == null ? null : () => finish(transaction),
    ),
  );

  Future<void> finish(String transaction) async {
    if (finishFails) throw const StoreUnavailable();
    log.add('finish $transaction');
  }

  @override
  Stream<StoreEvent> get events => _events.stream;

  @override
  Future<List<StoreOffer>> offers() async => [
    for (final product in StoreProduct.values)
      StoreOffer(product: product, title: product.id, price: '1'),
  ];

  @override
  Future<List<OwnedSubscription>> owned() async {
    final error = nextError;
    nextError = null;
    // Stands for a defect in the plugin, which can throw anything.
    // ignore: only_throw_errors
    if (error != null) throw error;
    if (neverAnswers) return Completer<List<OwnedSubscription>>().future;
    if (down) throw const StoreUnavailable();
    return List.of(active);
  }

  @override
  Future<bool> canReach() async => !down && !offline;

  @override
  Future<void> sync() async {
    log.add('sync');
    if (syncHangs) return Completer<void>().future;
    if (syncFails || down) throw const StoreUnavailable();
  }

  @override
  Future<bool> buy(StoreProduct product) async {
    // ignore: only_throw_errors
    if (buyError case final error?) throw error;
    if (down) throw const StoreUnavailable();
    log.add('buy ${product.id}');
    return closesSheetFirst;
  }
}

class MemoryEntitlementStore implements EntitlementStore {
  LastKnownEntitlement? last;
  Object? writeError;
  bool writeHangs = false;

  @override
  LastKnownEntitlement? read() => last;

  @override
  Future<void> write(LastKnownEntitlement last) async {
    // ignore: only_throw_errors
    if (writeError case final error?) throw error;
    if (writeHangs) return Completer<void>().future;
    this.last = last;
  }
}
