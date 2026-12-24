import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/lockout.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:regula/services/key_vault/vault_record.dart';
import 'package:sodium/sodium_sumo.dart';

import 'support.dart';

/// Bağımsız kontrolün bulguları. Asıl PIN 0042, öteki günlüğün PIN'i 9999.
void main() {
  late CountingCrypto crypto;
  late FakeStore store;
  late KeyVault vault;
  late VaultSession own;
  late VaultSession other;

  setUpAll(() async => crypto = await CountingCrypto.load());

  KeyVault reopen() => KeyVault.forTesting(
    store: store,
    crypto: crypto,
    kdf: fastKdf,
    known: testKnown,
  );

  Future<VaultSession> unlock(String digits) async =>
      ((await vault.unlockWithPin(pin(digits))) as Unlocked).session;

  Future<void> start({required bool withOther}) async {
    store = FakeStore();
    vault = reopen();
    await vault.prepare(appDataExists: false);
    own = (await vault.openWithoutPin())!;
    await vault.setPin(own, pin('0042'));
    if (withOther) {
      await vault.setOtherPin(own, pin('9999'));
      other = await unlock('9999');
    }
  }

  setUp(() async {
    await start(withOther: true);
    crypto
      ..stretches = 0
      ..duringStretch = null
      ..failure = null;
  });

  Uint8List vaultBytes() => store.items[StoreItem.vault]!;

  group('A1 şimdiki PIN ve sayaç', () {
    test(
      '43 denemede PIN bulma saldırısı 5. sınamada beklemeye takılır',
      () async {
        // Saldırgan öteki günlüğün PIN'ini biliyor ve her adımda güncelliyor.
        var current = '9999';
        var tested = 0;
        var rejected = 0;
        for (var i = 0; i < 43; i++) {
          final guess = '$i'.padLeft(4, '0');
          switch (await vault.setPin(
            other,
            pin(guess),
            currentPin: pin(current),
          )) {
            case ChangeDone():
              tested++;
              current = guess;
            case ChangeNotAccepted():
              rejected++;
            case WrongCurrentPin():
              fail('Şimdiki PIN doğruydu.');
            case ChangeMustWait():
          }
        }
        expect(tested, 5);
        expect(rejected, 0);
        expect(await vault.remainingWait(), const Duration(seconds: 30));
      },
    );

    test('ikinci PIN kurma ekranı da arama aracı olmaz', () async {
      var tested = 0;
      for (var i = 0; i < 43; i++) {
        final result = await vault.setOtherPin(
          other,
          pin('$i'.padLeft(4, '0')),
          currentPin: pin('9999'),
        );
        if (result is! ChangeMustWait) tested++;
      }
      expect(tested, 5);
    });

    test('yanlış şimdiki PIN kilit ekranının sayacına yazılır', () async {
      for (final session in [own, other]) {
        await unlock('0042');
        final before = vaultBytes();
        final waits = <int>[];
        for (final change in [
          () => vault.setPin(session, pin('5555'), currentPin: pin('1111')),
          () =>
              vault.setOtherPin(session, pin('5555'), currentPin: pin('1111')),
          () => vault.removePin(session, currentPin: pin('1111')),
          () => vault.removeOtherPin(session, currentPin: pin('1111')),
        ]) {
          waits.add(((await change()) as WrongCurrentPin).wait.inSeconds);
        }
        final last = await vault.unlockWithPin(pin('1111'));
        waits.add((last as WrongPin).wait.inSeconds);
        expect(waits, [0, 0, 0, 0, 30]);

        crypto.stretches = 0;
        final blocked = await vault.removePin(session, currentPin: pin('0042'));
        expect((blocked as ChangeMustWait).remaining.inSeconds, 30);
        expect(crypto.stretches, 0);
        expect(vaultBytes(), before);
        store.clock += const Duration(seconds: 30);
      }
    });

    test('öteki günlüğün PIN\'i şimdiki PIN sayılmaz', () async {
      expect(
        await vault.setPin(own, pin('5555'), currentPin: pin('9999')),
        isA<WrongCurrentPin>(),
      );
      expect(
        await vault.setPin(other, pin('5555'), currentPin: pin('0042')),
        isA<WrongCurrentPin>(),
      );
    });

    test('reddedilen PIN sayılır, neden belli olmaz', () async {
      for (final (session, current, taken) in [
        (own, '0042', '0042'),
        (own, '0042', '9999'),
        (other, '9999', '9999'),
        (other, '9999', '0042'),
      ]) {
        await unlock('0042');
        final waits = <int>[];
        for (var i = 0; i < 5; i++) {
          final result = await vault.setPin(
            session,
            pin(taken),
            currentPin: pin(current),
          );
          waits.add((result as ChangeNotAccepted).wait.inSeconds);
        }
        expect(waits, [0, 0, 0, 0, 30]);
        store.clock += const Duration(seconds: 30);
      }
    });

    test('PIN kuruluyken şimdiki PIN verilmezse hiçbir şey denenmez', () async {
      await expectLater(
        vault.setPin(own, pin('5555')),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        vault.setOtherPin(own, pin('5555')),
        throwsA(isA<ArgumentError>()),
      );
      expect(crypto.stretches, 0);
    });

    test('PIN kaldırma doğru PIN\'le sayaca iz bırakmaz', () async {
      final before = store.items[StoreItem.attempts];
      await vault.removeOtherPin(own, currentPin: pin('0042'));
      expect(store.items[StoreItem.attempts], before);
    });
  });

  group('A3 işlem yarıda kalırsa', () {
    int failures() =>
        Attempts.tryDecode(store.items[StoreItem.attempts])!.failures;

    test('oturum kapansa da sınanan her PIN sayılır', () async {
      // Her sınama kendi oturumunu ister, hepsi önceden açılır.
      final sessions = [for (var i = 0; i < 8; i++) await unlock('9999')];
      final before = vaultBytes();
      var tested = 0;
      for (final (i, session) in sessions.indexed) {
        // Tahminlerden biri doğrudur, o da öyle sayılır.
        final guess = i == 2 ? '0042' : '100$i';
        crypto.duringStretch = session.close;
        try {
          final result = await vault.setPin(
            session,
            pin(guess),
            currentPin: pin('9999'),
          );
          if (result is ChangeMustWait) continue;
          expect(result, isA<ChangeNotAccepted>());
          expect(guess, '0042');
        } on StateError {
          expect(guess, isNot('0042'));
        }
        tested++;
        expect(failures(), tested);
      }
      expect(tested, 5);
      expect(await vault.remainingWait(), const Duration(seconds: 30));
      expect(vaultBytes(), before);
    });

    test('şimdiki PIN istemeyen ilk kurmada da sayılır', () async {
      await start(withOther: false);
      await unlock('0042');
      crypto.duringStretch = own.close;
      await expectLater(vault.setOtherPin(own, pin('5555')), throwsStateError);
      expect(failures(), 1);
    });

    test('kasa yazılamazsa sınanan PIN sayılı kalır', () async {
      final before = vaultBytes();
      store.failNextWrite = StoreItem.vault;
      await expectLater(
        vault.setPin(own, pin('5555'), currentPin: pin('0042')),
        throwsA(VaultFailure.storage),
      );
      expect(failures(), 1);
      expect(vaultBytes(), before);
    });

    test('PIN hiç sınanamadıysa sayılmaz', () async {
      addTearDown(() => crypto.failure = null);
      crypto.failure = VaultFailure.storage;
      await expectLater(
        vault.setPin(own, pin('5555'), currentPin: pin('0042')),
        throwsA(VaultFailure.storage),
      );
      await expectLater(
        vault.setOtherPin(other, pin('5555')),
        throwsA(VaultFailure.storage),
      );
      expect(failures(), 0);
    });
  });

  test('biyometriyle açmak sayacı sıfırlamaz, PIN sıfırlar', () async {
    await vault.enableBiometrics(own, promptText);
    var current = '0042';
    final waits = <int>[];
    for (var month = 0; month < 9; month++) {
      final session = (await vault.unlockWithBiometrics(promptText)).session!;
      final next = '200$month';
      expect(
        await vault.setPin(session, pin(next), currentPin: pin(current)),
        isA<ChangeDone>(),
      );
      current = next;
      final wait = await vault.remainingWait();
      waits.add(wait.inSeconds);
      store.clock += wait;
    }
    expect(waits, [0, 0, 0, 0, 30, 60, 300, 900, 900]);
    await unlock(current);
    expect(Attempts.tryDecode(store.items[StoreItem.attempts])!.failures, 0);
  });

  group('A2 ikinci günlükte ikinci PIN', () {
    test('kurma, değiştirme ve kaldırma normal görünür', () async {
      expect(await vault.hasOtherPin(other), isFalse);
      expect(await vault.setOtherPin(other, pin('7777')), isA<ChangeDone>());
      expect(await vault.hasOtherPin(other), isTrue);
      expect(
        await vault.setOtherPin(other, pin('6666'), currentPin: pin('9999')),
        isA<ChangeDone>(),
      );
      expect(
        await vault.removeOtherPin(other, currentPin: pin('9999')),
        isA<ChangeDone>(),
      );
      expect(await vault.hasOtherPin(other), isFalse);
    });

    test('durum kalıcıdır, asıl oturumu etkilemez', () async {
      await vault.setOtherPin(other, pin('7777'));
      vault = reopen();
      expect(await vault.hasOtherPin(await unlock('9999')), isTrue);
      final primary = await unlock('0042');
      await vault.removeOtherPin(primary, currentPin: pin('0042'));
      expect(await vault.hasOtherPin(primary), isFalse);
    });

    test(
      'asıl yuvaya dokunmaz, kayıt boyu değişmez, PIN hiçbir şey açmaz',
      () async {
        final slot = own.diary.slot;
        Uint8List primarySlot() =>
            VaultRecord.decode(vaultBytes(), testKnown).slots[slot].bytes;
        final before = primarySlot();
        final length = vaultBytes().length;
        await vault.setOtherPin(other, pin('7777'));
        expect(primarySlot(), before);
        expect(vaultBytes(), hasLength(length));
        expect(await vault.unlockWithPin(pin('7777')), isA<WrongPin>());
        expect((await unlock('0042')).diary.bytes, own.diary.bytes);
        expect((await unlock('9999')).diary.bytes, other.diary.bytes);
      },
    );

    test('çakışma kuralı iki yönde de aynıdır', () async {
      await vault.setOtherPin(other, pin('7777'));
      expect(
        await vault.setPin(other, pin('7777'), currentPin: pin('9999')),
        isA<ChangeNotAccepted>(),
      );
      expect(
        await vault.setOtherPin(other, pin('7777'), currentPin: pin('9999')),
        isA<ChangeNotAccepted>(),
      );
      await unlock('9999');
      await vault.removeOtherPin(other, currentPin: pin('9999'));
      expect(
        await vault.setPin(other, pin('7777'), currentPin: pin('9999')),
        isA<ChangeDone>(),
      );
    });

    test(
      'asıl günlük PIN\'i değiştirince ikinci günlüğün durumu korunur',
      () async {
        await vault.setOtherPin(other, pin('7777'));
        await vault.setOtherPin(own, pin('8888'), currentPin: pin('0042'));
        expect(await vault.hasOtherPin(await unlock('8888')), isTrue);
      },
    );
  });

  group('C1 iki oturumun davranışı', () {
    /// Aynı çağrı dizisi. Her adımda sonuç türü, bekleme, türetme ve yazma.
    Future<List<Object>> script(VaultSession session, String current) async {
      final trace = <Object>[];
      Future<void> step(String name, Future<Object> Function() call) async {
        crypto.stretches = 0;
        store.writes.clear();
        final result = await call();
        final shown = switch (result) {
          ChangeDone() => 'tamam',
          ChangeNotAccepted(:final wait) => 'kabul edilmedi $wait',
          WrongCurrentPin(:final wait) => 'şimdiki PIN yanlış $wait',
          ChangeMustWait(:final remaining) => 'bekle $remaining',
          Unlocked() => 'açıldı',
          WrongPin(:final wait) => 'yanlış $wait',
          MustWait(:final remaining) => 'bekle $remaining',
          _ => result,
        };
        trace.add('$name: $shown, ${crypto.stretches}, ${store.writes}');
      }

      Uint8List now() => pin(current);
      Future<void> reset() => step('aç', () => vault.unlockWithPin(now()));

      await reset();
      await step('var mı', () => vault.hasOtherPin(session));
      await step('kur', () => vault.setOtherPin(session, pin('3131')));
      await step('var mı', () => vault.hasOtherPin(session));
      await step(
        'aynısı',
        () => vault.setOtherPin(session, pin('3131'), currentPin: now()),
      );
      await step(
        'kendi PIN\'i',
        () => vault.setOtherPin(session, now(), currentPin: now()),
      );
      await reset();
      await step(
        'değiştir',
        () => vault.setOtherPin(session, pin('3232'), currentPin: now()),
      );
      await step(
        'yanlış şimdiki',
        () => vault.setOtherPin(session, pin('3333'), currentPin: pin('1')),
      );
      await step(
        'öteki PIN\'e geç',
        () => vault.setPin(session, pin('3232'), currentPin: now()),
      );
      await reset();
      await step(
        'kaldır, yanlış',
        () => vault.removeOtherPin(session, currentPin: pin('1')),
      );
      await step(
        'kaldır',
        () => vault.removeOtherPin(session, currentPin: now()),
      );
      await step('var mı', () => vault.hasOtherPin(session));
      await step(
        'yine kaldır',
        () => vault.removeOtherPin(session, currentPin: now()),
      );
      await step(
        'kilidi kaldır, yanlış',
        () => vault.removePin(session, currentPin: pin('1')),
      );
      await step(
        'PIN değiştir, yanlış',
        () => vault.setPin(session, pin('4444'), currentPin: pin('1')),
      );
      await step(
        'PIN değiştir',
        () => vault.setPin(session, pin('4444'), currentPin: now()),
      );
      current = '4444';
      await step('bekleme', vault.remainingWait);
      await step(
        'aynı PIN',
        () => vault.setPin(session, now(), currentPin: now()),
      );
      await step(
        'beklerken',
        () => vault.setPin(session, pin('5555'), currentPin: now()),
      );
      await step('beklerken aç', () => vault.unlockWithPin(now()));
      store.clock += const Duration(hours: 1);
      await reset();
      await step('biyometri durumu', vault.biometricState);
      return trace;
    }

    test(
      'tek günlüklü kullanıcı ile ikinci günlük aynı sonuçları alır',
      () async {
        final decoy = await script(other, '9999');
        await start(withOther: false);
        final single = await script(own, '0042');
        expect(decoy, single);
        expect(single.join('\n'), contains('bekle '));
        expect(single.join('\n'), contains('kabul edilmedi'));
      },
    );

    test('bilinen farklar: karar bekleyen davranışlar', () async {
      await start(withOther: false);
      final single = own;
      await vault.enableBiometrics(single, promptText);
      final singleEnable = await vault.enableBiometrics(single, promptText);
      final singleTaken = await vault.setPin(
        single,
        pin('1212'),
        currentPin: pin('0042'),
      );
      final singleOther = await vault.setOtherPin(single, pin('0042'));
      final singleRemoved = await vault.removePin(
        single,
        currentPin: pin('1212'),
      );

      await start(withOther: true);
      // 1. Asıl günlüğün PIN'i kabul edilmez.
      final taken = await vault.setPin(
        other,
        pin('0042'),
        currentPin: pin('9999'),
      );
      expect(singleTaken, isA<ChangeDone>());
      expect(singleOther, isA<ChangeDone>());
      expect(taken, isA<ChangeNotAccepted>());
      // İkinci PIN kurarken de, şimdiki PIN istenmeyen ilk kurmada da.
      for (final current in [null, pin('9999')]) {
        await unlock('9999');
        final result = await vault.setOtherPin(
          other,
          pin('0042'),
          currentPin: current,
        );
        expect(result, isA<ChangeNotAccepted>());
        expect(
          Attempts.tryDecode(store.items[StoreItem.attempts])!.failures,
          1,
        );
      }
      // 2. Kilit kaldırılamaz.
      final removed = await vault.removePin(other, currentPin: pin('9999'));
      expect(singleRemoved, isA<ChangeDone>());
      expect(removed, isA<ChangeNotAccepted>());
      // 3. Biyometri kurulamaz.
      expect(
        (singleEnable, await vault.enableBiometrics(other, promptText)),
        (BiometricOutcome.done, BiometricOutcome.unavailable),
      );
    });

    test('kapalı oturum biyometriyi kapatamaz', () async {
      await start(withOther: true);
      await vault.enableBiometrics(own, promptText);
      for (final session in [own, other]) {
        session.close();
        await expectLater(vault.disableBiometrics(session), throwsStateError);
        expect(store.biometricItem, isNotNull);
      }
    });

    test('biyometri iki günlükten de kapanır', () async {
      await start(withOther: true);
      for (final session in [own, other]) {
        expect(
          await vault.enableBiometrics(own, promptText),
          BiometricOutcome.done,
        );
        await vault.disableBiometrics(session);
        expect(store.biometricItem, isNull);
        expect(await vault.biometricState(), BiometricState.available);
      }
      // Asıl günlük kaybolmaz, PIN'iyle açılır.
      expect(await vault.unlockWithPin(pin('0042')), isA<Unlocked>());
    });
  });

  group('B1 Argon2id ayarı', () {
    for (final (name, passes, memory) in [
      ('sıfır tur', 0, 1024),
      ('sıfır bellek', 1, 0),
      ('dev tur', 0xffffffff, 1024),
      ('dev bellek', 1, 0xffffffff),
      ('listede olmayan küçük ayar', 1, 1025),
    ]) {
      test('$name bozuk sayılır, türetmeye ulaşmaz', () async {
        for (final slotAt in [34, 34 + SlotRecord.length]) {
          final bytes = Uint8List.fromList(vaultBytes());
          ByteData.sublistView(bytes)
            ..setUint32(slotAt + 4, passes)
            ..setUint32(slotAt + 8, memory);
          store.items[StoreItem.vault] = bytes;
          crypto.stretches = 0;
          await expectLater(
            vault.unlockWithPin(pin('0042')),
            throwsA(VaultFailure.damaged),
          );
          await expectLater(
            vault.setPin(own, pin('5555'), currentPin: pin('0042')),
            throwsA(VaultFailure.damaged),
          );
          await expectLater(
            vault.prepare(appDataExists: true),
            throwsA(VaultFailure.damaged),
          );
          expect(crypto.stretches, 0);
        }
      });
    }

    test('testlerin küçük ayarı uygulamada kabul edilmez', () {
      expect(KdfParams.known, [KdfParams.standard]);
      expect(
        () => VaultRecord.decode(vaultBytes(), KdfParams.known),
        throwsA(VaultFailure.damaged),
      );
    });
  });

  test('C2 hiçbir bayt değişikliği başka anahtar açmaz', () async {
    final good = vaultBytes();
    final key = Uint8List.fromList(own.diary.bytes);
    for (var at = 0; at < good.length; at++) {
      store
        ..items[StoreItem.vault] = (Uint8List.fromList(good)..[at] ^= 1)
        ..items[StoreItem.attempts] = Attempts.none.encode();
      try {
        final result = await vault.unlockWithPin(pin('0042'));
        if (result case Unlocked(:final session)) {
          expect(session.isPrimary, isTrue, reason: 'bayt $at');
          expect(session.diary.bytes, key, reason: 'bayt $at');
          session.close();
        }
      } on VaultFailure catch (failure) {
        expect(failure, VaultFailure.damaged, reason: 'bayt $at');
      }
      try {
        expect(await vault.openWithoutPin(), isNull, reason: 'bayt $at');
      } on VaultFailure catch (failure) {
        expect(failure, VaultFailure.damaged, reason: 'bayt $at');
      }
    }
  });

  group('B2 sayaç sıfırlanamazsa', () {
    // İlk yazma denemeyi sayar, ikincisi sıfırlar, üçüncüsü geri alır.
    for (final (name, failed, counted) in [
      ('bir kez', 1, 0),
      ('geri alma da', 2, 1),
    ]) {
      test('$name başarısızsa hata döner, sonraki doğru PIN açar', () async {
        store
          ..failWriteAfter = 1
          ..failedWrites = failed;
        await expectLater(
          vault.unlockWithPin(pin('0042')),
          throwsA(VaultFailure.storage),
        );
        store.failWriteAfter = null;
        final attempts = Attempts.tryDecode(store.items[StoreItem.attempts])!;
        expect(attempts.failures, counted);
        expect((await unlock('0042')).isPrimary, isTrue);
      });
    }

    test('açılmış anahtar sıfırlanır', () async {
      final tracking = _TrackingCrypto(crypto);
      vault = KeyVault.forTesting(
        store: store,
        crypto: tracking,
        kdf: fastKdf,
        known: testKnown,
      );
      store.failWriteAfter = 1;
      await expectLater(
        vault.unlockWithPin(pin('0042')),
        throwsA(VaultFailure.storage),
      );
      // Önce yuva içeriği, sonra not açılır.
      expect(tracking.opened.first, hasLength(SlotContent.length));
      expect(tracking.opened.first, everyElement(0));
    });
  });

  group('B3 okunamayan sayaç', () {
    for (final (name, change) in <(String, void Function(FakeStore))>[
      ('bozuk', (s) => s.items[StoreItem.attempts] = Uint8List(3)),
      ('silinmiş', (s) => s.items.remove(StoreItem.attempts)),
      ('depoda açılamayan', (s) => s.damagedItem = StoreItem.attempts),
    ]) {
      test('$name kayıt 15 dakika bekletir, sonra doğru PIN açar', () async {
        change(store);
        final result = await vault.unlockWithPin(pin('0042'));
        expect((result as MustWait).remaining, const Duration(minutes: 15));
        expect(Attempts.tryDecode(store.items[StoreItem.attempts]), isNotNull);
        store.clock += const Duration(minutes: 14);
        expect(await vault.remainingWait(), const Duration(minutes: 1));
        store.clock += const Duration(minutes: 1);
        expect((await unlock('0042')).isPrimary, isTrue);
        expect(await vault.remainingWait(), Duration.zero);
      });
    }

    test('cihaz kilitliyken sayaç yeniden yazılmaz', () async {
      final before = store.items[StoreItem.attempts];
      store.locked = true;
      await expectLater(
        vault.remainingWait(),
        throwsA(VaultFailure.deviceLocked),
      );
      expect(store.items[StoreItem.attempts], before);
    });
  });

  group('B4 tek örnek', () {
    test('open aynı örneği döndürür', () async {
      final opened = await Future.wait([KeyVault.open(), KeyVault.open()]);
      expect(opened.first, same(opened.last));
      expect(await KeyVault.open(), same(opened.first));
    });

    test('20 eşzamanlı denemeden yalnızca 5\'i sınanır', () async {
      await unlock('0042');
      crypto.stretches = 0;
      final results = await Future.wait([
        for (var i = 0; i < 20; i++) vault.unlockWithPin(pin('1111')),
      ]);
      expect(results.whereType<WrongPin>(), hasLength(5));
      expect(crypto.stretches, 10);
    });
  });

  test('B5 toString değer yazmaz', () async {
    final record = VaultRecord.decode(vaultBytes(), testKnown);
    final content = SlotContent(
      isPrimary: true,
      key: Uint8List(32),
      companion: Uint8List(32),
    );
    final attempts = Attempts.none.failed(const Duration(milliseconds: 4711));
    for (final value in <Object>[
      own,
      own.diary,
      own.otherDiary!,
      Unlocked(own),
      record,
      record.slots.first,
      content,
      SlotNote.fresh(crypto),
      attempts,
      BiometricRead(BiometricOutcome.done, own.diary.bytes),
      (await vault.unlockWithBiometrics(promptText)),
    ]) {
      expect('$value', isNot(matches(r'\d')), reason: '${value.runtimeType}');
    }
    for (final failure in VaultFailure.values) {
      expect('$failure', 'VaultFailure.${failure.name}');
    }
  });

  group('B6 bayat oturum', () {
    test(
      'PIN kalktıktan sonra eski ikinci oturum kasayı değiştiremez',
      () async {
        await vault.removePin(own, currentPin: pin('0042'));
        final before = vaultBytes();
        for (final change in <Future<Object> Function()>[
          () => vault.setPin(other, pin('7777')),
          () => vault.setPin(other, pin('7777'), currentPin: pin('9999')),
          () => vault.setOtherPin(other, pin('7777')),
          () => vault.removePin(other, currentPin: pin('9999')),
          () => vault.removeOtherPin(other, currentPin: pin('9999')),
          () => vault.hasOtherPin(other),
          () => vault.enableBiometrics(other, promptText),
        ]) {
          await expectLater(change(), throwsA(VaultFailure.staleSession));
        }
        expect(vaultBytes(), before);
        expect((await vault.openWithoutPin())!.diary.bytes, own.diary.bytes);
      },
    );

    test('PIN yeniden kurulsa da eski oturum bayat kalır', () async {
      await vault.removePin(own, currentPin: pin('0042'));
      await vault.setPin(own, pin('0042'));
      await expectLater(
        vault.setOtherPin(other, pin('7777')),
        throwsA(VaultFailure.staleSession),
      );
    });

    test('ikinci PIN değişince ya da kalkınca eski oturumu bayatlar', () async {
      await vault.setOtherPin(own, pin('8888'), currentPin: pin('0042'));
      await expectLater(
        vault.setPin(other, pin('7777'), currentPin: pin('9999')),
        throwsA(VaultFailure.staleSession),
      );
      final second = await unlock('8888');
      await vault.removeOtherPin(own, currentPin: pin('0042'));
      await expectLater(
        vault.setPin(second, pin('7777'), currentPin: pin('8888')),
        throwsA(VaultFailure.staleSession),
      );
    });

    test('başka kasanın oturumu reddedilir', () async {
      final old = own;
      await start(withOther: true);
      await expectLater(
        vault.setPin(old, pin('7777'), currentPin: pin('0042')),
        throwsA(VaultFailure.staleSession),
      );
    });

    test('kendi değişikliği oturumu bayatlatmaz', () async {
      await vault.setPin(own, pin('1212'), currentPin: pin('0042'));
      await vault.setPin(other, pin('3434'), currentPin: pin('9999'));
      expect(await vault.hasOtherPin(own), isTrue);
      expect(await vault.hasOtherPin(other), isFalse);
    });
  });

  group('B7 PIN kaldırma ve biyometri', () {
    test('kasa yazılamazsa PIN de biyometri de kalır', () async {
      await vault.enableBiometrics(own, promptText);
      store.failNextWrite = StoreItem.vault;
      await expectLater(
        vault.removePin(own, currentPin: pin('0042')),
        throwsA(VaultFailure.storage),
      );
      expect(store.biometricItem, isNotNull);
      expect(await vault.openWithoutPin(), isNull);
      final result = await vault.unlockWithBiometrics(promptText);
      expect(result.outcome, BiometricOutcome.done);
    });

    test(
      'biyometri silinemezse kayıt açmaz, yeni PIN\'le de canlanmaz',
      () async {
        await vault.enableBiometrics(own, promptText);
        store.failBiometricDelete = true;
        expect(
          await vault.removePin(own, currentPin: pin('0042')),
          isA<ChangeDone>(),
        );
        expect(store.biometricItem, isNotNull);
        final result = await vault.unlockWithBiometrics(promptText);
        expect(result, (outcome: BiometricOutcome.unavailable, session: null));

        await expectLater(
          vault.setPin(own, pin('0042')),
          throwsA(VaultFailure.storage),
        );
        expect(await vault.openWithoutPin(), isNotNull);

        store.failBiometricDelete = false;
        expect(await vault.setPin(own, pin('0042')), isA<ChangeDone>());
        expect(store.biometricItem, isNull);
      },
    );
  });
}

/// Açılan düz baytları tutar, sıfırlandıklarını görmek için.
final class _TrackingCrypto extends CountingCrypto {
  _TrackingCrypto(CountingCrypto inner) : super(inner.sodium);

  final opened = <Uint8List>[];

  @override
  Uint8List? open(
    Uint8List cipherText, {
    required SecureKey key,
    required Uint8List nonce,
    required Uint8List header,
  }) {
    final bytes = super.open(
      cipherText,
      key: key,
      nonce: nonce,
      header: header,
    );
    if (bytes != null) opened.add(bytes);
    return bytes;
  }
}
