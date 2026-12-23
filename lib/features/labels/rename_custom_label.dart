import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// Renames a custom label. This is free, whatever the number of labels.
Future<CustomLabelResult> renameCustomLabel(
  RegulaDatabase database, {
  required int id,
  required String name,
  required AppLocalizations l10n,
}) async => isBuiltInLabelName(l10n, name)
    ? const CustomLabelNameTaken()
    : await database.updateCustomLabelName(id, name);
