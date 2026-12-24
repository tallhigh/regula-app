import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

void main() {
  late RegulaDatabase database;
  setUp(() => database = RegulaDatabase.withExecutor(NativeDatabase.memory()));
  tearDown(() => database.close());

  final today = Day(2026, 12, 22);

  Future<void> addLabel(Day day, BuiltInLabel label) async =>
      database.saveDayLabel(
        DayLabel(
          day: day,
          labelId: (await database.readLabels())
              .firstWhere((stored) => stored.key == label.name)
              .id,
          severity: label.kind == LabelKind.presence ? null : 1,
        ),
      );

  test('a day counts once, whatever is recorded on it', () async {
    await database.setUpLabels({TrackingTopic.irregularCycle});
    expect(await database.countSymptomDays(today), 0);
    await addLabel(today, BuiltInLabel.cramps);
    await addLabel(today, BuiltInLabel.fatigue);
    await database.saveDayLog(DayLog(day: today, pain: 2));
    expect(await database.countSymptomDays(today), 1);
    await database.saveDayLog(DayLog(day: today.addDays(-1), pain: 0));
    await database.saveDayLog(DayLog(day: today.addDays(-400), mood: 3));
    expect(await database.countSymptomDays(today), 3);
  });

  test('bleeding, sleep, a trigger and later days do not count', () async {
    await database.setUpLabels({TrackingTopic.irregularCycle});
    await database.saveDayLog(
      DayLog(day: today, bleeding: Bleeding.light, sleepMinutes: 400),
    );
    await addLabel(today, BuiltInLabel.alcohol);
    await addLabel(today.addDays(1), BuiltInLabel.cramps);
    await database.saveDayLog(DayLog(day: today.addDays(2), pain: 3));
    expect(await database.countSymptomDays(today), 0);
  });
}
