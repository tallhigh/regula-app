import 'package:drift/drift.dart' hide isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/backup/backup_service.dart';

import 'support.dart';

/// Ways in which merging two phones once lost a record without a word.
void main() {
  late BackupService service;
  final day = Day(2026, 5, 1);

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    service = await fastService();
  });

  Future<void> merge(RegulaDatabase from, RegulaDatabase into) async {
    final file = await service.create(from, password());
    final opened = await service.open(file, password());
    await service.restore(into, opened, RestoreMode.merge);
  }

  Future<void> setTimes(RegulaDatabase diary, int time) =>
      diary.customStatement('UPDATE day_edits SET edited_at = $time');

  test('a period made longer does not hide a newer note', () async {
    for (final sameLog in [false, true]) {
      final phone = await newDiary();
      await phone.addPeriod(day, day.addDays(3));
      if (sameLog) await phone.saveDayLog(DayLog(day: day, pain: 1));
      await setTimes(phone, 1000);
      final other = await newDiary();
      await merge(phone, other);
      await other.saveDayLog(DayLog(day: day, pain: 5, note: 'yeni not'));
      await other.customStatement(
        'UPDATE day_edits SET edited_at = 2000 WHERE "day" = ?',
        [day.iso],
      );

      final period = (await phone.readPeriods()).single;
      await phone.editPeriod(period.id, day, day.addDays(4));
      await merge(other, phone);

      final content = await phone.readContent();
      expect(content.dayLogs.single.note, 'yeni not');
      expect(content.dayLogs.single.pain, 5);
      expect(content.periods.single.end, day.addDays(4));
      expect(content.editedAt[day], 2000);
    }
  });

  test('the period from the welcome does not hide the backup', () async {
    final old = await newDiary();
    await old.saveDayLog(
      DayLog(
        day: day,
        bleeding: Bleeding.heavy,
        pain: 4,
        mood: 2,
        note: noteOfTheDay,
      ),
    );
    await setTimes(old, 1000);

    final phone = RegulaDatabase.withExecutor(memoryExecutor());
    addTearDown(phone.close);
    await phone.openToWelcome();
    await phone.chooseWelcomeTopics({TrackingTopic.pcos});
    await phone.saveWelcomePeriod(day, showPredictions: true);
    await phone.closeToWelcome();
    await merge(old, phone);

    final content = await phone.readContent();
    expect(content.dayLogs.single.note, noteOfTheDay);
    expect(content.dayLogs.single.bleeding, Bleeding.heavy);
    expect(content.dayLogs.single.pain, 4);
    expect(content.periodDays, hasLength(1));
    expect(content.periods, hasLength(1));
  });

  test('a deleted custom label comes back with an old backup', () async {
    final phone = await newDiary();
    final result = await phone.insertCustomLabel(
      'yoga',
      LabelKind.presence,
      maxCustom: null,
      reservedNames: const [],
    );
    final id = (result as CustomLabelSaved).label.id;
    await phone.saveDayLog(DayLog(day: day, pain: 1));
    await phone.saveDayLabel(DayLabel(day: day, labelId: id));
    final before = await dump(phone);
    final file = await service.create(phone, password());
    await phone.deleteCustomLabel(id, recordedDays: 1);
    await service.restore(
      phone,
      await service.open(file, password()),
      RestoreMode.merge,
    );
    final after = await dump(phone);
    expect(after['day_labels'], before['day_labels']);
    expect(after['day_edits'], before['day_edits']);
  });
}
