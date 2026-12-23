import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/secure_store.dart';

import '../test/services/key_vault/support.dart';

/// Kayıtlı yüz veya parmak ister, sistem penceresini insan yanıtlar.
///
/// 1. Biyometri kapalı: kurar ve bir kez açar.
/// 2. Biyometri açık: yeniden açar. Bu arada cihaza yeni parmak veya yüz
///    eklendiyse `invalidated` yazar, sonra PIN ile açar.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const store = PlatformSecureStore();
  const digits = '739154826013';

  test('biyometri', timeout: const Timeout(Duration(minutes: 3)), () async {
    final vault = await KeyVault.open();
    final (:created, :pinRequired) = await vault.prepare(appDataExists: false);
    if (created) {
      await vault.setPin((await vault.openWithoutPin())!, pin(digits));
    }
    final session =
        ((await vault.unlockWithPin(pin(digits))) as Unlocked).session;

    var state = await vault.biometricState();
    debugPrint('Kasa yeni: $created, PIN: $pinRequired, durum: ${state.name}');
    if (state == BiometricState.available) {
      final outcome = await vault.enableBiometrics(session, promptText);
      debugPrint('Kurma: ${outcome.name}');
      expect(outcome, BiometricOutcome.done);
      state = await vault.biometricState();
    }
    expect(state, BiometricState.enabled);

    final result = await vault.unlockWithBiometrics(promptText);
    debugPrint('Açma: ${result.outcome.name}');
    if (result.outcome == BiometricOutcome.done) {
      expect(result.session!.isPrimary, isTrue);
      expect(result.session!.diary.bytes, session.diary.bytes);
    } else {
      expect(result.session, isNull);
      debugPrint('Sonraki durum: ${(await store.biometricState()).name}');
    }
  });
}
