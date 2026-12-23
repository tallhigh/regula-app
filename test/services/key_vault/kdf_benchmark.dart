import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';

import 'support.dart';

/// Adı `_test.dart` ile bitmez, olağan `flutter test` koşusuna girmez. Bu
/// makinede elle: `fvm flutter test test/services/key_vault/kdf_benchmark.dart`.
void main() {
  test('Argon2id süresi', () async => (await measureKdf()).forEach(debugPrint));
}

/// Kilit açma iki türetmeyi birlikte yapar, ölçülen de budur. Ortanca süre.
Future<List<String>> measureKdf() async {
  final crypto = await VaultCrypto.load();
  final lines = <String>[];
  for (final kdf in const [
    KdfParams(passes: 2, memoryKiB: 19 * 1024),
    KdfParams(passes: 1, memoryKiB: 46 * 1024),
    KdfParams(passes: 2, memoryKiB: 64 * 1024),
    KdfParams.standard,
    KdfParams(passes: 4, memoryKiB: 64 * 1024),
  ]) {
    final salt = crypto.randomBytes(VaultCrypto.saltLength);
    Future<void> derive() async {
      final secret = crypto.takeSecret(pin('123456'));
      (await crypto.stretch(secret, kdf, salt)).dispose();
      secret.dispose();
    }

    Future<int> median(Future<void> Function() action) async {
      final times = <int>[];
      for (var i = 0; i < 5; i++) {
        final watch = Stopwatch()..start();
        await action();
        times.add(watch.elapsedMilliseconds);
      }
      return (times..sort())[2];
    }

    final one = await median(derive);
    final two = await median(() => Future.wait([derive(), derive()]));
    lines.add(
      'Argon2id ${kdf.memoryKiB ~/ 1024} MiB, ${kdf.passes} tur: '
      'tek $one ms, ikisi birlikte $two ms',
    );
  }
  return lines;
}
