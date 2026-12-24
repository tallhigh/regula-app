import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/label_form.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/ui/components/option_grid.dart';
import 'package:regula/ui/components/question_sheet.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Adding a custom label is the only thing about labels that depends on the
/// plan, and this is the only file about labels that knows the plan.

/// Adds a custom label if the plan has room for it.
///
/// The plan matters only here. Labels above the limit can be read, renamed,
/// opened, closed and recorded without asking for it. Closed labels count.
Future<CustomLabelResult> addCustomLabel(
  RegulaDatabase database, {
  required String name,
  required LabelKind kind,
  required Entitlement entitlement,
}) => database.insertCustomLabel(
  name,
  kind,
  maxCustom: paidFeaturesOf(entitlement).customLabelLimit,
  reservedNames: builtInLabelNames,
);

/// Asks for a new label and adds it. [existing] is the number of custom labels
/// in the open diary. Null if the user leaves.
Future<CustomLabelResult?> askNewLabel(
  BuildContext context,
  WidgetRef ref,
  RegulaDatabase diary, {
  required int existing,
}) async {
  if (!canAddCustomLabel(ref.read(entitlementProvider), existing: existing)) {
    return const CustomLabelLimitReached();
  }
  final outcome = await showLabelForm(
    context,
    label: null,
    save: (name, kind) => addCustomLabel(
      diary,
      name: name,
      kind: kind,
      entitlement: ref.read(entitlementProvider),
    ),
  );
  return outcome is LabelFormSaved ? outcome.result : null;
}

/// Says that there is no room. True if the user wants to see the plans.
Future<bool> askToRemoveLimit(BuildContext context, WidgetRef ref) async {
  final limit = paidFeaturesOf(ref.read(entitlementProvider)).customLabelLimit;
  if (limit == null) return false;
  final l10n = AppLocalizations.of(context);
  final remove = await askQuestion(
    context,
    title: l10n.labelsFullTitle,
    body: l10n.labelsFullBody(limit),
    answers: [(l10n.labelsRemoveLimit, true)],
  );
  return remove ?? false;
}

/// How much room the plan has for new labels. Empty without a limit.
class LabelRoom extends ConsumerWidget {
  const LabelRoom({
    required this.existing,
    required this.onRemoveLimit,
    super.key,
  });

  /// The number of custom labels in the open diary.
  final int existing;

  final VoidCallback onRemoveLimit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final limit = paidFeaturesOf(ref.watch(entitlementProvider))
        .customLabelLimit;
    if (limit == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final text = Text(
      existing > limit
          ? l10n.labelsPlanOver(limit)
          : l10n.labelsPlanRoom(existing, limit),
      style: RegulaText.note.copyWith(color: context.colors.sub),
    );
    final link = RegulaButton.link(
      label: l10n.labelsRemoveLimit,
      onPressed: onRemoveLimit,
    );
    final linkWidth = lineWidth(
      context,
      l10n.labelsRemoveLimit,
      RegulaText.bodySmall.copyWith(fontWeight: FontWeight.w600),
    );
    return LayoutBuilder(
      // Beside a wide link the text would have one word in a line.
      builder: (context, constraints) => linkWidth > constraints.maxWidth / 2
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [text, link],
            )
          : Row(
              spacing: RegulaSpace.x12,
              children: [
                Expanded(child: text),
                link,
              ],
            ),
    );
  }
}
