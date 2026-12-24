import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/purchases/entitlement_service.dart';
import 'package:regula/services/purchases/store_gateway.dart';

/// A plan as the screen shows it. Everything about money comes from the store.
class PlanOffer {
  const PlanOffer({required this.product, required this.price, this.trialDays});

  final StoreProduct product;

  /// What is charged, as the store writes it.
  final String price;

  /// Length of the free trial this user can still get. Null without one.
  final int? trialDays;

  bool get isYearly => switch (product) {
    StoreProduct.plusYearly || StoreProduct.proYearly => true,
    StoreProduct.proMonthly => false,
  };
}

/// Asks the store for the plans. Throws [StoreUnavailable] without an answer.
///
/// The store service does not tell about trials yet, so no plan has one and the
/// screen promises none, see `docs/paywall.md`. This is the only place to change
/// once it does.
final readPlansProvider = Provider<Future<List<PlanOffer>> Function()>((ref) {
  final service = ref.watch(entitlementServiceProvider);
  return () async => [
    for (final offer in await service.offers())
      PlanOffer(product: offer.product, price: offer.price),
  ];
});

enum PlanStep {
  idle,
  buying,
  restoring,

  // How buying ended. A cancelled purchase is [idle] again.
  purchased,
  pending,
  failed,
  unconfirmed,

  // How restoring ended.
  restored,
  nothingFound,
  storeUnavailable;

  bool get isRunning => this == buying || this == restoring;
}

/// The one purchase or restore of this device. It belongs to no diary.
///
/// It goes on when the screen is closed or the app locks, so that a second
/// purchase cannot start beside it and the reminder is still planned. Once it
/// has ended and nobody looks, the result is forgotten.
final planTasksProvider = NotifierProvider.autoDispose<PlanTasks, PlanStep>(
  PlanTasks.new,
);

class PlanTasks extends Notifier<PlanStep> {
  /// What was bought last.
  PlanOffer? offer;
  KeepAliveLink? _alive;

  EntitlementService get _service => ref.read(entitlementServiceProvider);

  @override
  PlanStep build() {
    final outcomes = ref
        .watch(entitlementServiceProvider)
        .outcomes
        .listen(_bought);
    ref.onDispose(() => unawaited(outcomes.cancel()));
    return PlanStep.idle;
  }

  /// Does nothing while something else runs.
  Future<void> buy(PlanOffer offer) async {
    if (!_start(PlanStep.buying)) return;
    this.offer = offer;
    await _service.buy(offer.product);
  }

  Future<void> restore() async {
    if (!_start(PlanStep.restoring)) return;
    final outcome = await _service.restore();
    if (!ref.mounted) return;
    _end(switch (outcome) {
      RestoreOutcome.restored => PlanStep.restored,
      RestoreOutcome.nothingFound => PlanStep.nothingFound,
      RestoreOutcome.storeUnavailable => PlanStep.storeUnavailable,
    });
  }

  bool _start(PlanStep step) {
    if (state.isRunning) return false;
    _alive = ref.keepAlive();
    state = step;
    return true;
  }

  void _end(PlanStep step) {
    state = step;
    _alive?.close();
    _alive = null;
  }

  void _bought(PurchaseOutcome outcome) {
    final trialDays = offer?.trialDays;
    if (outcome == PurchaseOutcome.purchased && trialDays != null) {
      final trialEnd = ref.read(localNowProvider)().day.addDays(trialDays);
      unawaited(
        ref.read(remindersProvider.notifier).planTrialEndReminder(trialEnd),
      );
    }
    _end(switch (outcome) {
      PurchaseOutcome.purchased => PlanStep.purchased,
      PurchaseOutcome.pending => PlanStep.pending,
      PurchaseOutcome.cancelled => PlanStep.idle,
      PurchaseOutcome.failed => PlanStep.failed,
      PurchaseOutcome.unconfirmed => PlanStep.unconfirmed,
    });
  }
}
