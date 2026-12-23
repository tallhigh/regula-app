import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

const quickLabelCount = 3;

/// The days whose records decide the quick labels: 30 with [today].
DayRange quickLabelDays(Day today) => DayRange(today.addDays(-29), today);

/// The labels for one tap on the Today screen.
///
/// [labels] are all labels in screen order. [uses] has the number of days in
/// [quickLabelDays] on which a label was recorded, by label id.
///
/// 1. Open labels that were used, the most used first. A tie keeps the screen
///    order.
/// 2. Then the open defaults of [topics], see [labelsOpenAtStart].
/// 3. Then other open labels in screen order.
///
/// The result is shorter only if fewer labels are open.
List<Label> quickLabels({
  required List<Label> labels,
  required Map<int, int> uses,
  required Set<TrackingTopic> topics,
}) {
  final open = [
    for (final label in labels)
      // A built-in label without a known key has no name to show.
      if (label.enabled &&
          (label.key == null || BuiltInLabel.byKey(label.key) != null))
        label,
  ];
  int usesOf(Label label) => uses[label.id] ?? 0;
  // List.sort does not promise to keep the order of equal elements.
  final used = open.indexed.where((e) => usesOf(e.$2) > 0).toList()
    ..sort((a, b) {
      final byUses = usesOf(b.$2).compareTo(usesOf(a.$2));
      return byUses != 0 ? byUses : a.$1.compareTo(b.$1);
    });
  final byKey = {for (final label in open) ?label.key: label};
  return {
    for (final (_, label) in used) label,
    for (final label in labelsOpenAtStart(topics)) ?byKey[label.name],
    ...open,
  }.take(quickLabelCount).toList();
}
