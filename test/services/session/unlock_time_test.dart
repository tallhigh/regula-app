import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/services/session/session.dart';

import '../../data/month_read_benchmark_test.dart' show fillTenYears, report;
import '../key_vault/support.dart';
import 'support.dart';

/// From the PIN to the first month on the screen, ten years against nothing.
///
/// The PIN derivation is weakened here, see `fastKdf`. It is the same for both
/// diaries. The time on a phone is measured by hand: `docs/device-test.md`.
void main() {
  test('both diaries open equally fast', () async {
    const rounds = 60;
    final phone = TestPhone();
    final app = await phone.launch();
    await fillTenYears(app.diary);
    await app.diary.setUpLabels({TrackingTopic.migraine});
    await app.session.setPin(pin(ownPin));
    await app.session.setOtherPin(pin(otherPin));
    app.session.lock();

    Future<int> unlock(String digits) async {
      final typed = pin(digits);
      final watch = Stopwatch()..start();
      expect(await app.session.unlockWithPin(typed), isA<UnlockDone>());
      await app.diary.readMonth(2026, 12);
      final time = watch.elapsedMicroseconds;
      app.session.lock();
      // The next unlock would wait for the closing.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return time;
    }

    final times = {ownPin: <int>[], otherPin: <int>[]};
    for (var i = 0; i < rounds; i++) {
      // The order changes, so that neither is always the first.
      for (final digits in i.isEven ? [ownPin, otherPin] : [otherPin, ownPin]) {
        times[digits]!.add(await unlock(digits));
      }
    }
    int at(String digits, double share) =>
        (times[digits]!..sort())[(share * (rounds - 1)).round()];
    String line(String digits) =>
        'median ${at(digits, 0.5)} us, 10 % ${at(digits, 0.1)} us, '
        '90 % ${at(digits, 0.9)} us, slowest ${at(digits, 1)} us';
    final sizes = [
      for (final s in [0, 1]) phone.database(s).lengthSync(),
    ]..sort();
    report('ten years (${sizes.last ~/ 1024} KiB): ${line(ownPin)}');
    report('empty (${sizes.first ~/ 1024} KiB): ${line(otherPin)}');

    final gap = (at(ownPin, 0.5) - at(otherPin, 0.5)).abs();
    report('gap of the medians $gap us');
    expect(gap, lessThan(100000));
  });

  test('erasing takes about the same time', () async {
    final times = {ownPin: <int>[], otherPin: <int>[]};
    final phone = TestPhone();
    final app = await phone.launchWithTwoPins();
    for (var i = 0; i < 15; i++) {
      for (final digits in times.keys) {
        await app.unlock(digits);
        final watch = Stopwatch()..start();
        expect(await app.session.eraseData(), isTrue);
        times[digits]!.add(watch.elapsedMicroseconds);
        app.session.lock();
      }
    }
    final [own, other] = [for (final t in times.values) (t..sort())[7]];
    report('erase, medians: first $own us, other $other us');
    expect((own - other).abs(), lessThan(100000));
  });
}
