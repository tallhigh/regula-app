import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/features/paywall/paywall_view.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/purchases/store_gateway.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/segmented_control.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

Future<PaywallApp> _bought(WidgetTester tester, StoreEventKind end) async {
  final app = await pumpPaywall(tester, plans: designPlans);
  await tester.ensureVisible(find.byType(PlanBuyButton));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(PlanBuyButton));
  await tester.pumpAndSettle();
  if (end == StoreEventKind.changed) {
    app.store.deliver(StoreProduct.proYearly);
  } else {
    app.store.emit(end, product: StoreProduct.proYearly);
  }
  await tester.pumpAndSettle();
  return app;
}

final _states = <String, Future<void> Function(WidgetTester tester)>{
  'trial': (tester) => pumpPaywall(tester, plans: designPlans),
  'trial_no_reminder': (tester) => pumpPaywall(
    tester,
    plans: designPlans,
    access: NotificationAccess.refused,
  ),
  'no_trial': pumpPaywall,
  'plus': (tester) async {
    await pumpPaywall(tester);
    await tester.tap(
      find
          .descendant(
            of: find.byType(SegmentedControl<Entitlement>),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pumpAndSettle();
  },
  'loading': (tester) =>
      pumpPaywall(tester, change: (s) => s.offersGate = Completer<void>()),
  'unreachable': (tester) => pumpPaywall(tester, change: (s) => s.down = true),
  'buying': (tester) async {
    await pumpPaywall(tester, plans: designPlans);
    await tester.ensureVisible(find.byType(PlanBuyButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PlanBuyButton));
    await tester.pumpAndSettle();
  },
  'pending': (tester) => _bought(tester, StoreEventKind.pending),
  'failed': (tester) => _bought(tester, StoreEventKind.failed),
  'bought': (tester) => _bought(tester, StoreEventKind.changed),
  'nothing_found': (tester) async {
    await pumpPaywall(tester);
    final restore = find.byType(RegulaButton).at(1);
    await tester.ensureVisible(restore);
    await tester.pumpAndSettle();
    await tester.tap(restore);
    await tester.pumpAndSettle();
  },
  'owned_plus': (tester) => pumpPaywall(tester, owned: Entitlement.plus),
  'owned_pro': (tester) => pumpPaywall(tester, owned: Entitlement.pro),
};

void main() {
  setUpAll(loadAppFonts);

  // The design is drawn for iOS.
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  for (final (variant, brightness, locale, scale, small) in [
    ('light', Brightness.light, const Locale('tr', 'TR'), 1.0, false),
    ('dark', Brightness.dark, const Locale('tr', 'TR'), 1.0, false),
    ('light_rtl', Brightness.light, const Locale('he'), 1.0, false),
    ('light_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0, false),
    ('small', Brightness.light, const Locale('tr', 'TR'), 1.0, true),
    ('small_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0, true),
  ]) {
    for (final MapEntry(key: name, value: show) in _states.entries) {
      // The other states are there with large text on the small screen.
      if (variant == 'small' && !{'trial', 'no_trial', 'plus'}.contains(name)) {
        continue;
      }
      testWidgets('$name golden: $variant', (tester) async {
        useDesignDevice(
          tester,
          brightness: brightness,
          locale: locale,
          scale: scale,
        );
        if (small) {
          tester.view
            ..physicalSize = const Size(320, 568) * goldenPixelRatio
            ..padding = FakeViewPadding.zero;
        }
        await show(tester);
        Future<void> expectGolden(String name) async {
          expect(tester.takeException(), isNull);
          expect(clippedTexts(tester), isEmpty);
          await expectLater(
            captureScreen(tester),
            matchesGoldenFile('goldens/$name.png'),
          );
        }

        final page = find.byType(SingleChildScrollView).last;
        final position = tester
            .state<ScrollableState>(
              find.descendant(of: page, matching: find.byType(Scrollable)),
            )
            .position;
        position.jumpTo(0);
        await tester.pumpAndSettle();
        await expectGolden('${name}_$variant');
        if (position.maxScrollExtent > 0 && variant != 'dark') {
          position.jumpTo(position.maxScrollExtent);
          await tester.pumpAndSettle();
          await expectGolden('${name}_${variant}_end');
        }
        // The service gives up waiting for the prices.
        if (name == 'loading') await tester.pump(const Duration(seconds: 21));
      }, variant: ios);
    }
  }
}
