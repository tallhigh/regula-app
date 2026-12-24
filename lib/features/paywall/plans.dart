import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;
import 'package:regula/domain/entitlement.dart';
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

  // How buying ended. A cancelled purchase is [idle] again, one that waits for
  // an approval is [PlanTask.pending].
  purchased,
  failed,
  unconfirmed,

  // How restoring ended.
  restored,
  nothingFound,
  storeUnavailable;

  bool get isRunning => this == buying || this == restoring;
  bool get isResult => this != idle && !isRunning;
}

class PlanTask {
  const PlanTask({this.step = PlanStep.idle, this.offer, this.pending});

  final PlanStep step;

  /// What was bought last.
  final PlanOffer? offer;

  /// A payment that waits for an approval. Nothing else can be bought then, or
  /// both would be charged.
  final StoreProduct? pending;
}

/// The one purchase or restore of this device. It belongs to no diary.
///
/// It outlives the screen and a lock while something runs, while a payment
/// waits, and until a result was shown once.
final planTasksProvider = NotifierProvider.autoDispose<PlanTasks, PlanTask>(
  PlanTasks.new,
);

class PlanTasks extends Notifier<PlanTask> {
  KeepAliveLink? _alive;

  /// Whether [_alive] only waits for a screen that shows the result.
  bool _isNews = false;

  /// How many screens look.
  int _watchers = 0;

  EntitlementService get _service => ref.read(entitlementServiceProvider);

  @override
  PlanTask build() {
    final service = ref.watch(entitlementServiceProvider);
    // By hand: a listener of `ref` pauses while no screen looks.
    final subscriptions = [
      service.outcomes.listen(_bought),
      service.changes.listen(_entitled),
      // The service tells that a payment waits, but not that it was refused.
      ref.watch(storeGatewayProvider).events.listen(_refused, onError: (_) {}),
    ];
    ref
      ..onDispose(() {
        for (final subscription in subscriptions) {
          unawaited(subscription.cancel());
        }
      })
      ..onAddListener(() {
        _watchers++;
        if (_isNews) _release();
      })
      ..onRemoveListener(() => _watchers--);
    return const PlanTask();
  }

  /// Does nothing while something else runs or a payment waits.
  Future<void> buy(PlanOffer offer) async {
    if (state.step.isRunning || state.pending != null) return;
    _become(PlanTask(step: PlanStep.buying, offer: offer));
    await _service.buy(offer.product);
  }

  Future<void> restore() async {
    if (state.step.isRunning) return;
    _step(PlanStep.restoring);
    final outcome = await _service.restore();
    if (!ref.mounted) return;
    _step(switch (outcome) {
      RestoreOutcome.restored => PlanStep.restored,
      RestoreOutcome.nothingFound => PlanStep.nothingFound,
      RestoreOutcome.storeUnavailable => PlanStep.storeUnavailable,
    });
  }

  void _step(PlanStep step) =>
      _become(PlanTask(step: step, offer: state.offer, pending: state.pending));

  void _become(PlanTask task) {
    state = task;
    _keep();
  }

  /// Decides whether this may be forgotten once no screen looks.
  void _keep() {
    final PlanTask(:step, :pending) = state;
    final goesOn = step.isRunning || pending != null;
    _isNews = !goesOn && step.isResult && _watchers == 0;
    if (goesOn || _isNews) {
      _alive ??= ref.keepAlive();
    } else {
      _release();
    }
  }

  void _release() {
    _isNews = false;
    _alive?.close();
    _alive = null;
  }

  void _bought(PurchaseOutcome outcome) {
    final offer = state.offer!;
    final trialDays = offer.trialDays;
    if (outcome == PurchaseOutcome.purchased && trialDays != null) {
      final trialEnd = ref.read(localNowProvider)().day.addDays(trialDays);
      unawaited(
        ref.read(remindersProvider.notifier).planTrialEndReminder(trialEnd),
      );
    }
    switch (outcome) {
      case PurchaseOutcome.purchased:
        // Opened later, the screen says by itself which plan is on.
        _step(_watchers == 0 ? PlanStep.idle : PlanStep.purchased);
      case PurchaseOutcome.pending:
        _become(PlanTask(offer: offer, pending: offer.product));
      case PurchaseOutcome.cancelled:
        _step(PlanStep.idle);
      case PurchaseOutcome.failed:
        _step(PlanStep.failed);
      case PurchaseOutcome.unconfirmed:
        _step(PlanStep.unconfirmed);
    }
  }

  /// The waiting payment was approved.
  void _entitled(Entitlement entitlement) {
    final pending = state.pending;
    if (pending == null || entitlement.index < pending.entitlement.index) {
      return;
    }
    _become(PlanTask(step: state.step, offer: state.offer));
  }

  void _refused(StoreEvent event) {
    final pending = state.pending;
    if (pending == null || (event.product ?? pending) != pending) return;
    final failed = event.kind == StoreEventKind.failed;
    if (!failed && event.kind != StoreEventKind.cancelled) return;
    _become(
      PlanTask(
        // A restore that runs goes on.
        step: state.step.isRunning
            ? state.step
            : failed
            ? PlanStep.failed
            : PlanStep.idle,
        offer: state.offer,
      ),
    );
  }
}
