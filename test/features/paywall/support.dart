import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/onboarding.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/paywall/paywall_screen.dart';
import 'package:regula/features/paywall/plans.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/purchases/store_gateway.dart';
import 'package:regula/services/session/session_controller.dart';

import '../../services/purchases/fake_store.dart';
import '../patterns/support.dart';

export '../../services/purchases/fake_store.dart';
export '../patterns/support.dart';

/// Has prices, and can wait with its answers.
class ShopStore extends FakeStore {
  Map<StoreProduct, String> prices = {
    StoreProduct.plusYearly: r'$19,99',
    StoreProduct.proYearly: r'$49,99',
    StoreProduct.proMonthly: r'$7,99',
  };
  Completer<void>? offersGate;
  Completer<void>? syncGate;

  List<String> get purchases => [
    for (final line in log)
      if (line.startsWith('buy ')) line.substring(4),
  ];

  @override
  Future<List<StoreOffer>> offers() async {
    await offersGate?.future;
    if (down) throw const StoreUnavailable();
    return [
      for (final MapEntry(:key, :value) in prices.entries)
        StoreOffer(product: key, title: key.id, price: value),
    ];
  }

  @override
  Future<void> sync() async {
    await syncGate?.future;
    return super.sync();
  }

  /// The user has paid.
  void deliver(StoreProduct product) {
    active = [OwnedSubscription(product)];
    emit(StoreEventKind.changed, product: product);
  }
}

class TrialReminders extends Reminders {
  TrialReminders(this.access);

  final NotificationAccess access;
  final trialEnds = <Day>[];

  @override
  DailyReminder build() => DailyReminder(access: access);

  @override
  Future<void> noteLoggedToday() async {}

  @override
  Future<void> planTrialEndReminder(Day trialEnd) async =>
      trialEnds.add(trialEnd);
}

/// `Paywall.png`. The store service cannot tell about trials yet, so the tests
/// say it in its place.
const designPlans = [
  PlanOffer(product: StoreProduct.plusYearly, price: r'$19,99', trialDays: 14),
  PlanOffer(product: StoreProduct.proYearly, price: r'$49,99', trialDays: 14),
  PlanOffer(product: StoreProduct.proMonthly, price: r'$7,99'),
];

class PaywallApp {
  PaywallApp(this.tester, this.container, this.store, this.reminders);

  final WidgetTester tester;
  final ProviderContainer container;
  final ShopStore store;
  final TrialReminders reminders;

  Future<void> press(String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> open([AppRoute route = AppRoute.paywall]) =>
      openPath(tester, route.path);

  Future<void> close() async {
    await tester.tap(find.bySemanticsLabel(tr.close));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallScreen), findsNothing);
  }
}

/// The app on the screen, with the real purchase service on a store without a
/// network. [plans] takes the place of what the service says about them.
Future<PaywallApp> pumpPaywall(
  WidgetTester tester, {
  List<PlanOffer>? plans,
  Entitlement owned = Entitlement.free,
  NotificationAccess access = NotificationAccess.granted,
  void Function(ShopStore store)? change,
}) async {
  final store = ShopStore();
  if (owned != Entitlement.free) {
    store.active = [
      OwnedSubscription(
        owned == Entitlement.pro
            ? StoreProduct.proYearly
            : StoreProduct.plusYearly,
      ),
    ];
  }
  change?.call(store);
  final reminders = TrialReminders(access);
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  if (tester.platformDispatcher.locale.languageCode == 'en') {
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  }
  final container = ProviderContainer(
    overrides: [
      sessionControllerProvider.overrideWith(
        () => TodaySession(TestDiary(), locksWithPin: true),
      ),
      onboardingDoneProvider.overrideWithValue(true),
      localNowProvider.overrideWithValue(
        () => LocalMoment(designDay, const ClockTime(9, 0)),
      ),
      storeGatewayProvider.overrideWithValue(store),
      entitlementStoreProvider.overrideWithValue(MemoryEntitlementStore()),
      remindersProvider.overrideWith(() => reminders),
      if (plans != null) readPlansProvider.overrideWithValue(() async => plans),
    ],
  );
  addTearDown(container.dispose);
  // As in `start.dart`.
  container.listen(entitlementProvider, (_, _) {});
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const RegulaApp()),
  );
  await tester.pumpAndSettle();
  final app = PaywallApp(tester, container, store, reminders);
  await app.open();
  return app;
}
