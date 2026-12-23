import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/backup_reminder.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/reminder_schedule.dart';

import '../services/notifications/support.dart' show at;

void main() {
  const evening = ClockTime(21, 0);

  group('daily reminders', () {
    for (final (name, now, skip, first, last) in [
      (
        'time to come',
        '2026-12-23T20:59',
        false,
        '2026-12-23T21:00',
        '2027-01-21T21:00',
      ),
      (
        'this very minute',
        '2026-12-23T21:00',
        false,
        '2026-12-24T21:00',
        '2027-01-22T21:00',
      ),
      (
        'time is over',
        '2026-12-23T21:01',
        false,
        '2026-12-24T21:00',
        '2027-01-22T21:00',
      ),
      (
        'today skipped',
        '2026-12-23T08:00',
        true,
        '2026-12-24T21:00',
        '2027-01-22T21:00',
      ),
      (
        'skipped and over',
        '2026-12-23T23:59',
        true,
        '2026-12-24T21:00',
        '2027-01-22T21:00',
      ),
      (
        'end of the year',
        '2026-12-31T22:00',
        false,
        '2027-01-01T21:00',
        '2027-01-30T21:00',
      ),
      (
        'leap year',
        '2028-02-28T22:00',
        false,
        '2028-02-29T21:00',
        '2028-03-29T21:00',
      ),
      (
        'no leap year',
        '2027-02-28T22:00',
        false,
        '2027-03-01T21:00',
        '2027-03-30T21:00',
      ),
    ]) {
      test(name, () {
        final moments = dailyReminders(
          now: at(now),
          time: evening,
          skipToday: skip,
        );
        expect('${moments.first}', first);
        expect('${moments.last}', last);
        expect(moments, hasLength(30));
        for (var i = 1; i < moments.length; i++) {
          expect(moments[i].day.difference(moments[i - 1].day), 1);
          expect(moments[i].time, evening);
        }
      });
    }

    test('stay below the 64 of iOS together with the trial reminder', () {
      expect(reminderDays + 1, lessThanOrEqualTo(64));
    });

    test('a clock change does not move the time or lose a day', () {
      // Both changes of 2027 in New York.
      for (final now in ['2027-03-10T12:00', '2027-11-01T12:00']) {
        final moments = dailyReminders(
          now: at(now),
          time: const ClockTime(2, 30),
          skipToday: false,
        );
        expect({for (final m in moments) m.day}, hasLength(30));
        expect({for (final m in moments) m.time}, {const ClockTime(2, 30)});
      }
    });
  });

  group('today is skipped', () {
    bool skipped(String now, List<String> planned) => isTodaySkipped(
      planned: [for (final moment in planned) at(moment)],
      now: at(now),
      time: evening,
    );

    test('if the time is to come and the plan starts later', () {
      expect(skipped('2026-12-23T10:00', ['2026-12-24T21:00']), isTrue);
    });
    test('but not if today is planned, or was planned long ago', () {
      expect(
        skipped('2026-12-23T10:00', ['2026-12-22T21:00', '2026-12-23T21:00']),
        isFalse,
      );
    });
    test('and an empty plan or a time that is over say nothing', () {
      expect(skipped('2026-12-23T10:00', []), isFalse);
      expect(skipped('2026-12-23T21:00', ['2026-12-24T21:00']), isFalse);
    });
  });

  test('the trial reminder comes two days before the end, or never', () {
    String? reminder(int day, String now) =>
        trialEndReminder(trialEnd: Day(2027, 1, day), now: at(now))?.toString();
    expect(reminder(1, '2026-12-23T10:00'), '2026-12-30T12:00');
    expect(reminder(1, '2026-12-30T11:59'), '2026-12-30T12:00');
    expect(reminder(1, '2026-12-30T12:00'), isNull);
    expect(reminder(1, '2027-02-01T12:00'), isNull);
  });

  group('backup card', () {
    final today = Day(2027, 3, 1);
    Day ago(int days) => today.addDays(-days);

    for (final (backup, first, due) in [
      (29, 400, false),
      (30, 400, true),
      (31, 400, true),
      (0, 400, false),
      // A clock that was set wrong.
      (-5, 400, false),
      (null, 29, false),
      (null, 30, true),
      (null, null, false),
      (30, null, true),
    ]) {
      test('last backup $backup, first record $first days ago', () {
        expect(
          isBackupDue(
            today: today,
            lastBackup: backup == null ? null : ago(backup),
            firstRecord: first == null ? null : ago(first),
          ),
          due,
        );
      });
    }
  });
}
