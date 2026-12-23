import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/key_vault/vault_record.dart';

import '../test/services/key_vault/kdf_benchmark.dart' show measureKdf;
import '../test/services/key_vault/support.dart';

/// Gerçek Keychain ve Keystore ile. Cihazdaki kasayı siler, bu yüzden kişisel
/// veri olan bir kurulumda çalıştırılmaz.
///
///     fvm flutter test integration_test/key_vault_test.dart -d <cihaz>
///
/// iOS simülatöründe `--dart-define=SECRETS_OUT=<dosya>` verilirse, sistem
/// günlüğünde aranacak değerler o dosyaya yazılır.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const store = PlatformSecureStore();
  const secretsOut = String.fromEnvironment('SECRETS_OUT');
  const digits = '739154826013';
  const otherDigits = '620485917734';

  /// Bir değerin günlükte alabileceği biçimler.
  List<String> spellings(Uint8List bytes) {
    final head = bytes.sublist(0, 8);
    return [
      base64Encode(bytes).substring(0, 10),
      head.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
      head.join(', '),
      head.join(','),
    ];
  }

  test('kasa gerçek depoda çalışır ve günlüğe değer yazmaz', () async {
    await store.deleteBiometric();
    await store.delete(StoreItem.vault);
    await store.delete(StoreItem.attempts);
    expect(await store.read(StoreItem.vault), isNull);

    final vault = await KeyVault.open();
    expect((await vault.prepare(appDataExists: false)).created, isTrue);
    expect(await store.hasInstallMarker(), isTrue);

    final session = (await vault.openWithoutPin())!;
    final own = Uint8List.fromList(session.diary.bytes);
    final other = Uint8List.fromList(session.otherDiary!.bytes);
    expect(await vault.setPin(session, pin(digits)), isA<ChangeDone>());
    expect(
      await vault.setOtherPin(session, pin(otherDigits)),
      isA<ChangeDone>(),
    );

    // Yeni nesne: her şey depodan okunur.
    Future<KeyVault> reopen() async =>
        KeyVault.forTesting(store: store, crypto: await VaultCrypto.load());
    final again = await reopen();
    expect(await again.prepare(appDataExists: true), (
      created: false,
      pinRequired: true,
    ));
    Future<Uint8List> keyOf(String digits) async {
      final result = await again.unlockWithPin(pin(digits));
      return (result as Unlocked).session.diary.bytes;
    }

    expect(await keyOf(digits), own);
    expect(await keyOf(otherDigits), other);

    for (var i = 1; i <= 5; i++) {
      final result = await again.unlockWithPin(pin('000000'));
      expect((result as WrongPin).wait, Duration(seconds: i < 5 ? 0 : 30));
    }
    expect(await again.unlockWithPin(pin(digits)), isA<MustWait>());
    expect(
      await (await reopen()).remainingWait(),
      greaterThan(const Duration(seconds: 20)),
    );

    final record = VaultRecord.decode(
      (await store.read(StoreItem.vault))!,
      KdfParams.known,
    );
    final secrets = [
      digits,
      otherDigits,
      ...spellings(own),
      ...spellings(other),
      ...spellings(record.deviceSecret),
      for (final slot in record.slots) ...[
        ...spellings(slot.salt),
        ...spellings(slot.bytes.sublist(52, 133)),
      ],
    ];
    if (Platform.isAndroid) {
      final log = await Process.run('logcat', ['-d']);
      final text = log.stdout as String;
      expect(text, isNotEmpty);
      expect(secrets.where(text.contains), isEmpty);
    }
    if (secretsOut.isNotEmpty) {
      File(secretsOut).writeAsStringSync(secrets.join('\n'));
    }
  });

  test('uptime ilerler', () async {
    final first = await store.uptime();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final passed = await store.uptime() - first;
    expect(passed.inMilliseconds, inInclusiveRange(150, 2000));
  });

  test('biyometri durumu okunur', () async {
    debugPrint('Biyometri: ${(await store.biometricState()).name}');
  });

  test('Argon2id süresi', () async {
    (await measureKdf()).forEach(debugPrint);
  });

  tearDownAll(() async {
    await store.deleteBiometric();
    await store.delete(StoreItem.vault);
    await store.delete(StoreItem.attempts);
  });

  // Tuz uzunluğu değişirse yukarıdaki sarılı içerik aralığı da değişmeli.
  assert(VaultCrypto.saltLength == 16, 'Kayıt düzeni değişti.');
}
