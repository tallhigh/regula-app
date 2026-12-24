import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/paywall/paywall_view.dart';
import 'package:regula/features/paywall/plans.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/purchases/store_gateway.dart';
import 'package:regula/ui/components/notice_card.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/segmented_control.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// `design/png/Paywall.png`, described in `docs/paywall.md`. Opened only from
/// the settings and from a paid feature. Knows nothing about the open diary.
class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key}) : _first = Entitlement.pro;

  /// Opened from a feature of Plus.
  const PaywallScreen.plus({super.key}) : _first = Entitlement.plus;

  /// The plan that is shown first.
  final Entitlement _first;

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  late Entitlement _tier = widget._first;
  bool _yearly = true;

  /// Null while the store is asked. Empty if it gave no answer.
  List<PlanOffer>? _offers;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    var offers = const <PlanOffer>[];
    try {
      offers = await ref.read(readPlansProvider)();
    } on StoreUnavailable {
      // The user is told below.
    }
    if (mounted) setState(() => _offers = offers);
  }

  /// One screen for a double tap.
  Future<void> _open(AppRoute route) async {
    if (_opening) return;
    _opening = true;
    try {
      await context.push<void>(route.path);
    } finally {
      _opening = false;
    }
  }

  void _close() => unawaited(Navigator.maybePop(context));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final PlanTask(:step, :offer, :pending) = ref.watch(planTasksProvider);
    final tasks = ref.read(planTasksProvider.notifier);
    final owned = ref.watch(entitlementProvider);

    if (step == PlanStep.purchased) {
      final bought = offer!.product.entitlement;
      return PaywallPage(
        title: l10n.paywallDoneTitle(_name(l10n, bought)),
        isNews: true,
        onClose: _close,
        actions: [
          RegulaButton.primary(label: l10n.paywallDone, onPressed: _close),
        ],
        children: [
          Text(
            l10n.paywallDoneBody,
            style: RegulaText.body.copyWith(color: context.colors.sub),
          ),
          PlanFeatures(bought),
        ],
      );
    }

    final running = step.isRunning;
    // The screen shows what the store was asked for, also when it was closed
    // meanwhile.
    final buying = step == PlanStep.buying ? offer : null;
    if (buying != null) {
      _tier = buying.product.entitlement;
      _yearly = buying.isYearly;
    }
    final covered = owned.index >= _tier.index;
    final offers = _offers
        ?.where((offer) => offer.product.entitlement == _tier)
        .toList();
    final selected =
        buying ??
        offers?.where((offer) => offer.isYearly == _yearly).firstOrNull ??
        offers?.firstOrNull;
    // Without a price nothing can be bought.
    final canBuy = selected != null && !running && pending == null;

    return PaywallPage(
      title: _tier == Entitlement.pro
          ? l10n.paywallTitle
          : l10n.paywallTitlePlus,
      onClose: _close,
      actions: [
        if (pending != null && !covered)
          Semantics(
            container: true,
            liveRegion: true,
            child: NoticeCard(
              title: l10n.paywallPendingTitle,
              body: l10n.paywallPendingBody,
            ),
          ),
        ?_news(l10n, step, owned, covered: covered, isPending: pending != null),
        if (!covered)
          PlanBuyButton(
            offer: selected,
            isBuying: step == PlanStep.buying,
            onPressed: canBuy ? () => unawaited(tasks.buy(selected)) : null,
          ),
        if (!covered && selected != null) PaywallNote(_terms(l10n, selected)),
        if (covered || selected != null)
          PaywallNote(
            defaultTargetPlatform == TargetPlatform.iOS
                ? l10n.paywallCancelAppStore
                : l10n.paywallCancelGooglePlay,
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: RegulaSpace.x8,
          children: [
            RegulaButton.smallLink(
              label: step == PlanStep.restoring
                  ? l10n.paywallRestoring
                  : l10n.paywallRestore,
              onPressed: running ? null : () => unawaited(tasks.restore()),
            ),
            RegulaButton.smallLink(
              label: l10n.paywallTerms,
              onPressed: () => unawaited(_open(AppRoute.terms)),
            ),
            RegulaButton.smallLink(
              label: l10n.paywallPrivacy,
              onPressed: () => unawaited(_open(AppRoute.privacyPolicy)),
            ),
          ],
        ),
      ],
      children: [
        SegmentedControl<Entitlement>(
          semanticLabel: l10n.paywallTiers,
          segments: {
            for (final tier in [Entitlement.plus, Entitlement.pro])
              tier: _name(l10n, tier),
          },
          value: _tier,
          onChanged: running ? null : (tier) => setState(() => _tier = tier),
        ),
        PlanFeatures(_tier),
        if (covered)
          PlanMessage(
            owned == _tier
                ? l10n.paywallOwned(_name(l10n, owned))
                : l10n.paywallOwnedAbove,
          )
        else ...[
          if (offers == null)
            PlanMessage(l10n.paywallLoading)
          else if (offers.isEmpty)
            PlanMessage(
              l10n.paywallUnreachable,
              action: RegulaButton.secondary(
                label: l10n.tryAgain,
                onPressed: () {
                  setState(() => _offers = null);
                  unawaited(_load());
                },
              ),
            )
          else
            PlanChoice(
              offers: offers,
              selected: selected!,
              onChanged: running
                  ? null
                  : (offer) => setState(() => _yearly = offer.isYearly),
            ),
          if (selected?.trialDays case final days?)
            _timeline(l10n, selected!, days),
          if (owned == Entitlement.plus && selected != null)
            PaywallNote.start(l10n.paywallReplacesPlus),
        ],
        Text(
          l10n.paywallAlwaysFree,
          style: RegulaText.bodySmall.copyWith(
            fontWeight: FontWeight.w600,
            color: context.colors.ink,
          ),
        ),
      ],
    );
  }

  /// The reminder is promised only if the phone would show it.
  Widget _timeline(AppLocalizations l10n, PlanOffer offer, int days) {
    final now = ref.watch(localNowProvider)();
    final format = ref.watch(regionalFormatProvider);
    final end = now.day.addDays(days);
    final reminder = trialEndReminder(trialEnd: end, now: now);
    final canRemind =
        ref.watch(remindersProvider).access == NotificationAccess.granted;
    return TrialTimeline([
      (l10n.paywallToday, l10n.paywallFullAccess),
      if (reminder != null)
        (
          format.dayMonthLong(reminder.day.month, reminder.day.day),
          canRemind ? l10n.paywallReminder : l10n.paywallTwoDaysLeft,
        ),
      (
        format.dayMonthLong(end.month, end.day),
        l10n.paywallCharged(offer.price),
      ),
    ]);
  }

  Widget? _news(
    AppLocalizations l10n,
    PlanStep step,
    Entitlement owned, {
    required bool covered,
    required bool isPending,
  }) => switch (step) {
    PlanStep.failed => PaywallNews(l10n.paywallFailed, isError: true),
    PlanStep.unconfirmed when !covered => PaywallNews(l10n.paywallUnconfirmed),
    PlanStep.restored => PaywallNews(l10n.paywallRestored(_name(l10n, owned))),
    // The notice about the payment says more.
    PlanStep.nothingFound when !isPending => PaywallNews(
      l10n.paywallNothingFound,
    ),
    PlanStep.storeUnavailable => PaywallNews(
      l10n.paywallRestoreFailed,
      isError: true,
    ),
    _ => null,
  };
}

String _name(AppLocalizations l10n, Entitlement tier) =>
    tier == Entitlement.pro ? l10n.paywallPro : l10n.paywallPlus;

String _terms(AppLocalizations l10n, PlanOffer offer) =>
    switch ((offer.isYearly, offer.trialDays)) {
      (true, null) => l10n.paywallYearlyTerms(offer.price),
      (false, null) => l10n.paywallMonthlyTerms(offer.price),
      (true, final days?) => l10n.paywallYearlyTrialTerms(days, offer.price),
      (false, final days?) => l10n.paywallMonthlyTrialTerms(days, offer.price),
    };
