import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/entitlement.dart';

void main() {
  group('paid features', () {
    test('free: three custom labels and nothing else', () {
      final features = paidFeaturesOf(Entitlement.free);
      expect(features.customLabelLimit, 3);
      expect(features.extraThemes, isFalse);
      expect(features.cycleInfoInWidget, isFalse);
      expect(features.patternDetails, isFalse);
      expect(features.doctorReport, isFalse);
    });

    test('plus: unlimited labels, themes and the widget', () {
      final features = paidFeaturesOf(Entitlement.plus);
      expect(features.customLabelLimit, isNull);
      expect(features.extraThemes, isTrue);
      expect(features.cycleInfoInWidget, isTrue);
      expect(features.patternDetails, isFalse);
      expect(features.doctorReport, isFalse);
    });

    test('pro: everything in plus, pattern details and the report', () {
      final features = paidFeaturesOf(Entitlement.pro);
      expect(features.customLabelLimit, isNull);
      expect(features.extraThemes, isTrue);
      expect(features.cycleInfoInWidget, isTrue);
      expect(features.patternDetails, isTrue);
      expect(features.doctorReport, isTrue);
    });
  });

  group('custom labels', () {
    test('free allows the third label but not the fourth', () {
      expect(canAddCustomLabel(Entitlement.free, existing: 0), isTrue);
      expect(canAddCustomLabel(Entitlement.free, existing: 2), isTrue);
      expect(canAddCustomLabel(Entitlement.free, existing: 3), isFalse);
    });

    test('labels above the limit after a drop only block new ones', () {
      expect(canAddCustomLabel(Entitlement.free, existing: 12), isFalse);
    });

    test('plus and pro have no limit', () {
      expect(canAddCustomLabel(Entitlement.plus, existing: 500), isTrue);
      expect(canAddCustomLabel(Entitlement.pro, existing: 500), isTrue);
    });
  });

  test('the highest of several entitlements counts', () {
    expect(highestEntitlement([]), Entitlement.free);
    expect(
      highestEntitlement([Entitlement.pro, Entitlement.plus]),
      Entitlement.pro,
    );
    expect(
      highestEntitlement([Entitlement.free, Entitlement.plus]),
      Entitlement.plus,
    );
  });

  group('last known entitlement', () {
    final confirmed = DateTime.utc(2026, 1, 10, 12);

    LastKnownEntitlement known(Entitlement entitlement, {DateTime? until}) =>
        LastKnownEntitlement(
          entitlement: entitlement,
          paidUntil: until,
          confirmedAt: confirmed,
        );

    test('a paid year stays valid offline until 30 days after its end', () {
      final last = known(Entitlement.pro, until: DateTime.utc(2027, 1, 10));
      expect(last.at(DateTime.utc(2026, 11)), Entitlement.pro);
      expect(last.at(DateTime.utc(2027, 2, 8, 23, 59)), Entitlement.pro);
      expect(last.at(DateTime.utc(2027, 2, 9)), Entitlement.free);
    });

    test('without an end date it counts from the last answer', () {
      final last = known(Entitlement.plus);
      expect(last.at(DateTime.utc(2026, 2, 9, 11, 59)), Entitlement.plus);
      expect(last.at(DateTime.utc(2026, 2, 9, 12)), Entitlement.free);
    });

    test('in a grace period it counts from the last answer', () {
      final last = known(Entitlement.plus, until: DateTime.utc(2026, 1, 5));
      expect(last.at(DateTime.utc(2026, 2, 9, 11, 59)), Entitlement.plus);
      expect(last.at(DateTime.utc(2026, 2, 9, 12)), Entitlement.free);
    });

    test('a leap day and a local time zone do not shift the limit', () {
      final last = known(Entitlement.pro, until: DateTime.utc(2028, 2, 29));
      final limit = DateTime.utc(2028, 3, 30);
      expect(
        last.at(limit.subtract(const Duration(seconds: 1)).toLocal()),
        Entitlement.pro,
      );
      expect(last.at(limit.toLocal()), Entitlement.free);
    });

    test('a phone clock behind the last answer takes nothing away', () {
      final last = known(Entitlement.plus);
      expect(last.at(DateTime.utc(2025)), Entitlement.plus);
    });

    test('free stays free', () {
      expect(known(Entitlement.free).at(confirmed), Entitlement.free);
    });
  });
}
