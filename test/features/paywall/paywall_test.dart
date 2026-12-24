import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/router.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/features/paywall/paywall_screen.dart';
import 'package:regula/features/paywall/paywall_view.dart';
import 'package:regula/features/paywall/plans.dart';
import 'package:regula/features/settings/privacy_policy_screen.dart';
import 'package:regula/features/settings/terms_screen.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/purchases/store_gateway.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';

import 'support.dart';

void main() {
  const yen = [
    PlanOffer(product: StoreProduct.proYearly, price: '¥7,800', trialDays: 7),
    PlanOffer(product: StoreProduct.proMonthly, price: '¥980'),
  ];

  RegulaButton buyButton(WidgetTester tester) => tester.widget(
    find.descendant(
      of: find.byType(PlanBuyButton),
      matching: find.byType(RegulaButton),
    ),
  );
  bool canBuy(WidgetTester tester) => buyButton(tester).onPressed != null;
  Future<void> buy(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(PlanBuyButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PlanBuyButton));
    await tester.pumpAndSettle();
  }

  Entitlement owned(PaywallApp app) => app.container.read(entitlementProvider);

  group('prices', () {
    testWidgets('come from the store, without a trial it is a subscription', (
      tester,
    ) async {
      final app = await pumpPaywall(tester);
      expect(find.text(r'$49,99'), findsOneWidget);
      expect(find.text(r'$7,99'), findsOneWidget);
      expect(buyButton(tester).label, tr.paywallSubscribe);
      expect(find.text(tr.paywallYearlyTerms(r'$49,99')), findsOneWidget);
      expect(find.byType(TrialTimeline), findsNothing);
      expect(find.textContaining('ücretsiz dene'), findsNothing);
      expect(find.textContaining('gün ücretsiz'), findsNothing);

      await app.press(tr.paywallMonthly);
      expect(find.text(tr.paywallMonthlyTerms(r'$7,99')), findsOneWidget);
      // The store has only a yearly Plus.
      await app.press(tr.paywallPlus);
      expect(find.text(r'$19,99'), findsOneWidget);
      expect(find.text(tr.paywallMonthly), findsNothing);
      expect(find.text(tr.paywallYearlyTerms(r'$19,99')), findsOneWidget);
      await buy(tester);
      expect(app.store.purchases, [StoreProduct.plusYearly.id]);
    });

    testWidgets('another currency and another trial', (tester) async {
      final app = await pumpPaywall(tester, plans: yen);
      expect(find.text('¥7,800'), findsOneWidget);
      expect(find.text(tr.paywallTrial(7)), findsOneWidget);
      expect(buyButton(tester).label, '7 gün ücretsiz dene');
      expect(find.text('29 Aralık'), findsOneWidget);
      expect(find.text('27 Aralık'), findsOneWidget);
      expect(find.text(tr.paywallCharged('¥7,800')), findsOneWidget);
      expect(textsOn(tester).join(), isNot(contains(r'$')));
      expect(textsOn(tester).join(), isNot(contains('14')));

      // Only the plan that has a trial promises one.
      await app.press(tr.paywallMonthly);
      expect(find.byType(TrialTimeline), findsNothing);
      expect(buyButton(tester).label, tr.paywallSubscribe);
    });

    testWidgets('the charged amount is the largest price', (tester) async {
      await pumpPaywall(tester, plans: designPlans);
      // The text of a button takes its style from the button.
      double size(Text text) => tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: find.byWidget(text),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!
          .fontSize!;
      final texts = tester.widgetList<Text>(find.byType(Text)).toList();
      final charged = size(tester.widget(find.text(r'$49,99')));
      final others = [
        for (final text in texts)
          if (text.data!.contains(r'$') && !text.data!.startsWith(r'$') ||
              text.data!.contains('ücretsiz') ||
              text.data!.contains('alınır'))
            text,
      ];
      expect(others.length, greaterThanOrEqualTo(4));
      for (final text in others) {
        expect(size(text), lessThan(charged), reason: text.data);
      }
      expect(size(tester.widget(find.text(r'$7,99'))), charged);
    });

    test('no price, currency or trial length in the code or the texts', () {
      final sources = [
        for (final file in Directory('lib/features/paywall').listSync())
          (file as File).readAsStringSync(),
        for (final language in ['tr', 'en'])
          File('lib/l10n/app_$language.arb')
              .readAsLinesSync()
              .where((line) => line.contains('"paywall'))
              .join('\n'),
      ];
      expect(sources, hasLength(5));
      for (final source in sources) {
        expect(
          source,
          isNot(matches(RegExp(r'[€£¥₺]|\bUSD\b|\bTRY\b|\d[.,]99|\b14\b'))),
        );
        expect(
          source.toLowerCase(),
          isNot(
            matches(RegExp('indirim|sınırlı süre|son şans|kaçırma|% off|sale')),
          ),
        );
      }
    });
  });

  group('trial', () {
    testWidgets('the days and the reminder', (tester) async {
      await pumpPaywall(tester, plans: designPlans);
      expect(find.text('3 Ocak'), findsOneWidget);
      expect(find.text(tr.paywallReminder), findsOneWidget);
      expect(find.text('5 Ocak'), findsOneWidget);
      expect(
        find.text(tr.paywallYearlyTrialTerms(14, r'$49,99')),
        findsOneWidget,
      );
    });

    for (final access in [
      NotificationAccess.askable,
      NotificationAccess.refused,
      NotificationAccess.switchedOff,
    ]) {
      testWidgets('promises no reminder when ${access.name}', (tester) async {
        await pumpPaywall(tester, plans: designPlans, access: access);
        expect(find.text(tr.paywallReminder), findsNothing);
        expect(find.textContaining('atırlat'), findsNothing);
        expect(find.text('3 Ocak'), findsOneWidget);
        expect(find.text(tr.paywallTwoDaysLeft), findsOneWidget);
        expect(find.text('5 Ocak'), findsOneWidget);
      });
    }

    testWidgets('one that is too short for a reminder', (tester) async {
      await pumpPaywall(
        tester,
        plans: const [
          PlanOffer(
            product: StoreProduct.proYearly,
            price: '1 kr',
            trialDays: 1,
          ),
        ],
      );
      expect(find.text(tr.paywallReminder), findsNothing);
      expect(find.text('23 Aralık'), findsOneWidget);
    });

    testWidgets('plans the reminder once it was bought, also when closed', (
      tester,
    ) async {
      final app = await pumpPaywall(tester, plans: designPlans);
      await buy(tester);
      expect(app.reminders.trialEnds, isEmpty);
      await app.close();
      app.store.deliver(StoreProduct.proYearly);
      await tester.pumpAndSettle();
      expect(app.reminders.trialEnds, [designDay.addDays(14)]);
      expect(find.byType(PaywallScreen), findsNothing);
    });

    testWidgets('without one no reminder is planned', (tester) async {
      final app = await pumpPaywall(tester);
      await buy(tester);
      app.store.deliver(StoreProduct.proYearly);
      await tester.pumpAndSettle();
      expect(app.reminders.trialEnds, isEmpty);
    });
  });

  group('states', () {
    testWidgets('loading: can be closed from the first frame, cannot buy', (
      tester,
    ) async {
      final gate = Completer<void>();
      final app = await pumpPaywall(
        tester,
        change: (store) => store.offersGate = gate,
      );
      expect(find.text(tr.paywallLoading), findsOneWidget);
      expect(canBuy(tester), isFalse);
      await app.close();

      // The very first frame that has the screen.
      unawaited(app.container.read(routerProvider).push<void>('/plans'));
      for (var i = 0; i < 5; i++) {
        if (find.byType(PaywallScreen).evaluate().isNotEmpty) break;
        await tester.pump();
      }
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(find.text(tr.paywallLoading), findsOneWidget);
      expect(find.byWidgetPredicate(_isClose), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(canBuy(tester), isTrue);
    });

    testWidgets('store out of reach: no price, no purchase, try again', (
      tester,
    ) async {
      final app = await pumpPaywall(tester, change: (s) => s.down = true);
      expect(find.text(tr.paywallUnreachable), findsOneWidget);
      expect(canBuy(tester), isFalse);
      expect(find.bySemanticsLabel(tr.close), findsOneWidget);
      app.store.down = false;
      await app.press(tr.tryAgain);
      expect(find.text(tr.paywallUnreachable), findsNothing);
      expect(find.text(r'$49,99'), findsOneWidget);
      expect(canBuy(tester), isTrue);
    });

    testWidgets('a store without products counts as out of reach', (
      tester,
    ) async {
      await pumpPaywall(tester, change: (s) => s.prices = {});
      expect(find.text(tr.paywallUnreachable), findsOneWidget);
      expect(canBuy(tester), isFalse);
    });

    testWidgets('a double tap buys once, the screen can be closed meanwhile', (
      tester,
    ) async {
      final app = await pumpPaywall(tester);
      await tester.ensureVisible(find.byType(PlanBuyButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PlanBuyButton));
      await tester.tap(find.byType(PlanBuyButton));
      await tester.pumpAndSettle();
      expect(app.store.purchases, [StoreProduct.proYearly.id]);
      expect(buyButton(tester).label, tr.paywallBuying);
      expect(canBuy(tester), isFalse);

      await app.close();
      // Opened again, the same purchase still runs.
      await app.open();
      expect(canBuy(tester), isFalse);
      app.store.emit(StoreEventKind.cancelled, product: StoreProduct.proYearly);
      await tester.pumpAndSettle();
      expect(canBuy(tester), isTrue);
    });

    testWidgets('cancelled: the same choice, no error', (tester) async {
      final app = await pumpPaywall(tester);
      await app.press(tr.paywallMonthly);
      final before = textsOn(tester);
      await buy(tester);
      app.store.emit(
        StoreEventKind.cancelled,
        product: StoreProduct.proMonthly,
      );
      await tester.pumpAndSettle();
      expect(textsOn(tester), before);
      expect(find.byType(PaywallNews), findsNothing);
      expect(canBuy(tester), isTrue);
      expect(owned(app), Entitlement.free);
    });

    testWidgets('pending: grants nothing, opens later by itself', (
      tester,
    ) async {
      final app = await pumpPaywall(tester);
      await buy(tester);
      app.store.emit(StoreEventKind.pending, product: StoreProduct.proYearly);
      await tester.pumpAndSettle();
      expect(find.text(tr.paywallPendingTitle), findsOneWidget);
      expect(find.text(tr.paywallDoneTitle(tr.paywallPro)), findsNothing);
      expect(find.text(tr.paywallOwned(tr.paywallPro)), findsNothing);
      expect(canBuy(tester), isFalse);
      expect(owned(app), Entitlement.free);

      app.store.deliver(StoreProduct.proYearly);
      await tester.pumpAndSettle();
      expect(find.text(tr.paywallPendingTitle), findsNothing);
      expect(find.text(tr.paywallOwned(tr.paywallPro)), findsOneWidget);
    });

    testWidgets('failed and not confirmed', (tester) async {
      final app = await pumpPaywall(tester);
      await buy(tester);
      app.store.emit(StoreEventKind.failed, product: StoreProduct.proYearly);
      await tester.pumpAndSettle();
      expect(find.text(tr.paywallFailed), findsOneWidget);
      expect(canBuy(tester), isTrue);

      app.store.closesSheetFirst = true;
      await buy(tester);
      expect(find.text(tr.paywallFailed), findsNothing);
      expect(find.text(tr.paywallUnconfirmed), findsOneWidget);
      expect(owned(app), Entitlement.free);
      // Forgotten when the screen is opened the next time.
      await app.close();
      await app.open();
      expect(find.byType(PaywallNews), findsNothing);
    });

    testWidgets('bought: says what it opened and closes', (tester) async {
      final app = await pumpPaywall(tester);
      await buy(tester);
      app.store.deliver(StoreProduct.proYearly);
      await tester.pumpAndSettle();
      expect(find.text(tr.paywallDoneTitle(tr.paywallPro)), findsOneWidget);
      expect(find.text(tr.paywallPatterns), findsOneWidget);
      expect(find.bySemanticsLabel(tr.close), findsOneWidget);
      await app.press(tr.paywallDone);
      expect(find.byType(PaywallScreen), findsNothing);
      await app.open();
      expect(find.text(tr.paywallOwned(tr.paywallPro)), findsOneWidget);
    });
  });

  testWidgets('what is hidden below the close button comes back', (
    tester,
  ) async {
    // The purchase starts at the end of a page longer than the next one.
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 760);
    addTearDown(tester.view.reset);
    final app = await pumpPaywall(tester, plans: designPlans);
    double hidden() =>
        tester.widget<Opacity>(find.byType(Opacity).last).opacity;
    expect(hidden(), 0);
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    expect(hidden(), 1);
    await buy(tester);
    app.store.deliver(StoreProduct.proYearly);
    await tester.pumpAndSettle();
    expect(find.text(tr.paywallDoneTitle(tr.paywallPro)), findsOneWidget);
    expect(hidden(), 0);
  });

  group('restore', () {
    testWidgets('found', (tester) async {
      final app = await pumpPaywall(tester);
      app.store
        ..syncGate = Completer<void>()
        ..active = [const OwnedSubscription(StoreProduct.plusYearly)];
      await app.press(tr.paywallRestore);
      expect(find.text(tr.paywallRestoring), findsOneWidget);
      expect(canBuy(tester), isFalse);
      app.store.syncGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(tr.paywallRestored(tr.paywallPlus)), findsOneWidget);
      expect(owned(app), Entitlement.plus);
    });

    testWidgets('nothing there, then no answer', (tester) async {
      final app = await pumpPaywall(tester);
      await app.press(tr.paywallRestore);
      expect(find.text(tr.paywallNothingFound), findsOneWidget);
      app.store.down = true;
      await app.press(tr.paywallRestore);
      expect(find.text(tr.paywallNothingFound), findsNothing);
      expect(find.text(tr.paywallRestoreFailed), findsOneWidget);
      expect(canBuy(tester), isTrue);
    });
  });

  group('already paid', () {
    testWidgets('Plus can go on to Pro', (tester) async {
      final app = await pumpPaywall(tester, owned: Entitlement.plus);
      expect(find.text(tr.paywallReplacesPlus), findsOneWidget);
      await app.press(tr.paywallPlus);
      expect(find.text(tr.paywallOwned(tr.paywallPlus)), findsOneWidget);
      expect(find.byType(PlanBuyButton), findsNothing);
      await app.press(tr.paywallPro);
      await buy(tester);
      expect(app.store.purchases, [StoreProduct.proYearly.id]);
      app.store.deliver(StoreProduct.proYearly);
      await tester.pumpAndSettle();
      expect(find.text(tr.paywallDoneTitle(tr.paywallPro)), findsOneWidget);
    });

    testWidgets('Pro has nothing left to buy', (tester) async {
      final app = await pumpPaywall(tester, owned: Entitlement.pro);
      expect(find.text(tr.paywallOwned(tr.paywallPro)), findsOneWidget);
      expect(find.byType(PlanBuyButton), findsNothing);
      await app.press(tr.paywallPlus);
      expect(find.text(tr.paywallOwnedAbove), findsOneWidget);
      expect(find.byType(PlanBuyButton), findsNothing);
      expect(find.text(tr.paywallRestore), findsOneWidget);
    });
  });

  testWidgets('terms and privacy stay in the app, one screen per double tap', (
    tester,
  ) async {
    final app = await pumpPaywall(tester);
    for (final (link, screen) in [
      (tr.paywallTerms, TermsScreen),
      (tr.paywallPrivacy, PrivacyPolicyScreen),
    ]) {
      await tester.ensureVisible(find.text(link));
      await tester.pumpAndSettle();
      await tester.tap(find.text(link));
      await tester.tap(find.text(link));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
      expect(find.text(tr.draftTitle), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(tr.back));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsNothing);
      expect(find.byType(PaywallScreen), findsOneWidget);
    }
    await app.close();
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('how to cancel, free things and links', (tester) async {
      await pumpPaywall(tester);
      final isIos = platform == TargetPlatform.iOS;
      expect(
        find.text(tr.paywallCancelAppStore),
        isIos ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(tr.paywallCancelGooglePlay),
        isIos ? findsNothing : findsOneWidget,
      );
      for (final text in [
        tr.paywallAlwaysFree,
        tr.paywallRestore,
        tr.paywallTerms,
        tr.paywallPrivacy,
      ]) {
        expect(find.text(text), findsOneWidget);
      }
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await pumpPaywall(tester, plans: designPlans);
    void radio(String label, {required bool checked}) => expect(
      tester.getSemantics(find.bySemanticsLabel(label)),
      isSemantics(
        label: label,
        isInMutuallyExclusiveGroup: true,
        hasCheckedState: true,
        isChecked: checked,
        hasTapAction: true,
      ),
    );
    radio(tr.paywallPlus, checked: false);
    radio(tr.paywallPro, checked: true);
    final yearly =
        '${tr.paywallYearly}\n${tr.paywallTrial(14)}\n'
        r'$49,99';
    final monthly =
        '${tr.paywallMonthly}\n${tr.paywallRenewsMonthly}\n'
        r'$7,99';
    radio(yearly, checked: true);
    radio(monthly, checked: false);
    expect(
      find.bySemanticsLabel(
        tr.paywallButtonYearly(tr.paywallTry(14), r'$49,99'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('5 Ocak\n${tr.paywallCharged(r'$49,99')}'),
      findsOneWidget,
    );

    // The button works for the screen reader, not only for a finger.
    final button = tester.getSemantics(find.byType(PlanBuyButton));
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        nodeId: button.id,
        viewId: tester.view.viewId,
      ),
    );
    await tester.pumpAndSettle();
    expect(app.store.purchases, [StoreProduct.proYearly.id]);
    handle.dispose();
  });

  testWidgets('a lock closes the screen, the purchase goes on', (tester) async {
    final app = await pumpPaywall(tester);
    await buy(tester);
    app.container.read(lockControlsProvider).lock();
    await tester.pumpAndSettle();
    expect(find.byType(PaywallScreen), findsNothing);
    app.store.deliver(StoreProduct.proYearly);
    await tester.pumpAndSettle();
    expect(owned(app), Entitlement.pro);
    expect(tester.takeException(), isNull);
  });

  test('only the settings and paid features open the screen', () {
    final callers = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            RegExp(r"AppRoute\.paywall\b|'/plans'|\bPaywallScreen\(")
                .hasMatch(file.readAsStringSync()))
          file.path,
    ]..sort();
    expect(callers, [
      'lib/app/router.dart',
      'lib/app/routes.dart',
      // Only its question about the limit and the link below the list.
      'lib/features/labels/labels_screen.dart',
      'lib/features/patterns/found_pattern_card.dart',
      'lib/features/paywall/paywall_screen.dart',
      'lib/features/settings/settings_screen.dart',
    ]);
  });
}

List<String> textsOn(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text))) text.data!,
];

bool _isClose(Widget widget) =>
    widget is RegulaIconButton &&
    widget.glyph == RegulaGlyph.close &&
    widget.onPressed != null;
