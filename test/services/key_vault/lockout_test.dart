import 'package:flutter_test/flutter_test.dart';
import 'package:regula/services/key_vault/lockout.dart';

void main() {
  Attempts after(int failures, Duration uptime) =>
      Attempts(failures: failures, startedAt: uptime);

  test('bekleme çizelgesi 5. yanlıştan sonra başlar, 15 dakikada kalır', () {
    expect(
      [for (var i = 0; i <= 9; i++) waitAfter(i).inSeconds],
      [
        0, 0, 0, 0, 0, 30, 60, 300, 900, 900, //
      ],
    );
  });

  test('bekleme uptime ile azalır ve biter', () {
    final attempts = after(5, const Duration(hours: 1));
    expect(
      attempts.remaining(const Duration(hours: 1, seconds: 10)),
      const Duration(seconds: 20),
    );
    expect(
      attempts.remaining(const Duration(hours: 1, seconds: 30)),
      Duration.zero,
    );
  });

  test('yeniden başlatma beklemeyi kısaltmaz', () {
    final attempts = after(8, const Duration(hours: 10));
    expect(attempts.remaining(Duration.zero), const Duration(minutes: 15));
    expect(
      attempts.remaining(const Duration(minutes: 5)),
      const Duration(minutes: 10),
    );
    expect(attempts.remaining(const Duration(minutes: 15)), Duration.zero);
  });

  test('kayıt aynen geri okunur ve boyu hep aynıdır', () {
    final attempts = after(7, const Duration(days: 400));
    final copy = Attempts.decode(attempts.encode());
    expect(copy.failures, 7);
    expect(copy.startedAt, const Duration(days: 400));
    expect(attempts.encode(), hasLength(Attempts.none.encode().length));
  });
}
