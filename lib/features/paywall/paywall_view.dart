import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/features/paywall/plans.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/option_grid.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// The frame: a heading beside the close button, the content, and [actions] at
/// the bottom. All but the close button scrolls together when it does not fit.
class PaywallPage extends StatefulWidget {
  const PaywallPage({
    required this.title,
    required this.onClose,
    required this.children,
    required this.actions,
    this.isNews = false,
    super.key,
  });

  final String title;

  /// Never null: the screen can be left at any time.
  final VoidCallback onClose;
  final List<Widget> children;
  final List<Widget> actions;

  /// The [title] is read aloud when it appears.
  final bool isNews;

  @override
  State<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends State<PaywallPage> {
  /// How far the content is scrolled.
  final _offset = ValueNotifier<double>(0);

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 34 in the design, which holds the home indicator of iOS.
    final bottom = math.max(34.0, MediaQuery.viewPaddingOf(context).bottom);
    final button = RegulaSpace.touchTarget;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        // The offset also changes when the content gets shorter.
        child: NotificationListener<Notification>(
          onNotification: (notification) {
            if (notification
                case ScrollMetricsNotification(:final metrics) ||
                    ScrollUpdateNotification(:final metrics)) {
              _offset.value = metrics.pixels;
            }
            return false;
          },
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    RegulaSpace.screen,
                    RegulaSpace.x12,
                    RegulaSpace.screen,
                    bottom,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(
                        0,
                        constraints.maxHeight - RegulaSpace.x12 - bottom,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: RegulaSpace.x16,
                          children: [
                            _heading(context, button),
                            ...widget.children,
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: RegulaSpace.x12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: RegulaSpace.x8,
                            children: widget.actions,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Hides what scrolls below the close button.
              PositionedDirectional(
                top: 0,
                start: 0,
                end: 0,
                height: RegulaSpace.x12 + button + RegulaSpace.x8,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _offset,
                    builder: (context, child) => Opacity(
                      opacity: (_offset.value / button).clamp(0, 1),
                      child: child,
                    ),
                    child: ColoredBox(color: context.colors.bg),
                  ),
                ),
              ),
              PositionedDirectional(
                top: RegulaSpace.x12,
                end: RegulaSpace.screen,
                child: RegulaIconButton(
                  glyph: RegulaGlyph.close,
                  semanticLabel: AppLocalizations.of(context).close,
                  onPressed: widget.onClose,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(BuildContext context, double button) {
    // Smaller than on the other screens.
    final style = Theme.of(context).textTheme.displaySmall!
        .copyWith(fontSize: 28);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: button),
      child: Padding(
        padding: EdgeInsetsDirectional.only(end: button + RegulaSpace.x12),
        child: Semantics(
          header: true,
          liveRegion: widget.isNews,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Large text is made smaller when a word would break.
              final scale = MediaQuery.textScalerOf(context).scale(28) / 28;
              final word = longestWordWidth(context, widget.title, style);
              final fitting = scale * constraints.maxWidth / word;
              return Text(
                widget.title,
                style: style,
                textScaler: fitting < scale
                    ? TextScaler.linear(math.max(1, fitting))
                    : null,
              );
            },
          ),
        ),
      ),
    );
  }
}

/// What [tier] brings, the same list as `paidFeaturesOf`.
class PlanFeatures extends StatelessWidget {
  const PlanFeatures(this.tier, {super.key});

  final Entitlement tier;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final freeLabels = paidFeaturesOf(Entitlement.free).customLabelLimit!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (final (title, detail) in [
          if (tier == Entitlement.pro) ...[
            (l10n.paywallPatterns, l10n.paywallPatternsDetail),
            (l10n.paywallReport, l10n.paywallReportDetail),
            (l10n.paywallAllOfPlus, l10n.paywallAllOfPlusDetail),
          ] else ...[
            (l10n.paywallLabels, l10n.paywallLabelsDetail(freeLabels)),
            (l10n.paywallThemes, l10n.paywallThemesDetail),
            (l10n.paywallWidget, l10n.paywallWidgetDetail),
          ],
        ])
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: RegulaSpace.x12,
              children: [
                const RegulaIcon(
                  RegulaGlyph.check,
                  semanticLabel: null,
                  bold: true,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        title,
                        style: RegulaText.body.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.ink,
                        ),
                      ),
                      Text(
                        detail,
                        style: RegulaText.note.copyWith(color: colors.sub),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The billing periods, read as radio buttons.
class PlanChoice extends StatelessWidget {
  const PlanChoice({
    required this.offers,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<PlanOffer> offers;
  final PlanOffer selected;

  /// Null while the choice is fixed.
  final ValueChanged<PlanOffer>? onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    role: SemanticsRole.radioGroup,
    label: AppLocalizations.of(context).paywallPeriods,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RegulaSpace.x8,
      children: [
        for (final offer in offers)
          _PlanCard(
            offer: offer,
            selected: offer.product == selected.product,
            onTap: onChanged == null ? null : () => onChanged!(offer),
          ),
      ],
    ),
  );
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.offer,
    required this.selected,
    required this.onTap,
  });

