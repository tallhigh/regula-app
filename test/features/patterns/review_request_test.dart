import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/features/patterns/review_request.dart';

void main() {
  final today = Day(2026, 12, 22);

  bool may({
    bool summary = true,
    bool report = false,
    List<int> daysAgo = const [],
    int? pain,
  }) => mayRequestReview(
    hasOpenedSummary: summary,
    hasSharedReport: report,
    earlierRequests: [for (final days in daysAgo) today.addDays(-days)],
    today: today,
    painToday: pain,
  );

  test('only after the first summary or the first shared report', () {
    expect(may(summary: false), isFalse);
    expect(may(), isTrue);
    expect(may(summary: false, report: true), isTrue);
    expect(may(report: true), isTrue);
  });

  test('not on a day with pain of 4 or 5', () {
    expect(may(pain: 3), isTrue);
    expect(may(pain: 0), isTrue);
    expect(may(pain: 4), isFalse);
    expect(may(pain: 5), isFalse);
  });

  test('three times in a year at most', () {
    expect(may(daysAgo: [1, 100]), isTrue);
    expect(may(daysAgo: [1, 100, 364]), isFalse);
    expect(may(daysAgo: [1, 100, 365]), isTrue);
    expect(may(daysAgo: [0, 1, 2, 3]), isFalse);
  });

  test('a request after today counts, the clock was set back', () {
    expect(may(daysAgo: [-400, 1, 2]), isFalse);
  });
}
