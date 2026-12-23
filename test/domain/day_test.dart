import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';

void main() {
  test('stores and reads YYYY-MM-DD', () {
    expect(Day(2026, 3, 9).iso, '2026-03-09');
    expect(Day.parse('2026-03-09'), Day(2026, 3, 9));
  });

  test('rejects dates that do not exist, without echoing the value', () {
    for (final bad in ['2026-02-29', '2026-13-01', '2026-3-9', '', 'x']) {
      expect(
        () => Day.parse(bad),
        throwsA(
          isA<FormatException>().having((e) => e.source, 'source', isNull),
        ),
      );
    }
    expect(() => Day(2026, 2, 29), throwsArgumentError);
  });

  test('leap years', () {
    expect(Day(2028, 2, 28).addDays(1), Day(2028, 2, 29));
    expect(Day(2028, 2, 28).addDays(2), Day(2028, 3, 1));
    expect(Day(2026, 2, 28).addDays(1), Day(2026, 3, 1));
    expect(Day(2100, 2, 28).addDays(1), Day(2100, 3, 1));
  });

  test('year change', () {
    expect(Day(2026, 12, 31).addDays(1), Day(2027, 1, 1));
    expect(Day(2027, 1, 1).difference(Day(2026, 12, 31)), 1);
  });

  test('daylight saving changes do not lose or repeat a day', () {
    // Nights of the clock change in the EU, the US and (until 2016) Turkey.
    for (final day in [
      Day(2026, 3, 28),
      Day(2026, 3, 29),
      Day(2026, 10, 24),
      Day(2026, 10, 25),
      Day(2026, 3, 8),
      Day(2026, 11, 1),
      Day(2016, 3, 27),
    ]) {
      expect(day.addDays(1).difference(day), 1);
      expect(day.addDays(1).addDays(-1), day);
    }
    expect(Day(2026, 3, 30).difference(Day(2026, 3, 28)), 2);
  });

  test('takes the calendar date of a local time as it is', () {
    expect(Day.fromDateTime(DateTime(2026, 3, 29, 23, 59)), Day(2026, 3, 29));
    expect(Day.fromDateTime(DateTime(2026, 3, 29)), Day(2026, 3, 29));
  });

  test('orders by date', () {
    expect(Day(2026, 12, 31).compareTo(Day(2027, 1, 1)), isNegative);
    expect(Day(2026, 1, 2) >= Day(2026, 1, 2), isTrue);
  });
}