  final PlanOffer offer;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final border = selected ? 2.5 : 1.5;
    final enabled = onTap != null;
    final ink = enabled ? colors.ink : colors.sub;
    final edge = enabled ? colors.ink : colors.tick;
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: enabled,
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RegulaRadius.button),
          side: BorderSide(color: selected ? edge : colors.line, width: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: RegulaSpace.card,
                vertical: 10,
              ),
              child: Row(
                spacing: RegulaSpace.x12,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? edge : colors.tick,
                        width: selected ? 7 : 2,
                      ),
                    ),
                  ),
                  Expanded(
                    // A long price goes below the name.
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: RegulaSpace.x12,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              offer.isYearly
                                  ? l10n.paywallYearly
                                  : l10n.paywallMonthly,
                              style: RegulaText.body.copyWith(
                                fontWeight: FontWeight.w600,
                                color: ink,
                              ),
                            ),
                            Text(
                              switch (offer.trialDays) {
                                final days? => l10n.paywallTrial(days),
                                null when offer.isYearly =>
                                  l10n.paywallRenewsYearly,
                                null => l10n.paywallRenewsMonthly,
                              },
                              style: RegulaText.note.copyWith(
                                color: colors.sub,
                              ),
                            ),
                          ],
                        ),
                        // What is charged. No other price may be as large.
                        Text(
                          offer.price,
                          style: RegulaText.sectionLarge.copyWith(color: ink),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The days of a trial, each a date and what happens then. Below each other
/// when a word would not fit beside the others.
class TrialTimeline extends StatelessWidget {
  const TrialTimeline(this.steps, {super.key});

  final List<(String, String)> steps;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final dateStyle = RegulaText.note.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.ink,
    );
    final textStyle = RegulaText.label.copyWith(
      fontWeight: FontWeight.w400,
      color: colors.sub,
    );
    var longest = 0.0;
    for (final (date, text) in steps) {
      longest = math.max(longest, longestWordWidth(context, date, dateStyle));
      longest = math.max(longest, longestWordWidth(context, text, textStyle));
    }
    final cells = [
      for (final (i, (date, text)) in steps.indexed)
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: RegulaSpace.x4,
            children: [
              Container(
                height: 5,
                decoration: BoxDecoration(
                  color: i == 0 ? colors.ink : colors.tick,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Text(date, style: dateStyle),
              Text(text, style: textStyle),
            ],
          ),
        ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final gaps = RegulaSpace.x8 * (cells.length - 1);
        final fits = (constraints.maxWidth - gaps) / cells.length >= longest;
        return Flex(
          direction: fits ? Axis.horizontal : Axis.vertical,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: fits
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.stretch,
          spacing: fits ? RegulaSpace.x8 : RegulaSpace.x12,
          children: [
            for (final cell in cells) fits ? Expanded(child: cell) : cell,
          ],
        );
      },
    );
  }
}

/// Takes the place of the prices.
class PlanMessage extends StatelessWidget {
  const PlanMessage(this.text, {this.action, super.key});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.card,
      borderRadius: BorderRadius.circular(RegulaRadius.card),
    ),
    child: Padding(
      padding: const EdgeInsets.all(RegulaSpace.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RegulaSpace.x12,
        children: [
          Semantics(
            container: true,
            liveRegion: true,
            child: Text(
              text,
              style: RegulaText.body.copyWith(color: context.colors.ink),
            ),
          ),
          ?action,
        ],
      ),
    ),
  );
}

/// Names the price for the screen reader, which would read it only later.
class PlanBuyButton extends StatelessWidget {
  const PlanBuyButton({
    required this.offer,
    required this.isBuying,
    required this.onPressed,
    super.key,
  });

  /// Null without a price.
  final PlanOffer? offer;
  final bool isBuying;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final offer = this.offer;
    final label = switch (offer?.trialDays) {
      _ when isBuying => l10n.paywallBuying,
      final days? => l10n.paywallTry(days),
      null => l10n.paywallSubscribe,
    };
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      liveRegion: isBuying,
      label: offer == null || isBuying
          ? label
          : offer.isYearly
          ? l10n.paywallButtonYearly(label, offer.price)
          : l10n.paywallButtonMonthly(label, offer.price),
      onTap: onPressed,
      excludeSemantics: true,
      child: RegulaButton.primary(label: label, onPressed: onPressed),
    );
  }
}

/// A sentence about the payment.
class PaywallNote extends StatelessWidget {
  const PaywallNote(this.text, {super.key}) : _align = TextAlign.center;

  const PaywallNote.start(this.text, {super.key}) : _align = TextAlign.start;

  final String text;
  final TextAlign _align;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: _align,
    style: RegulaText.note.copyWith(color: context.colors.sub),
  );
}

/// Tells how something went. Read aloud when it appears.
class PaywallNews extends StatelessWidget {
  const PaywallNews(this.text, {this.isError = false, super.key});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: RegulaText.bodySmall.copyWith(
        color: isError ? context.colors.blood : context.colors.ink,
      ),
    ),
  );
}
