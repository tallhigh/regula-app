import 'dart:typed_data';

import 'package:regula/services/key_vault/vault_failure.dart';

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

  factory Attempts.decode(Uint8List bytes) {
    if (bytes.length != _length || bytes[0] != _version) {
      throw VaultFailure.damaged;
    }
    final data = ByteData.sublistView(bytes);
    return Attempts(
      failures: data.getUint32(1),
      startedAt: Duration(milliseconds: data.getUint64(5)),
    );
  }

  static const none = Attempts(failures: 0, startedAt: Duration.zero);
  static const _version = 1;
  static const _length = 13;

  final int failures;

  /// Son yanlış denemedeki uptime.
  final Duration startedAt;

  Attempts failed(Duration uptime) =>
      Attempts(failures: failures + 1, startedAt: uptime);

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
      ..setUint64(5, startedAt.inMilliseconds);
    return bytes;
  }
}
