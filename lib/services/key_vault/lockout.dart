import 'dart:typed_data';

/// [failures]. yanlış denemeden sonraki bekleme.
Duration waitAfter(int failures) => switch (failures) {
  < 5 => Duration.zero,
  5 => const Duration(seconds: 30),
  6 => const Duration(minutes: 1),
  7 => const Duration(minutes: 5),
  _ => const Duration(minutes: 15),
};

/// Yanlış deneme sayacı. Kasada tek sayaç vardır, yuva başına tutulmaz.
///
/// Süre duvar saatiyle değil, cihazın açılışından beri geçen süreyle
/// ([uptime], uyku dahil) ölçülür. Saati değiştirmek bir şey kazandırmaz.
final class Attempts {
  const Attempts({required this.failures, required this.startedAt});

  /// Okunamayan ya da silinmiş sayacın yerine geçer: en uzun bekleme şimdi
  /// başlamış sayılır. Sıfır saymak beklemeyi atlatırdı, hata vermek günlüğü
  /// kalıcı kilitlerdi.
  const Attempts.unreadable(Duration uptime)
    : this(failures: 8, startedAt: uptime);

  /// Biçim tanınmıyorsa `null`.
  static Attempts? tryDecode(Uint8List? bytes) {
    if (bytes == null || bytes.length != _length || bytes[0] != _version) {
      return null;
    }
    final data = ByteData.sublistView(bytes);
    final failures = data.getUint32(1);
    final startedAt = data.getInt64(5);
    if (failures > _maxFailures || startedAt < 0) return null;
    return Attempts(
      failures: failures,
      startedAt: Duration(milliseconds: startedAt),
    );
  }

  /// Bekleme 8'den sonra uzamaz. Sınır, sayının taşıp sıfırlanmasını önler.
  static const _maxFailures = 1000;

  static const none = Attempts(failures: 0, startedAt: Duration.zero);
  static const _version = 1;
  static const _length = 13;

  final int failures;

  /// Son yanlış denemedeki uptime.
  final Duration startedAt;

  Attempts failed(Duration uptime) => Attempts(
    failures: failures < _maxFailures ? failures + 1 : failures,
    startedAt: uptime,
  );

  /// Kalan bekleme.
  ///
  /// Uptime geriye gittiyse cihaz yeniden başlamıştır ve o günden beri en az
  /// [uptime] kadar süre geçmiştir. İki durumda da geçen süre olduğundan
  /// fazla sayılmaz, yani bekleme kısaltılamaz.
  Duration remaining(Duration uptime) {
    final elapsed = uptime < startedAt ? uptime : uptime - startedAt;
    final left = waitAfter(failures) - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  Uint8List encode() {
    final bytes = Uint8List(_length);
    ByteData.sublistView(bytes)
      ..setUint8(0, _version)
      ..setUint32(1, failures)
      ..setInt64(5, startedAt.inMilliseconds);
    return bytes;
  }
}
