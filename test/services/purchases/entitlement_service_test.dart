import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/purchases/entitlement_service.dart';
import 'package:regula/services/purchases/store_gateway.dart';

import 'fake_store.dart';

void main() {
  late FakeStore store;
  late MemoryEntitlementStore record;
  late DateTime now;
  late EntitlementService service;
  late List<Entitlement> changes;
  late List<PurchaseOutcome> outcomes;

  final paidUntil = DateTime.utc(2027, 3);

  OwnedSubscription owns(StoreProduct product, {DateTime? until}) =>
      OwnedSubscription(product, paidUntil: until ?? paidUntil);

  /// A new start of the app with the same device record.
  Future<void> launch() async {
    service = EntitlementService(
      store: store,
      record: record,
      now: () => now,
      timeout: const Duration(milliseconds: 50),
      signInTimeout: const Duration(milliseconds: 50),
    );
    addTearDown(service.dispose);
    changes = [];
    outcomes = [];
    service.changes.listen(changes.add);
    service.outcomes.listen(outcomes.add);
    service.start();
    await pumpEventQueue();
  }

  setUp(() async {
    store = FakeStore();
    record = MemoryEntitlementStore();
    now = DateTime.utc(2026, 3);
    await launch();
  });

  test('starts free and never asks for the account password', () {
    expect(service.current, Entitlement.free);
    expect(changes, isEmpty);
    expect(store.log, isEmpty);
  });

  group('purchase', () {
    test('grants, records, then finishes the transaction', () async {
      await service.buy(StoreProduct.plusYearly);
      expect(service.current, Entitlement.free);

      store.active = [owns(StoreProduct.plusYearly)];
      store.emit(StoreEventKind.changed, transaction: 't1');
      await pumpEventQueue();

      expect(service.current, Entitlement.plus);
      expect(changes, [Entitlement.plus]);
      expect(outcomes, [PurchaseOutcome.purchased]);
      expect(store.log, ['buy regula_plus_yearly', 'finish t1']);
      expect(record.last!.entitlement, Entitlement.plus);
      expect(record.last!.paidUntil, paidUntil);
    });

    test('closing the payment sheet changes nothing', () async {
      await service.buy(StoreProduct.proMonthly);
      store.emit(StoreEventKind.cancelled);
      await pumpEventQueue();
      expect(outcomes, [PurchaseOutcome.cancelled]);
      expect(service.current, Entitlement.free);
    });

    test('a failed payment changes nothing', () async {
      await service.buy(StoreProduct.proMonthly);
      store.emit(StoreEventKind.failed);
      await pumpEventQueue();
      expect(outcomes, [PurchaseOutcome.failed]);
      expect(service.current, Entitlement.free);
    });

    test('without a store it fails and does not throw', () async {
      store.down = true;
      await service.buy(StoreProduct.proMonthly);
      await pumpEventQueue();
      expect(outcomes, [PurchaseOutcome.failed]);
    });

    test('a pending one grants only when it is paid', () async {
      await service.buy(StoreProduct.proYearly);
      store.emit(StoreEventKind.pending);
      await pumpEventQueue();
      expect(outcomes, [PurchaseOutcome.pending]);
      expect(service.current, Entitlement.free);

      store.active = [owns(StoreProduct.proYearly)];
      store.emit(StoreEventKind.changed, transaction: 't1');
      await pumpEventQueue();
      expect(service.current, Entitlement.pro);
      expect(outcomes, hasLength(1));
    });

    test('an event alone grants nothing', () async {
      // StoreKit reports a refunded transaction as `purchased`.
      store.emit(StoreEventKind.changed, transaction: 'refunded');
      await pumpEventQueue();
      expect(service.current, Entitlement.free);
      expect(store.log, ['finish refunded']);
    });

    test('is not finished until the store confirms it', () async {
      store.down = true;
      store.emit(StoreEventKind.changed, transaction: 't1');
      await pumpEventQueue();
      expect(store.log, isEmpty);
    });

    test('is acknowledged again if the first try fails', () async {
      store
        ..finishFails = true
        ..active = [
          OwnedSubscription(
            StoreProduct.plusYearly,
            acknowledge: () => store.finish('t1'),
          ),
        ];
      await service.refresh();
      expect(service.current, Entitlement.plus);
      expect(store.log, isEmpty);

      store.finishFails = false;
      await service.refresh();
      expect(store.log, ['finish t1']);
    });
  });

  group('the result of a purchase', () {
    List<String> names() => [for (final outcome in outcomes) outcome.name];

    test('an event that brings nothing is no purchase', () async {
      await service.buy(StoreProduct.proYearly);
      store.emit(StoreEventKind.changed);
      await pumpEventQueue();
      expect(names(), isEmpty);
      expect(service.current, Entitlement.free);
    });

    test('its own event without a listing is unconfirmed', () async {
      await service.buy(StoreProduct.proYearly);
      store.emit(StoreEventKind.changed, product: StoreProduct.proYearly);
      await pumpEventQueue();
      expect(names(), ['unconfirmed']);
    });

    test('events that name another product are ignored', () async {
      store.active = [owns(StoreProduct.plusYearly)];
      await service.buy(StoreProduct.proYearly);
      for (final kind in StoreEventKind.values) {
        store.emit(kind, product: StoreProduct.plusYearly);
      }
      store
        ..down = true
        ..emit(StoreEventKind.changed, product: StoreProduct.plusYearly);
      await pumpEventQueue();
      expect(names(), isEmpty);

      store
        ..down = false
        ..active = [owns(StoreProduct.proYearly)]
        ..emit(StoreEventKind.changed, product: StoreProduct.proYearly);
      await pumpEventQueue();
      expect(names(), ['purchased']);
    });

    test('App Store: the closed sheet alone is enough for a result', () async {
      store
        ..closesSheetFirst = true
        ..active = [owns(StoreProduct.proYearly)];
      await service.buy(StoreProduct.proYearly);
      await pumpEventQueue();
      expect(names(), ['purchased']);

      // Pro to Plus begins at the next renewal. Until then Pro is listed.
      outcomes.clear();
      await service.buy(StoreProduct.plusYearly);
      await pumpEventQueue();
      expect(names(), ['unconfirmed']);
      expect(service.current, Entitlement.pro);
    });

    test('App Store: a cancellation after the sheet closed counts', () async {
      store.closesSheetFirst = true;
      final buying = service.buy(StoreProduct.proYearly);
      store.emit(StoreEventKind.cancelled, product: StoreProduct.proYearly);
      await buying;
      await pumpEventQueue();
      expect(names(), ['cancelled']);
    });

    test('a defect in the plugin is a failed purchase', () async {
      store.buyError = StateError('secret');
      await service.buy(StoreProduct.proYearly);
      await pumpEventQueue();
      expect(names(), ['failed']);
    });

    test('without an answer of the store it is unconfirmed', () async {
      await service.buy(StoreProduct.proYearly);
      store
        ..down = true
        ..emit(StoreEventKind.changed);
      await pumpEventQueue();
      expect(names(), ['unconfirmed']);

      // The next answer still brings the entitlement.
      store
        ..down = false
        ..active = [owns(StoreProduct.proYearly)];
      await service.refresh();
      expect(service.current, Entitlement.pro);
    });

    test('a renewal in between does not hide the cancellation', () async {
      store.active = [owns(StoreProduct.plusYearly)];
      await service.buy(StoreProduct.proYearly);
      store.emit(StoreEventKind.changed);
      await pumpEventQueue();
      store.emit(StoreEventKind.cancelled);
      await pumpEventQueue();
      expect(names(), ['cancelled']);
      expect(service.current, Entitlement.plus);
    });
  });

  group('defects and hanging calls', () {
    for (final error in [
      StateError('secret'),
      Exception('secret'),
      MissingPluginException('secret'),
    ]) {
      test('${error.runtimeType} from the store does not stop later '
          'reads', () async {
        store
          ..nextError = error
          ..active = [
            OwnedSubscription(
              StoreProduct.plusYearly,
              acknowledge: () => store.finish('t1'),
            ),
          ];
        expect(await service.refresh(), isFalse);
        expect(await service.refresh(), isTrue);
        expect(service.current, Entitlement.plus);
        expect(store.log, ['finish t1']);
      });

      test('${error.runtimeType} from the record does not stop the '
          'acknowledgement', () async {
        record.writeError = error;
        store.active = [
          OwnedSubscription(
            StoreProduct.plusYearly,
            acknowledge: () => store.finish('t1'),
          ),
        ];
        expect(await service.refresh(), isTrue);
        expect(await service.refresh(), isTrue);
        expect(service.current, Entitlement.plus);
        expect(store.log, ['finish t1', 'finish t1']);
      });
    }

    test('an acknowledgement that never returns blocks nothing', () async {
      store.active = [
        OwnedSubscription(
          StoreProduct.plusYearly,
          acknowledge: () => Completer<void>().future,
        ),
      ];
      const limit = Duration(seconds: 2);
      expect(await service.refresh().timeout(limit), isTrue);
      expect(await service.restore().timeout(limit), RestoreOutcome.restored);
    });

    test('a sign-in that never ends does not block restore', () async {
      store.syncHangs = true;
      expect(
        await service.restore().timeout(const Duration(seconds: 2)),
        RestoreOutcome.storeUnavailable,
      );
    });

    test('a record that is never written blocks nothing', () async {
      record.writeHangs = true;
      store.active = [owns(StoreProduct.proYearly)];
      expect(
        await service.refresh().timeout(const Duration(seconds: 2)),
        isTrue,
      );
      expect(service.current, Entitlement.pro);
    });
  });

  group('restore', () {
    test('finds a subscription on a new phone', () async {
      store.active = [owns(StoreProduct.proYearly)];
      expect(await service.restore(), RestoreOutcome.restored);
      expect(service.current, Entitlement.pro);
      expect(store.log, ['sync']);
    });

    test('says when there is nothing', () async {
      expect(await service.restore(), RestoreOutcome.nothingFound);
    });

    test('says when the store cannot be reached', () async {
      store.down = true;
      expect(await service.restore(), RestoreOutcome.storeUnavailable);
    });

    test('an unfinished sign-in is not "nothing found"', () async {
      store.syncFails = true;
      expect(await service.restore(), RestoreOutcome.storeUnavailable);
    });
  });

  group('end of a subscription', () {
    setUp(() async {
      store.active = [owns(StoreProduct.proYearly)];
      await service.refresh();
      changes.clear();
    });

    test('cancelled: valid until the paid time ends', () async {
      now = paidUntil.subtract(const Duration(days: 1));
      await service.refresh();
      expect(service.current, Entitlement.pro);

      now = paidUntil.add(const Duration(minutes: 1));
      store.active = [];
      await service.refresh();
      await pumpEventQueue();
      expect(service.current, Entitlement.free);
      expect(changes, [Entitlement.free]);
      expect(record.last!.entitlement, Entitlement.free);
    });

    test('grace period keeps it, account hold ends it, payment returns '
        'it', () async {
      now = paidUntil.add(const Duration(days: 5));
      await service.refresh();
      expect(service.current, Entitlement.pro);

      // Both stores leave a subscription on hold out of the active ones.
      now = paidUntil.add(const Duration(days: 17));
      store.active = [];
      await service.refresh();
      expect(service.current, Entitlement.free);

      store.active = [owns(StoreProduct.proYearly, until: DateTime.utc(2028))];
      store.emit(StoreEventKind.changed);
      await pumpEventQueue();
      expect(changes, [Entitlement.free, Entitlement.pro]);
    });

    test('a refund or the end of family sharing ends it at once', () async {
      store.active = [];
      store.emit(StoreEventKind.changed, transaction: 'revoked');
      await pumpEventQueue();
      expect(service.current, Entitlement.free);
    });

    test('a renewal is not reported as a purchase', () async {
      store.emit(StoreEventKind.changed, transaction: 'renewal');
      await pumpEventQueue();
      expect(outcomes, isEmpty);
      expect(changes, isEmpty);
    });
  });

  group('several subscriptions', () {
    test('the highest counts, with its own end date', () async {
      store.active = [
        owns(StoreProduct.plusYearly, until: DateTime.utc(2027, 9)),
        owns(StoreProduct.proMonthly, until: DateTime.utc(2026, 4)),
      ];
      await service.refresh();
      expect(service.current, Entitlement.pro);
      expect(record.last!.paidUntil, DateTime.utc(2026, 4));
    });

    test('plus to pro and back to plus', () async {
      store.active = [owns(StoreProduct.plusYearly)];
      await service.refresh();
      store.active = [owns(StoreProduct.proYearly)];
      await service.refresh();
      store.active = [owns(StoreProduct.plusYearly)];
      await service.refresh();
      await pumpEventQueue();
      expect(changes, [Entitlement.plus, Entitlement.pro, Entitlement.plus]);
    });
  });

  group('offline', () {
    setUp(() async {
      store.active = [owns(StoreProduct.plusYearly)];
      await service.refresh();
      store.down = true;
    });

    test('a start uses the last answer', () async {
      now = DateTime.utc(2026, 12);
      await launch();
      expect(service.current, Entitlement.plus);
      expect(changes, isEmpty);
    });

    test('it ends 30 days after the paid time and comes back with the '
        'store', () async {
      now = paidUntil.add(const Duration(days: 29));
      await launch();
      expect(service.current, Entitlement.plus);

      now = paidUntil.add(const Duration(days: 30));
      await service.refresh();
      await pumpEventQueue();
      expect(service.current, Entitlement.free);
      expect(changes, [Entitlement.free]);

      store.down = false;
      await service.refresh();
      expect(service.current, Entitlement.plus);
    });

    test('an empty list without a connection is no proof', () async {
      store
        ..down = false
        ..offline = true
        ..active = [];
      now = paidUntil.add(const Duration(days: 1));
      await service.refresh();
      expect(service.current, Entitlement.plus);

      store.offline = false;
      await service.refresh();
      expect(service.current, Entitlement.free);
    });

    test('a store that never answers does not block', () async {
      store.neverAnswers = true;
      expect(await service.refresh(), isFalse);
      expect(service.current, Entitlement.plus);
    });
  });
}
