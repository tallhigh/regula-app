import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';

/// The time of the last change of a day decides which record a merge keeps.
void main() {
  late RegulaDatabase database;
  final day = Day(2028, 2, 29);

  setUp(() async {
    database = RegulaDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(database.close);
    await database.setUpLabels({});
  });

  Future<Map<Day, int>> edits() async =>
      (await database.readContent()).editedAt;

  /// Makes every stored time old, so that the next change shows.
  Future<void> age() =>
      database.customStatement('UPDATE day_edits SET edited_at = 1000');

  Future<void> expectChanged(Set<Day> days) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final stored = await edits();
    expect({
      for (final MapEntry(:key, :value) in stored.entries)
        if (value != 1000) key,
    }, days);
    for (final changed in days) {
      expect(stored[changed], closeTo(now, 5));
    }
    await age();
  }

  Future<int> custom() async {
    final result = await database.insertCustomLabel(
      'a',
      LabelKind.presence,
      maxCustom: null,
      reservedNames: const [],
    );
    return (result as CustomLabelSaved).label.id;
  }

  test('every kind of record keeps the time of its day', () async {
    expect(await edits(), isEmpty);
    await database.saveDayLog(DayLog(day: day, pain: 0));
    await database.saveDayLog(DayLog(day: day.addDays(9), pain: 0));
    await expectChanged({day, day.addDays(9)});

    await database.saveDayLog(DayLog(day: day, pain: 1));
    await expectChanged({day});

    final label = await custom();
    await database.saveDayLabel(DayLabel(day: day, labelId: label));
    await expectChanged({day});
    await database.saveDayLabel(DayLabel(day: day, labelId: label));
    await expectChanged({day});
    await database.removeDayLabel(day, label);
    await expectChanged({day});

    await database.addPeriod(day.addDays(20), day.addDays(21));
    await expectChanged({day.addDays(20), day.addDays(21)});

    final medication = await database
        .into(database.medications)
        .insert(
          MedicationsCompanion.insert(
            name: 'm',
            kind: MedicationKind.supplement,
          ),
        );
    final log = await database
        .into(database.medicationLogs)
        .insert(
          MedicationLogsCompanion.insert(day: day, medicationId: medication),
        );
    await expectChanged({day});
    // Moving a log changes both days.
    await (database.update(database.medicationLogs)
          ..where((t) => t.id.equals(log)))
        .write(MedicationLogsCompanion(day: Value(day.addDays(9))));
    await expectChanged({day, day.addDays(9)});
  });

  test('a day without a record leaves no trace', () async {
    final label = await custom();
    await database.saveDayLog(DayLog(day: day, pain: 0));
    await database.saveDayLabel(DayLabel(day: day, labelId: label));
    await database.saveDayLog(DayLog(day: day));
    expect((await edits()).keys, [day]);
    await database.deleteCustomLabel(label, recordedDays: 1);
    expect(await edits(), isEmpty);

    final added = await database.addPeriod(day, day.addDays(3));
    expect(await edits(), hasLength(4));
    await database.deletePeriod((added as PeriodsSaved).periods.single.id);
    expect(await edits(), isEmpty);
  });
}
