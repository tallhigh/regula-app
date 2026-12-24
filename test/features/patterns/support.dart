import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/patterns/found_patterns.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';

import '../../services/purchases/fake_store.dart';
import '../calendar/support.dart';

export '../calendar/support.dart';

/// Never asks a store.
class FixedEntitlement extends EntitlementNotifier {
  FixedEntitlement(this.value);

  final Entitlement value;

  @override
  Entitlement build() => value;
}

/// Sleep and pain, as in the design. Only tests have it.
const sleepAndPain = FoundPattern(
  number: 0,
  first: PatternTopic.sleep,
  second: PatternTopic.pain,
  days: 44,
);

/// The app with an open diary on the Patterns tab.
Future<TodayApp> pumpPatterns(
  WidgetTester tester, {
  Day? day,
  Future<void> Function(TestDiary diary)? prepare,
  FindPatterns? find,
  Entitlement entitlement = Entitlement.free,
}) async {
  final app = await pumpToday(
    tester,
    day: day,
    prepare: prepare,
    overrides: [
      if (find != null) findPatternsProvider.overrideWithValue(find),
      // The screen about the plans asks a store.
      storeGatewayProvider.overrideWithValue(FakeStore()),
      entitlementStoreProvider.overrideWithValue(MemoryEntitlementStore()),
      entitlementProvider.overrideWith(() => FixedEntitlement(entitlement)),
    ],
  );
  await openTab(tester, 2);
  return app;
}

FindPatterns finds(List<FoundPattern> found) =>
    (diary, today) async => found;

/// Completed cycles with these [lengths], the oldest first. The last period
/// starts on [last].
Future<void> addCycles(
  RegulaDatabase diary,
  List<int> lengths, {
  Day? last,
}) async {
  await diary.setUpLabels({TrackingTopic.irregularCycle});
  final starts = [last ?? Day(2026, 12, 10)];
  for (final length in lengths.reversed) {
    starts.insert(0, starts.first.addDays(-length));
  }
  for (final start in starts) {
    await addPeriodOn(diary, start);
  }
}

Future<void> addSymptom(
  RegulaDatabase diary,
  Day day,
  BuiltInLabel label, {
  int? severity = 2,
}) async {
  final stored = (await diary.readLabels()).firstWhere(
    (stored) => stored.key == label.name,
  );
  await diary.saveDayLabel(
    DayLabel(day: day, labelId: stored.id, severity: severity),
  );
}

/// The diary of `Patterns.png`.
Future<void> addPatternsDesign(RegulaDatabase diary) async {
  await addExample(diary);
  for (final (start, days) in [
    (Day(2026, 10, 17), {27: 1, 33: 2}),
    (Day(2026, 9, 11), {31: 3}),
    (Day(2026, 7, 26), {29: 1, 41: 2, 44: 3}),
    (Day(2026, 6, 27), {24: 3}),
    (Day(2026, 5, 17), {20: 1, 33: 2, 38: 3}),
    (Day(2026, 4, 13), {25: 1, 30: 3}),
  ]) {
    for (final MapEntry(key: day, value: severity) in days.entries) {
      await addSymptom(
        diary,
        start.addDays(day - 1),
        BuiltInLabel.cramps,
        severity: severity,
      );
    }
  }
  for (var day = 1; day <= 22; day++) {
    await diary.saveDayLog(
      DayLog(day: Day(2026, 12, day), bleeding: Bleeding.none, mood: 3),
    );
  }
  for (final (label, count) in [
    (BuiltInLabel.cramps, 7),
    (BuiltInLabel.fatigue, 9),
    (BuiltInLabel.headache, 3),
  ]) {
    for (var day = 1; day <= count; day++) {
      await addSymptom(diary, Day(2026, 12, day), label);
    }
  }
}

/// The diary of `Patterns-Empty.png`: the first cycle and five days.
Future<void> addFirstCycle(RegulaDatabase diary) async {
  await addExample(diary, last: 1);
  for (var day = 1; day <= 5; day++) {
    await addSymptom(diary, Day(2026, 12, day), BuiltInLabel.cramps);
  }
}
