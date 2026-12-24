import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/features/calendar/calendar_data.dart';
import 'package:regula/features/calendar/calendar_texts.dart';

import '../today/support.dart';

void main() {
  test('in 2000 days no day of a past range is called expected', () async {
    final format = RegionalFormat(language: const Locale('tr'), region: 'TR');
    final diary = TestDiary();
    addTearDown(diary.close);
    await addExample(diary);
    final first = Day(2026, 11, 24);
    var spoken = 0;
    var past = 0;
    for (var i = 0; i < 2000; i++) {
      final today = first.addDays(i);
      final range = (await readOverview(diary, today)).expected!;
      for (final day in [
        range.start.addDays(-1),
        ...range.days,
        range.end.addDays(1),
      ]) {
        final text = spokenDay(
          tr,
          format,
          day,
          CalendarDay.empty,
          today: today,
          expected: range,
        );
        final isSpoken = text.contains(tr.calendarDayExpected);
        expect(
          isSpoken,
          range.contains(day) && today <= range.end,
          reason: '${today.iso} ${day.iso}',
        );
        isSpoken ? spoken++ : past++;
      }
    }
    expect(spoken, greaterThan(0));
    expect(past, greaterThan(0));
  });
}
