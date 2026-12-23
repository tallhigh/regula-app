import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:regula/services/app_shell.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:regula/services/key_vault/vault_record.dart';

import '../test/services/key_vault/support.dart';

/// Biyometri kaydını yenileme ve silme. Kayıtlı parmak veya yüz ister.
/// Android'de her kurmada, iOS'ta yalnızca okurken pencere açılır. `İSTE:`
/// satırı ne yapılacağını yazar. Cihazdaki kasayı siler.
///
/// iOS'ta sınanmayan: `SecItemAdd` hata verince eski kaydın kalması ve bir
/// adın silinememesi. İkisi de zorlanamadı (simülatör 64 MB'lık kaydı da
/// kabul eder), kod okunarak doğrulandı.
///
/// Kayıt sırayla `bio` ve `bio2` adlarını kullanır, silinince `bio`'dan başlar.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const store = PlatformSecureStore();
  final android = Platform.isAndroid;
  const limit = Timeout(Duration(minutes: 5));

  Uint8List content(int fill) =>
      Uint8List(SlotContent.length)..fillRange(0, SlotContent.length, fill);

  Future<BiometricOutcome> write(int fill, [String ask = 'dokun']) {
    if (android) debugPrint('İSTE: $ask');
    return store.writeBiometric(content(fill), promptText);
  }

  Future<BiometricRead> ask() {
    debugPrint('İSTE: dokun');
    return store.readBiometric(promptText);
  }

  Future<Set<int>> read() async {
    final result = await ask();
    expect(result.outcome, BiometricOutcome.done);
    return result.bytes!.toSet();
  }

  Future<void> expectGone() async {
    expect(await store.biometricState(), BiometricState.available);
    expect(await store.read('bio'), isNull);
    expect(await store.read('bio2'), isNull);
    expect(
      (await store.readBiometric(promptText)).outcome,
      BiometricOutcome.invalidated,
    );
  }

  Future<File> androidFile(String name) async =>
      File('${(await appDataDirectory()).parent.path}/no_backup/kv/$name');

  setUp(store.deleteBiometric);
  tearDownAll(() async {
    await store.deleteBiometric();
    await store.delete(StoreItem.vault);
    await store.delete(StoreItem.attempts);
  });

  test('kayıt yenilenir, iki addan da silinir', timeout: limit, () async {
    for (var fill = 1; fill <= 4; fill++) {
      expect(await write(fill), BiometricOutcome.done);
      expect(await read(), {fill});
      expect(await store.biometricState(), BiometricState.enabled);
    }
    // Dördüncü yazma `bio2` adındadır.
    await store.deleteBiometric();
    await expectGone();
  });

  test('PIN kalkınca `bio2` kaydı da silinir', timeout: limit, () async {
    await store.delete(StoreItem.vault);
    await store.delete(StoreItem.attempts);
    final vault = KeyVault.forTesting(
      store: store,
      crypto: await VaultCrypto.load(),
    );
    await vault.prepare(appDataExists: false);
    final session = (await vault.openWithoutPin())!;
    await vault.setPin(session, pin('739154'));
    for (var i = 0; i < 2; i++) {
      if (android) debugPrint('İSTE: dokun');
      expect(
        await vault.enableBiometrics(session, promptText),
        BiometricOutcome.done,
      );
    }
    expect(
      await vault.removePin(session, currentPin: pin('739154')),
      isA<ChangeDone>(),
    );
    await expectGone();
  });

  test('iki kayıt kalmışsa en yeni geçerli olan okunur', timeout: limit, () async {
    for (final (count, other) in [(1, 'bio2'), (2, 'bio')]) {
      await store.deleteBiometric();
      for (var i = 0; i < count; i++) {
        expect(await write(1), BiometricOutcome.done);
      }
      // Boş olan ada daha yeni bir kayıt. Android'de biyometri anahtarı yoktur,
      // yani açılamaz. iOS'ta açılır.
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      await store.write(other, content(2));
      expect(await read(), {if (android) 1 else 2}, reason: other);
      expect(await write(3), BiometricOutcome.done);
      expect(await read(), {3}, reason: other);
    }
    await store.deleteBiometric();
    await expectGone();
  });

  group('Android dosyaları', skip: !android, () {
    test('yazılamayan yeni kayıt eskisini bozmaz', timeout: limit, () async {
      expect(await write(1), BiometricOutcome.done);
      // Köprü bu boyu reddeder.
      await expectLater(
        store.writeBiometric(Uint8List(8), promptText),
        throwsA(VaultFailure.storage),
      );
      expect(await store.biometricState(), BiometricState.enabled);
      expect(await read(), {1});
    });

    test(
      'yarım kalmış yeni kayıt sağlam eskisini örtmez',
      timeout: limit,
      () async {
        final half = await androidFile('bio2');
        expect(await write(1), BiometricOutcome.done);
        half.writeAsBytesSync(Uint8List(40), flush: true);
        expect(await store.biometricState(), BiometricState.enabled);
        expect(await read(), {1});
        expect(half.existsSync(), isFalse);

        await store.deleteBiometric();
        half.writeAsBytesSync(Uint8List(40), flush: true);
        expect(await store.biometricState(), BiometricState.available);
      },
    );

    test(
      'boyu doğru ama içeriği bozuk kayıt silinir',
      timeout: limit,
      () async {
        final file = await androidFile('bio');
        expect(await write(1), BiometricOutcome.done);
        file.writeAsBytesSync(file.readAsBytesSync()..[40] ^= 1, flush: true);
        expect((await ask()).outcome, BiometricOutcome.invalidated);
        expect(file.existsSync(), isFalse);
      },
    );

    test('ilk ad silinemezse ikincisi yine silinir', timeout: limit, () async {
      expect(await write(1), BiometricOutcome.done);
      expect(await write(2), BiometricOutcome.done);
      // Dolu klasör silinemez.
      final stuck = Directory((await androidFile('bio')).path);
      File('${stuck.path}/x').createSync(recursive: true);
      addTearDown(() {
        if (stuck.existsSync()) stuck.deleteSync(recursive: true);
      });
      await expectLater(store.deleteBiometric(), throwsA(VaultFailure.storage));
      expect((await androidFile('bio2')).existsSync(), isFalse);
    });

    // Sonda durur, uygulamayı arka planda bırakır.
    test(
      'vazgeçince ve yanıtsız kalınca eski kayıt kalır',
      timeout: limit,
      () async {
        expect(await write(3), BiometricOutcome.done);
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
      },
    );
  });
}
