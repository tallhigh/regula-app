import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/lockout.dart';
import 'package:regula/services/key_vault/secure_store.dart';

import '../test/services/key_vault/support.dart';

/// Süreç, cihaz ve kurulum değişimini dener. Peş peşe çalıştırılır, hangi
/// adımda olduğunu depodan anlar ve yazar:
///
/// 1. Kasa yok: kurar, PIN koyar, 5 yanlış deneme yapar, öyle bırakır.
/// 2. Kasa ve işaret var: sayacı yazar, bekleme sürüyor mu ya da PIN açıyor mu
///    bakar. 1. adımdan hemen sonra sayaç 5'tir, PIN açınca 0 olur.
/// 3. Kasa var, işaret yok (iOS'ta silip yeniden kurma): eski kasa silinir.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const store = PlatformSecureStore();
  const digits = '739154826013';

  test('yeniden başlatma ve yeniden kurulum', () async {
    final old = await store.read(StoreItem.vault);
    final marked = await store.hasInstallMarker();
    final vault = await KeyVault.open();

    if (old == null) {
      debugPrint('ADIM 1: kasa yok, kuruluyor');
      await vault.prepare(appDataExists: false);
      await vault.setPin((await vault.openWithoutPin())!, pin(digits));
      for (var i = 0; i < 5; i++) {
        await vault.unlockWithPin(pin('000000'));
      }
      expect(await vault.remainingWait(), greaterThan(Duration.zero));
    } else if (marked) {
      debugPrint('ADIM 2: kasa duruyor');
      final attempts = Attempts.tryDecode(await store.read(StoreItem.attempts));
      debugPrint('Sayaç: ${attempts!.failures}');
      final state = await vault.prepare(appDataExists: false);
      expect(state, (created: false, pinRequired: true));
      final wait = await vault.remainingWait();
      debugPrint('Kalan bekleme: ${wait.inSeconds} sn');
      final result = await vault.unlockWithPin(pin(digits));
      expect(result, wait > Duration.zero ? isA<MustWait>() : isA<Unlocked>());
    } else {
      debugPrint('ADIM 3: önceki kurulumdan kalan kasa');
      final state = await vault.prepare(appDataExists: false);
      expect(state, (created: true, pinRequired: false));
      expect(await store.read(StoreItem.vault), isNot(old));
      expect(await vault.remainingWait(), Duration.zero);
      expect(await vault.openWithoutPin(), isNotNull);
      // Sonraki çalıştırma 1. adımdan başlasın.
      await store.delete(StoreItem.vault);
    }
  });
}
