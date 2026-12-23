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
  bool finishFails = false;

  void emit(StoreEventKind kind, {String? transaction}) => _events.add(
    StoreEvent(
      kind,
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
    if (neverAnswers) return Completer<List<OwnedSubscription>>().future;
    if (down) throw const StoreUnavailable();
    return List.of(active);
  }

  @override
  Future<bool> canReach() async => !down && !offline;

  @override
  Future<void> sync() async {
    log.add('sync');
    if (syncFails || down) throw const StoreUnavailable();
  }

  @override
  Future<void> buy(StoreProduct product) async {
    if (down) throw const StoreUnavailable();
    log.add('buy ${product.id}');
  }
}

class MemoryEntitlementStore implements EntitlementStore {
  LastKnownEntitlement? last;

  @override
  LastKnownEntitlement? read() => last;

  @override
  Future<void> write(LastKnownEntitlement last) async => this.last = last;
}
