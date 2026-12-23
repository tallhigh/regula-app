import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:regula/services/key_vault/vault_record.dart';

import 'support.dart';

void main() {
  late CountingCrypto crypto;
  late FakeStore store;
  late KeyVault vault;

  setUpAll(() async => crypto = await CountingCrypto.load());

  /// Uygulamanın kapanıp açılması: yeni nesne, aynı depo.
  KeyVault reopen({KdfParams kdf = fastKdf}) =>
      KeyVault(store: store, crypto: crypto, kdf: kdf);

  setUp(() async {
    store = FakeStore();
    vault = reopen();
    await vault.prepare(appDataExists: false);
    crypto
      ..stretches = 0
      ..duringStretch = null
      ..failure = null;
  });

  Future<VaultSession> unlock(String digits) async {
    final result = await vault.unlockWithPin(pin(digits));
    return (result as Unlocked).session;
  }

  /// PIN kurulu asıl günlük, istenirse ikinci PIN ile.
  Future<VaultSession> withPins(String own, [String? other]) async {
    final session = (await vault.openWithoutPin())!;
    expect(await vault.setPin(session, pin(own)), VaultChange.done);
    if (other != null) {
      expect(await vault.setOtherPin(session, pin(other)), VaultChange.done);
    }
    return session;
  }

  VaultRecord record() => VaultRecord.decode(store.items[StoreItem.vault]!);

  group('kurulum', () {
    test('iki yuva ve iki ayrı 32 baytlık anahtar hazır', () async {
      final session = (await vault.openWithoutPin())!;
      final other = session.otherDiary!;
      expect(session.diary.bytes, hasLength(32));
      expect(other.bytes, hasLength(32));
      expect(other.bytes, isNot(session.diary.bytes));
      expect({session.diary.slot, other.slot}, {0, 1});
      expect(record().slots, hasLength(2));
    });

    test('ikinci açılışta aynı kasa kullanılır', () async {
      final before = store.items[StoreItem.vault];
      final result = await reopen().prepare(appDataExists: true);
      expect(result, (created: false, pinRequired: false));
      expect(store.items[StoreItem.vault], before);
    });

    test('asıl günlüğün yuvası sabit değildir', () async {
      final slots = <int>{};
      for (var i = 0; i < 64 && slots.length < 2; i++) {
        store = FakeStore();
        vault = reopen();
        await vault.prepare(appDataExists: false);
        slots.add((await vault.openWithoutPin())!.diary.slot);
      }
      expect(slots, {0, 1});
    });

    test('önceki kurulumdan kalan kasa, sayaç ve biyometri silinir', () async {
      final session = await withPins('1234');
      await vault.enableBiometrics(session, promptText);
      for (var i = 0; i < 6; i++) {
        await vault.unlockWithPin(pin('0000'));
      }
      final old = store.items[StoreItem.vault];

      store.marker = false;
      vault = reopen();
      final result = await vault.prepare(appDataExists: false);

      expect(result, (created: true, pinRequired: false));
      expect(store.items[StoreItem.vault], isNot(old));
      expect(store.biometricItem, isNull);
      expect(await vault.remainingWait(), Duration.zero);
    });

    test('uygulama verisi varken işaret yoksa hiçbir şey silinmez', () async {
      final before = store.items[StoreItem.vault];
      store.marker = false;
      await reopen().prepare(appDataExists: true);
      expect(store.items[StoreItem.vault], before);
      expect(store.marker, isTrue);
    });

    test('cihaz kilitliyken açılış silmez ve yeni kasa kurmaz', () async {
      final before = Map.of(store.items);
      store
        ..marker = false
        ..locked = true;
      await expectLater(
        reopen().prepare(appDataExists: false),
        throwsA(VaultFailure.deviceLocked),
      );
      expect(store.items, before);
      expect(store.marker, isFalse);
    });

    test('veri var, kasa yoksa yeni anahtar üretilmez', () async {
      store.items.clear();
      await expectLater(
        reopen().prepare(appDataExists: true),
        throwsA(VaultFailure.missing),
      );
      expect(store.items, isEmpty);
    });

    test('bozuk kasanın üstüne yazılmaz', () async {
      final broken = Uint8List(5);
      store.items[StoreItem.vault] = broken;
      await expectLater(
        reopen().prepare(appDataExists: false),
        throwsA(VaultFailure.damaged),
      );
      expect(store.items[StoreItem.vault], broken);
    });
  });

  group('PIN', () {
    test('doğru PIN aynı anahtarı açar', () async {
      final session = await withPins('1234');
      expect(await vault.openWithoutPin(), isNull);
      final again = await unlock('1234');
      expect(again.diary.bytes, session.diary.bytes);
      expect(again.diary.slot, session.diary.slot);
      expect(again.isPrimary, isTrue);
    });

    test('yanlış PIN açmaz', () async {
      await withPins('1234');
      expect(await vault.unlockWithPin(pin('1235')), isA<WrongPin>());
    });

    test('PIN kurma, değiştirme ve kaldırma anahtarları değiştirmez', () async {
      final session = await withPins('1234', '9999');
      final own = Uint8List.fromList(session.diary.bytes);
      final other = Uint8List.fromList(session.otherDiary!.bytes);

      expect(await vault.setPin(session, pin('5678')), VaultChange.done);
      expect(await vault.unlockWithPin(pin('1234')), isA<WrongPin>());
      expect((await unlock('5678')).diary.bytes, own);
      expect((await unlock('9999')).diary.bytes, other);

      expect(await vault.removePin(session), VaultChange.done);
      final open = (await vault.openWithoutPin())!;
      expect(open.diary.bytes, own);
      expect(open.otherDiary!.bytes, other);
      expect(await vault.unlockWithPin(pin('5678')), isA<WrongPin>());
      expect(await vault.unlockWithPin(pin('9999')), isA<WrongPin>());
    });

    test('PIN baytları kasaya verilince sıfırlanır', () async {
      await withPins('1234');
      final digits = pin('1234');
      await vault.unlockWithPin(digits);
      expect(digits, everyElement(0));
    });

    test('işlem sürerken kapanan oturum kasayı bozmaz', () async {
      final session = await withPins('1234');
      final own = Uint8List.fromList(session.diary.bytes);
      final before = store.items[StoreItem.vault];
      crypto.duringStretch = session.close;
      await expectLater(
        vault.setPin(session, pin('5678')),
        throwsA(isA<StateError>()),
      );
      expect(store.items[StoreItem.vault], before);
      expect((await unlock('1234')).diary.bytes, own);
    });

    test('kapanan oturumun anahtarı sıfırlanır', () async {
      final session = (await vault.openWithoutPin())!;
      final bytes = session.diary.bytes;
      session.close();
      expect(bytes, everyElement(0));
      expect(() => session.diary, throwsStateError);
    });

    test('eski Argon2id ayarı yeni varsayılanla da açılır', () async {
      final session = await withPins('1234');
      vault = reopen(kdf: const KdfParams(passes: 2, memoryKiB: 2048));
      expect((await unlock('1234')).diary.bytes, session.diary.bytes);
      final kdf = record().slots.first.kdf;
      expect((kdf.passes, kdf.memoryKiB), (1, 1024));
    });

    test('varsayılan ayar OWASP alt sınırının üstündedir', () {
      expect(KdfParams.standard.memoryKiB, greaterThanOrEqualTo(19 * 1024));
      expect(KdfParams.standard.passes, greaterThanOrEqualTo(2));
    });
  });

  group('ikinci günlük', () {
    test('kendi PIN\'i kendi anahtarını açar', () async {
      final session = await withPins('1234', '9999');
      final other = await unlock('9999');
      expect(other.diary.bytes, session.otherDiary!.bytes);
      expect(other.diary.slot, session.otherDiary!.slot);
      expect(other.isPrimary, isFalse);
      expect(other.otherDiary, isNull);
      expect(await vault.hasOtherPin(session), isTrue);
      expect(await vault.hasOtherPin(other), isFalse);
    });

    test('iki PIN aynı olamaz, iki oturumda da aynı sonuç döner', () async {
      final session = await withPins('1234', '9999');
      final other = await unlock('9999');
      final before = store.items[StoreItem.vault];
      expect(
        await vault.setOtherPin(session, pin('1234')),
        VaultChange.notAccepted,
      );
      expect(await vault.setPin(session, pin('9999')), VaultChange.notAccepted);
      expect(await vault.setPin(other, pin('1234')), VaultChange.notAccepted);
      // Kendi PIN'inin aynısı da aynı sonucu verir.
      expect(await vault.setPin(other, pin('9999')), VaultChange.notAccepted);
      expect(store.items[StoreItem.vault], before);
    });

    test('ikinci günlükte PIN değişince asıl günlük etkilenmez', () async {
      final session = await withPins('1234', '9999');
      final other = await unlock('9999');
      final slot = session.diary.slot;
      final before = record().slots[slot].bytes;
      expect(await vault.setPin(other, pin('8888')), VaultChange.done);
      expect(record().slots[slot].bytes, before);
      expect((await unlock('8888')).diary.bytes, other.diary.bytes);
      expect((await unlock('1234')).diary.bytes, session.diary.bytes);
      expect(await vault.hasOtherPin(session), isTrue);
    });

    test('ikinci günlük asıl günlüğün ayarlarına dokunamaz', () async {
      final session = await withPins('1234', '9999');
      await vault.enableBiometrics(session, promptText);
      final other = await unlock('9999');
      final before = store.items[StoreItem.vault];
      expect(await vault.removePin(other), VaultChange.notAccepted);
      expect(await vault.removeOtherPin(other), VaultChange.notAccepted);
      expect(
        await vault.setOtherPin(other, pin('7777')),
        VaultChange.notAccepted,
      );
      expect(
        await vault.enableBiometrics(other, promptText),
        BiometricOutcome.unavailable,
      );
      await vault.disableBiometrics(other);
      expect(store.biometricItem, isNotNull);
      expect(store.items[StoreItem.vault], before);
    });

    test('ikinci PIN kaldırılınca anahtarı değişmez', () async {
      final session = await withPins('1234', '9999');
      final key = Uint8List.fromList(session.otherDiary!.bytes);
      expect(await vault.removeOtherPin(session), VaultChange.done);
      expect(await vault.hasOtherPin(session), isFalse);
      expect(await vault.unlockWithPin(pin('9999')), isA<WrongPin>());
      await vault.setOtherPin(session, pin('7777'));
      expect((await unlock('7777')).diary.bytes, key);
    });

    test('PIN yokken ikinci PIN kurulamaz', () async {
      final session = (await vault.openWithoutPin())!;
      expect(
        await vault.setOtherPin(session, pin('9999')),
        VaultChange.notAccepted,
      );
    });
  });

  group('ayırt edilemezlik', () {
    /// Rastgele olmayan her bayt: sürüm, bayrak, Argon2id alanları.
    List<int> visible(Uint8List vaultBytes) {
      final decoded = VaultRecord.decode(vaultBytes);
      return [
        ...vaultBytes.take(2),
        for (final slot in decoded.slots) ...slot.bytes.take(12),
      ];
    }

    test('ikinci PIN olsa da olmasa da kayıtlar aynı biçimdedir', () async {
      final session = await withPins('1234');
      final without = store.items[StoreItem.vault]!;
      final names = store.items.keys.toSet();
      await vault.setOtherPin(session, pin('9999'));
      final withOther = store.items[StoreItem.vault]!;
      expect(withOther, hasLength(without.length));
      expect(visible(withOther), visible(without));
      expect(store.items.keys.toSet(), names);
      expect(names, {'vault', 'attempts'});

      final slots = record().slots;
      expect(slots[0].bytes, hasLength(slots[1].bytes.length));
      expect(slots[0].bytes.take(12), slots[1].bytes.take(12));
    });

    test('her deneme iki türetme ve aynı yazmaları yapar', () async {
      final work = <String, (int, List<String>)>{};
      Future<void> measure(String name, String digits) async {
        crypto.stretches = 0;
        store.writes.clear();
        await vault.unlockWithPin(pin(digits));
        work[name] = (crypto.stretches, [...store.writes]);
      }

      final session = await withPins('1234');
      await measure('asıl', '1234');
      await measure('yanlış, ikinci PIN yok', '0000');
      await vault.setOtherPin(session, pin('9999'));
      await measure('asıl, ikinci PIN var', '1234');
      await measure('ikinci', '9999');
      await measure('yanlış, ikinci PIN var', '0000');

      expect(work.values.map((w) => w.$1), everyElement(2));
      const opened = ['attempts', 'attempts'];
      expect(work['asıl']!.$2, opened);
      expect(work['asıl, ikinci PIN var']!.$2, opened);
      expect(work['ikinci']!.$2, opened);
      expect(work['yanlış, ikinci PIN yok']!.$2, ['attempts']);
      expect(work['yanlış, ikinci PIN var']!.$2, ['attempts']);
    });

    test(
      'PIN değişiminde iş miktarı oturuma ve sonuca bağlı değildir',
      () async {
        final session = await withPins('1234', '9999');
        final other = await unlock('9999');
        for (final (open, digits) in [
          (session, '9999'),
          (other, '1234'),
          (session, '4321'),
          (other, '8765'),
        ]) {
          crypto.stretches = 0;
          await vault.setPin(open, pin(digits));
          expect(crypto.stretches, 3);
        }
      },
    );
  });

  group('yanlış deneme', () {
    Future<UnlockResult> wrong() => vault.unlockWithPin(pin('0000'));

    test('bekleme 30 sn, 1 dk, 5 dk, 15 dk ilerler', () async {
      await withPins('1234');
      final waits = <int>[];
      for (var i = 0; i < 9; i++) {
        final wait = ((await wrong()) as WrongPin).wait;
        waits.add(wait.inSeconds);
        store.clock += wait;
      }
      expect(waits, [0, 0, 0, 0, 30, 60, 300, 900, 900]);
    });

    test('beklerken doğru PIN de denenmez, bitince açar ve sıfırlar', () async {
      await withPins('1234');
      for (var i = 0; i < 5; i++) {
        await wrong();
      }
      crypto.stretches = 0;
      final blocked = await vault.unlockWithPin(pin('1234'));
      expect((blocked as MustWait).remaining, const Duration(seconds: 30));
      expect(crypto.stretches, 0);

      store.clock += const Duration(seconds: 30);
      await unlock('1234');
      expect(((await wrong()) as WrongPin).wait, Duration.zero);
    });

    test('kapatıp açma ve yeniden başlatma sayacı sıfırlamaz', () async {
      await withPins('1234');
      for (var i = 0; i < 5; i++) {
        await wrong();
      }
      vault = reopen();
      await vault.prepare(appDataExists: true);
      expect(await vault.remainingWait(), const Duration(seconds: 30));

      store.clock = const Duration(seconds: 12);
      vault = reopen();
      expect(await vault.remainingWait(), const Duration(seconds: 18));
      store.clock = const Duration(seconds: 30);
      expect(((await wrong()) as WrongPin).wait, const Duration(minutes: 1));
    });

    test('deneme sınanmadan önce sayılır', () async {
      await withPins('1234');
      late int writes;
      store.writes.clear();
      crypto.duringStretch = () => writes = store.writes.length;
      await wrong();
      expect(writes, 1);
    });

    test('PIN sınanamadıysa deneme sayılmaz', () async {
      await withPins('1234');
      final before = store.items[StoreItem.attempts];
      crypto.failure = VaultFailure.storage;
      await expectLater(wrong(), throwsA(VaultFailure.storage));
      expect(store.items[StoreItem.attempts], before);
    });

    test('eşzamanlı denemeler sayacı atlatamaz', () async {
      await withPins('1234');
      final results = await Future.wait([for (var i = 0; i < 8; i++) wrong()]);
      expect(results.whereType<WrongPin>(), hasLength(5));
      expect(results.whereType<MustWait>(), hasLength(3));
    });
  });

  group('biyometri', () {
    test('asıl günlüğü açar, PIN değişince de çalışır', () async {
      final session = await withPins('1234', '9999');
      expect(
        await vault.enableBiometrics(session, promptText),
        BiometricOutcome.done,
      );
      await vault.setPin(session, pin('5678'));
      final result = await vault.unlockWithBiometrics(promptText);
      expect(result.session!.isPrimary, isTrue);
      expect(result.session!.diary, isNot(same(session.diary)));
      expect(result.session!.diary.bytes, session.diary.bytes);
      expect(result.session!.diary.slot, session.diary.slot);
    });

    test('kayıtlı yüz veya parmak değişince geçersiz olur, PIN açar', () async {
      final session = await withPins('1234');
      await vault.enableBiometrics(session, promptText);
      store.nextBiometric = BiometricOutcome.invalidated;
      final result = await vault.unlockWithBiometrics(promptText);
      expect(result.outcome, BiometricOutcome.invalidated);
      expect(result.session, isNull);
      expect(await vault.biometricState(), BiometricState.available);
      expect((await unlock('1234')).isPrimary, isTrue);
    });

    test('vazgeçme ve sistem kilidi kaydı silmez', () async {
      final session = await withPins('1234');
      await vault.enableBiometrics(session, promptText);
      for (final outcome in [
        BiometricOutcome.cancelled,
        BiometricOutcome.lockedOut,
      ]) {
        store.nextBiometric = outcome;
        final result = await vault.unlockWithBiometrics(promptText);
        expect(result, (outcome: outcome, session: null));
      }
      expect(store.biometricItem, isNotNull);
    });

    test('PIN yokken kurulamaz, PIN kalkınca silinir', () async {
      final session = (await vault.openWithoutPin())!;
      expect(
        await vault.enableBiometrics(session, promptText),
        BiometricOutcome.unavailable,
      );
      await vault.setPin(session, pin('1234'));
      await vault.enableBiometrics(session, promptText);
      await vault.removePin(session);
      expect(store.biometricItem, isNull);
    });

    test('başka kasaya ait kayıt açmaz ve silinir', () async {
      await withPins('1234');
      store.biometricItem = Uint8List(SlotContent.length)..[0] = 1;
      final result = await vault.unlockWithBiometrics(promptText);
      expect(result.outcome, BiometricOutcome.invalidated);
      expect(store.biometricItem, isNull);
    });
  });

  test('kaydın her baytı korunur ya da yanlış PIN gibi davranır', () async {
    await withPins('1234');
    final good = store.items[StoreItem.vault]!;
    final random = Random(1);
    for (var i = 0; i < 40; i++) {
      final at = 34 + random.nextInt(good.length - 34);
      store.items[StoreItem.vault] = Uint8List.fromList(good)..[at] ^= 1;
      store.items.remove(StoreItem.attempts);
      try {
        final result = await vault.unlockWithPin(pin('1234'));
        // Öteki yuvadaki ya da nottaki değişiklik bu yuvayı etkilemez.
        if (result case Unlocked(:final session)) {
          expect(session.isPrimary, isTrue);
        }
      } on VaultFailure {
        // Tanınmayan alan ya da ayrılamayan bellek.
      }
    }
  });
}
