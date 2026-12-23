import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/features/labels/label_texts.dart';

/// Renames a custom label. This is free, whatever the number of labels.
Future<CustomLabelResult> renameCustomLabel(
  RegulaDatabase database, {
  required int id,
  required String name,
}) =>
    database.updateCustomLabelName(id, name, reservedNames: builtInLabelNames);
