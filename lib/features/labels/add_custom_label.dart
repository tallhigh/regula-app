import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// Adds a custom label if the plan has room for it.
///
/// The plan matters only here. Labels above the limit can be read, renamed,
/// opened, closed and recorded without asking for it. Closed labels count.
Future<CustomLabelResult> addCustomLabel(
  RegulaDatabase database, {
  required String name,
  required LabelKind kind,
  required Entitlement entitlement,
  required AppLocalizations l10n,
}) async {
  final labels = await database.readLabels();
  final existing = labels.where((label) => label.customName != null).length;
  if (!canAddCustomLabel(entitlement, existing: existing)) {
    return const CustomLabelLimitReached();
  }
  if (isBuiltInLabelName(l10n, name)) return const CustomLabelNameTaken();
  return database.insertCustomLabel(name, kind);
}
