import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/features/patterns/found_patterns.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Says which pattern was found, also without the Pro plan. Only the details
/// behind it are paid. This is the only part of the screen that asks what the
/// user has paid for.
class FoundPatternCard extends ConsumerWidget {
  const FoundPatternCard({
    required this.pattern,
    required this.others,
    required this.onOpen,
    super.key,
  });

  final FoundPattern pattern;

  /// How many more were found.
  final int others;

  /// Gets the path to open.
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final first = _subjectText(l10n, pattern.first);
    final second = _subjectText(l10n, pattern.second);
    // A built-in label this app version does not know has no name.
    if (first == null || second == null) return const SizedBox.shrink();

    final isOpen = paidFeaturesOf(ref.watch(entitlementProvider))
        .patternDetails;
    final body = RegulaText.bodySmall.copyWith(color: colors.onBtn);
    return Semantics(
      container: true,
      button: true,
      child: Material(
        color: colors.btn,
        borderRadius: BorderRadius.circular(RegulaRadius.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onOpen(
            isOpen ? AppRoute.patternOf(pattern.number) : AppRoute.paywall.path,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: RegulaSpace.card,
              vertical: RegulaSpace.x16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Row(
                  spacing: RegulaSpace.x12,
                  children: [
                    Expanded(
                      child: Text(
                        l10n.patternsFound(first, second),
                        style: RegulaText.section.copyWith(color: colors.onBtn),
                      ),
                    ),
                    if (!isOpen)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.onBtn,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: RegulaSpace.x8,
                            vertical: 2,
                          ),
                          child: Text(
                            l10n.patternsPro,
                            style: RegulaText.note.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.btn,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Text(
                  isOpen
                      ? l10n.patternsFoundOpen(pattern.days)
                      : l10n.patternsFoundPaid(pattern.days),
                  style: body,
                ),
                if (others > 0)
                  Text(l10n.patternsFoundMore(others), style: body),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String? _subjectText(AppLocalizations l10n, PatternSubject subject) =>
    switch (subject) {
      PatternTopic.sleep => l10n.patternsSleep,
      PatternTopic.cycleDay => l10n.patternsCycleDay,
      PatternTopic.pain => l10n.patternsPain,
      PatternTopic.mood => l10n.patternsMood,
      PatternLabelSubject(:final label) => labelText(l10n, label),
      PatternMedicationSubject(:final name) => name,
    };
