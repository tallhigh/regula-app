import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

void main() {
  final day = Day(2026, 12, 23);

  test('a day is not marked as "not a period" by default', () {
    expect(DayLog(day: day, bleeding: Bleeding.light).notPeriod, isFalse);
  });

  test('the mark needs bleeding, any level will do', () {
    for (final level in [null, ...Bleeding.values]) {
      expect(
        DayLog(day: day, bleeding: level, notPeriod: true).notPeriod,
        level != null && level != Bleeding.none,
        reason: '${level?.name}',
      );
    }
  });

  test('"no symptoms" is a record of its own and never false', () {
    expect(DayLog(day: day).noSymptoms, isNull);
    expect(DayLog(day: day, noSymptoms: false).noSymptoms, isNull);
    expect(DayLog(day: day, noSymptoms: false).isEmpty, isTrue);
    expect(DayLog(day: day, noSymptoms: true).isEmpty, isFalse);
  });

  group('copyWith', () {
    final log = DayLog(
      day: day,
      bleeding: Bleeding.medium,
      notPeriod: true,
      pain: 1,
      mood: 2,
      sleepMinutes: 3,
      noSymptoms: true,
      note: 'n',
    );
    List<Object?> values(DayLog log) => [
      log.day,
      log.bleeding,
      log.notPeriod,
      log.pain,
      log.mood,
      log.sleepMinutes,
      log.noSymptoms,
      log.note,
    ];

    test('without values changes nothing', () {
      expect(values(log.copyWith()), values(log));
    });

    test('changes one value and keeps the mark', () {
      final other = log.copyWith(pain: () => 5);
      expect(values(other), [day, Bleeding.medium, true, 5, 2, 3, true, 'n']);
      final heavier = log.copyWith(bleeding: () => Bleeding.heavy);
      expect(heavier.notPeriod, isTrue);
      expect(log.copyWith(notPeriod: false).notPeriod, isFalse);
    });

    test('can make every value "not recorded"', () {
      final empty = log.copyWith(
        bleeding: () => null,
        pain: () => null,
        mood: () => null,
        sleepMinutes: () => null,
        noSymptoms: () => null,
        note: () => null,
      );
      expect(values(empty), [day, null, false, null, null, null, null, null]);
      expect(empty.isEmpty, isTrue);
    });

    test('zero is not "not recorded"', () {
      expect(log.copyWith(pain: () => 0).pain, 0);
    });
  });
}
