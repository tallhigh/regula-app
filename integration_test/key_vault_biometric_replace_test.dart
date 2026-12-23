import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:regula/services/key_vault/secure_store.dart';

import '../test/services/key_vault/support.dart';

/// Biyometri kaydını yenileme. Kayıtlı parmak veya yüz ister. Android'de her
/// kurmada, iOS'ta yalnızca okurken pencere açılır. `İSTE:` satırı ne
/// yapılacağını yazar. Cihazdaki biyometri kaydını siler.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const store = PlatformSecureStore();
  final android = defaultTargetPlatform == TargetPlatform.android;

  Future<BiometricOutcome> write(int fill, String ask) {
    if (android) debugPrint('İSTE: $ask');
    return store.writeBiometric(
      Uint8List(65)..fillRange(0, 65, fill),
      promptText,
    );
  }

  Future<Set<int>> read() async {
    debugPrint('İSTE: dokun');
    final result = await store.readBiometric(promptText);
    expect(result.outcome, BiometricOutcome.done);
    return result.bytes!.toSet();
  }

  test(
    'biyometri kaydı yenilenir, vazgeçince eskisi kalır',
    timeout: const Timeout(Duration(minutes: 5)),
    () async {
      await store.deleteBiometric();
      addTearDown(store.deleteBiometric);
      expect(await store.biometricState(), BiometricState.available);

      expect(await write(1, 'dokun'), BiometricOutcome.done);
      expect(await read(), {1});
      // İki kez: ikinci yenileme ilk kaydın yerini yeniden kullanır.
      for (final fill in [2, 3]) {
        expect(await write(fill, 'dokun'), BiometricOutcome.done);
        expect(await read(), {fill});
      }

      if (android) {
        expect(await write(4, 'vazgeç'), BiometricOutcome.cancelled);
        expect(await store.biometricState(), BiometricState.enabled);
        expect(await read(), {3});

        // Kasa sırası pencereyi bekler. Yanıtsız kalmamalı.
        for (final ask in ['bekle', 'ana ekrana git']) {
          final watch = Stopwatch()..start();
          final outcome = await write(5, ask);
          debugPrint(
            'Yanıtsız pencere, $ask: ${outcome.name}, '
            '${watch.elapsed.inSeconds} sn',
          );
          expect(outcome, isNot(BiometricOutcome.done));
          expect(watch.elapsed, lessThan(const Duration(seconds: 65)));
          expect(await store.biometricState(), BiometricState.enabled);
          if (ask == 'bekle') expect(await read(), {3});
        }
      }

      await store.deleteBiometric();
      expect(await store.biometricState(), BiometricState.available);
      expect(
        (await store.readBiometric(promptText)).outcome,
        BiometricOutcome.invalidated,
      );
    },
  );
}
