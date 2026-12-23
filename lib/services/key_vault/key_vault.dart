import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:regula/services/key_vault/lockout.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:regula/services/key_vault/vault_record.dart';
import 'package:sodium/sodium_sumo.dart';

/// Bir günlüğün kasadaki anahtarı. Veritabanını doğrudan açmaz, onun yanındaki
/// mühürlü anahtarı açar (`docs/session.md`). [slot] (0 veya 1) kurulumda
/// rastgele seçilir ve hangi veritabanı dosyasının açılacağını söyler.
///
/// Kayıt türü değildir, çünkü onun `toString` çıktısı anahtarı yazardı.
final class DiaryKey {
  const DiaryKey(this.slot, this.bytes);

  final int slot;
  final Uint8List bytes;
}

/// Açık günlük. İş bitince [close] çağrılır, anahtar baytları sıfırlanır.
final class VaultSession {
  VaultSession._(this._slot, this._content, this._epoch);

  final int _slot;
  final SlotContent _content;

  /// Yuva notundaki damga. Not okunamadıysa `null`: günlük yine açılır ama
  /// kasa değiştirilemez.
  final Uint8List? _epoch;
  bool _closed = false;

  /// Bir `await` sonrasında yeniden okunmalıdır. İşlem sürerken [close]
  /// çağrılırsa hata verir, böylece sıfırlanmış anahtar kasaya yazılmaz.
  SlotContent get _open =>
      _closed ? throw StateError('Oturum kapalı.') : _content;

  DiaryKey get diary => DiaryKey(_slot, _open.key);

  /// Yalnızca asıl günlükte doludur. İki veritabanı dosyasını oluşturmak ve
  /// eksik olanı tamamlamak içindir.
  DiaryKey? get otherDiary =>
      isPrimary ? DiaryKey(1 - _slot, _open.companion) : null;

  bool get isPrimary => _open.isPrimary;

  void close() {
    if (_closed) return;
    _closed = true;
    _content.dispose();
  }
}

sealed class UnlockResult {
  const UnlockResult();
}

final class Unlocked extends UnlockResult {
  const Unlocked(this.session);
  final VaultSession session;
}

/// PIN hiçbir yuvayı açmadı. [wait] sıfır olabilir.
final class WrongPin extends UnlockResult {
  const WrongPin(this.wait);
  final Duration wait;
}

/// Bekleme sürüyor. PIN denenmedi, sayaç artmadı.
final class MustWait extends UnlockResult {
  const MustWait(this.remaining);
  final Duration remaining;
}

/// PIN kurma, değiştirme ve kaldırmanın sonucu.
sealed class VaultChange {
  const VaultChange();
}

final class ChangeDone extends VaultChange {
  const ChangeDone();
}

/// Neden bildirmez: şimdiki PIN'in aynısı, öteki günlüğün PIN'i ve bu
/// oturumda yapılamayan işlem aynı sonucu verir. Arayüz tek ve genel bir
/// metin gösterir. [wait] sıfır olabilir.
final class ChangeNotAccepted extends VaultChange {
  const ChangeNotAccepted(this.wait);
  final Duration wait;
}

/// Şimdiki PIN yanlış. [wait] sıfır olabilir.
final class WrongCurrentPin extends VaultChange {
  const WrongCurrentPin(this.wait);
  final Duration wait;
}

/// Bekleme sürüyor. Hiçbir PIN denenmedi, sayaç artmadı.
final class ChangeMustWait extends VaultChange {
  const ChangeMustWait(this.remaining);
  final Duration remaining;
}

/// Veritabanı anahtarlarını üretir ve korur. Tasarım: `docs/key-vault.md`.
final class KeyVault {
  KeyVault._(this._store, this._crypto, this._kdf, this._known);

  /// Uygulama yalnızca [open] kullanır. İki örnek aynı depoda çalışırsa
  /// işlemler sıraya girmez ve sayaç atlatılabilir.
  @visibleForTesting
  KeyVault.forTesting({
    required SecureStore store,
    required VaultCrypto crypto,
    KdfParams kdf = KdfParams.standard,
    List<KdfParams> known = KdfParams.known,
  }) : this._(store, crypto, kdf, known);

  static Future<KeyVault>? _instance;

  /// Süreçteki tek örnek.
  static Future<KeyVault> open() => _instance ??= _create();

  static Future<KeyVault> _create() async {
    try {
      return KeyVault._(
        const PlatformSecureStore(),
        await VaultCrypto.load(),
        KdfParams.standard,
        KdfParams.known,
      );
    } on Object {
      _instance = null;
      rethrow;
    }
  }

  static const _pinContext = 'regula/vault/pin/v1';
  static const _otherContext = 'regula/vault/other/v1';
  static const _deviceContext = 'regula/vault/device/v1';

  final SecureStore _store;
  final VaultCrypto _crypto;

  /// Yalnızca yeni kasada kullanılır. Var olan kasa kendi ayarını korur.
  final KdfParams _kdf;
  final List<KdfParams> _known;

  Future<void> _last = Future.value();

  /// İşlemler sıraya girer. Yoksa eşzamanlı iki deneme sayacı atlatırdı.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Her açılışta ilk çağrılan işlem. Kasa yoksa iki yuvayı da kurar.
  ///
  /// [appDataExists]: diskte bu uygulamanın veritabanı dosyası var mı.
  /// `true` iken kasa hiçbir şeyi silmez ve yeni anahtar üretmez.
  Future<({bool created, bool pinRequired})> prepare({
    required bool appDataExists,
  }) => _exclusive(() async {
    // Cihaz kilitliyse okuma hata verir ve buradan öteye geçilmez.
    var bytes = await _store.read(StoreItem.vault);
    final marked = await _store.hasInstallMarker();
    if (bytes != null && !marked && !appDataExists) {
      // Önceki kurulumdan kalma kayıt. İşaret kasadan önce yazıldığı için
      // yaşayan bir kasanın işareti hep vardır.
      await _store.delete(StoreItem.vault);
      bytes = null;
    }
    if (bytes != null) {
      if (!marked) await _store.writeInstallMarker();
      return (created: false, pinRequired: _decode(bytes).pinSet);
    }
    if (appDataExists) throw VaultFailure.missing;

    await _store.deleteBiometric();
    await _store.delete(StoreItem.attempts);
    await _store.writeInstallMarker();
    await _writeAttempts(Attempts.none);
    await _write(_newRecord());
    return (created: true, pinRequired: false);
  });

  /// PIN kurulu değilken açar. Kuruluysa `null`.
  Future<VaultSession?> openWithoutPin() => _exclusive(() async {
    final record = await _read();
    if (record.pinSet) return null;
    final key = _deviceKey(record.deviceSecret);
    try {
      return _firstOpen(record, [key, key]) ?? (throw VaultFailure.damaged);
    } finally {
      key.dispose();
    }
  });

  /// İki yuvayı da dener. Süre ve sonuç hangi yuvanın açıldığını ya da
  /// ikinci PIN'in kurulu olup olmadığını belli etmez.
  ///
  /// [pin] kopyalanır ve sıfırlanır.
  Future<UnlockResult> unlockWithPin(Uint8List pin) =>
      _withPins(pin, null, (secret, _) async {
        final record = await _read();
        final uptime = await _store.uptime();
        final before = await _readAttempts(uptime);
        final remaining = before.remaining(uptime);
        if (remaining > Duration.zero) return MustWait(remaining);

        // Önce yazılır. Uygulama deneme sırasında kapatılırsa da sayılır.
        final after = before.failed(uptime);
        await _writeAttempts(after);

        VaultSession? session;
        try {
          session = await _tryPin(record, secret);
          if (session == null) return WrongPin(waitAfter(after.failures));
          await _writeAttempts(Attempts.none);
          return Unlocked(session);
        } on Object {
          // PIN sınanamadı ya da doğru PIN'in sayacı sıfırlanamadı. Günlük
          // açılmaz, deneme yanlış sayılmaz.
          session?.close();
          await _restoreAttempts(before);
          rethrow;
        }
      });

  /// Süren bekleme, yoksa sıfır.
  Future<Duration> remainingWait() => _exclusive(() async {
    await _read();
    final uptime = await _store.uptime();
    return (await _readAttempts(uptime)).remaining(uptime);
  });

  /// Açık günlüğün PIN'ini kurar veya değiştirir. Veritabanı anahtarı aynı
  /// kalır, yalnızca yeniden sarılır.
  ///
  /// PIN kuruluysa [currentPin] gerekir: açık günlüğün şimdiki PIN'i. Yanlış
  /// şimdiki PIN ve sınanan her yeni PIN kilit ekranıyla aynı sayaca yazılır.
  /// Değişiklik başarılı olsa da sayılır ve sayaç sıfırlanmaz. Yoksa bu
  /// işlem, öteki PIN'i beklemesiz arama aracı olurdu.
  Future<VaultChange> setPin(
    VaultSession session,
    Uint8List pin, {
    Uint8List? currentPin,
  }) => _changePin(session, pin, currentPin, other: false);

  /// Öteki günlüğün PIN'ini kurar veya değiştirir. PIN kurulu değilken
  /// çalışmaz. Değiştirirken [currentPin] gerekir: açık günlüğün PIN'i.
  ///
  /// İkinci günlükten çağrılınca sonuç, süre ve [hasOtherPin] yanıtı aynıdır
  /// ama asıl günlüğe dokunulmaz ve kurulan PIN hiçbir günlüğü açmaz.
  Future<VaultChange> setOtherPin(
    VaultSession session,
    Uint8List pin, {
    Uint8List? currentPin,
  }) => _changePin(session, pin, currentPin, other: true);

  Future<VaultChange> _changePin(
    VaultSession session,
    Uint8List pin,
    Uint8List? currentPin, {
    required bool other,
  }) => _withPins(pin, currentPin, (secret, current) async {
    final record = await _read();
    final note = _freshNote(record, session);
    if (!record.pinSet) {
      if (other) return const ChangeNotAccepted(Duration.zero);
      return _setFirstPin(record, session, note, secret);
    }
    if (current == null && (!other || note.otherPin)) {
      throw ArgumentError('Şimdiki PIN gerekli.');
    }

    return _counted(record, session, current, newPin: secret, note: note, (
      wait,
      taken,
    ) async {
      final salt = _crypto.randomBytes(VaultCrypto.saltLength);
      // İkinci günlükte kurulan PIN yuva açmaz, doğrulayıcısı nota yazılır.
      final decoyNote = other && !session.isPrimary;
      final slot = other && !decoyNote ? 1 - session._slot : session._slot;
      // Ayar kasadakiyle aynı kalır. Tek yuvayı yükseltmek iki kaydı
      // birbirinden ayırırdı.
      final kdf = record.slots[slot].kdf;
      final key = await _pinKey(
        secret,
        kdf,
        salt,
        record.deviceSecret,
        decoyNote ? _otherContext : _pinContext,
      );
      try {
        if (taken) return ChangeNotAccepted(wait);
        final content = session._open;
        final own = record.slots[session._slot];
        if (!other) {
          await _write(
            record.copyWith(
              slots: {
                slot: SlotRecord.seal(
                  _crypto,
                  slot: slot,
                  kdf: kdf,
                  salt: salt,
                  content: content,
                  key: key,
                  note: note,
                ),
              },
            ),
          );
        } else {
          final newNote = SlotNote(
            otherPin: true,
            epoch: note.epoch,
            salt: decoyNote ? salt : note.salt,
            verifier: decoyNote ? key.extractBytes() : note.verifier,
          );
          await _write(
            record.copyWith(
              slots: {
                session._slot: own.withNote(
                  _crypto,
                  session._slot,
                  content,
                  newNote,
                ),
                if (!decoyNote)
                  slot: _sealOther(record, slot, content, kdf, salt, key),
              },
            ),
          );
        }
        return const ChangeDone();
      } finally {
        key.dispose();
      }
    });
  });

  Future<VaultChange> _setFirstPin(
    VaultRecord record,
    VaultSession session,
    SlotNote note,
    SecureKey secret,
  ) async {
    // [removePin] silememiş olabilir. Eski kayıt yeni PIN'le canlanmamalı.
    await _store.deleteBiometric();
    final slot = session._slot;
    final kdf = record.slots[slot].kdf;
    final salt = _crypto.randomBytes(VaultCrypto.saltLength);
    final key = await _pinKey(
      secret,
      kdf,
      salt,
      record.deviceSecret,
      _pinContext,
    );
    try {
      await _write(
        record.copyWith(
          pinSet: true,
          slots: {
            slot: SlotRecord.seal(
              _crypto,
              slot: slot,
              kdf: kdf,
              salt: salt,
              content: session._open,
              key: key,
              note: note,
            ),
          },
        ),
      );
    } finally {
      key.dispose();
    }
    return const ChangeDone();
  }

  /// Kilidi kaldırır. Öteki günlüğün PIN'i ve biyometri de kalkar, çünkü
  /// uygulama artık PIN sormadan asıl günlüğü açar. İkinci günlükte
  /// [ChangeNotAccepted] döner.
  Future<VaultChange> removePin(
    VaultSession session, {
    required Uint8List currentPin,
  }) => _withPins(currentPin, null, (current, _) async {
    final record = await _read();
    _freshNote(record, session);
    if (!record.pinSet) return const ChangeDone();

    final result = await _counted(record, session, current, (_, _) async {
      final content = session._open;
      if (!content.isPrimary) return const ChangeNotAccepted(Duration.zero);
      final slot = session._slot;
      final key = _deviceKey(record.deviceSecret);
      try {
        await _write(
          record.copyWith(
            pinSet: false,
            slots: {
              slot: SlotRecord.seal(
                _crypto,
                slot: slot,
                kdf: record.slots[slot].kdf,
                salt: _crypto.randomBytes(VaultCrypto.saltLength),
                content: content,
                key: key,
                note: _withoutOther(_freshNote(record, session)),
              ),
              1 - slot: _sealShut(1 - slot, content, record.slots[slot].kdf),
            },
          ),
        );
      } finally {
        key.dispose();
      }
      return const ChangeDone();
    });

    if (result is ChangeDone) {
      try {
        await _store.deleteBiometric();
      } on VaultFailure {
        // PIN kalktı. Kayıt PIN yokken açmaz, ilk PIN kurulurken silinir.
      }
    }
    return result;
  });

  /// Öteki günlüğün PIN'ini kaldırır. İkinci günlükte yalnızca oradan
  /// kurulmuş olanı kaldırır, sonuç aynıdır.
  Future<VaultChange> removeOtherPin(
    VaultSession session, {
    required Uint8List currentPin,
  }) => _withPins(currentPin, null, (current, _) async {
    final record = await _read();
    final note = _freshNote(record, session);
    if (!record.pinSet) return const ChangeDone();
    return _counted(record, session, current, (_, _) async {
      final content = session._open;
      final slot = session._slot;
      final own = record.slots[slot];
      await _write(
        record.copyWith(
          slots: {
            slot: own.withNote(_crypto, slot, content, _withoutOther(note)),
            if (content.isPrimary)
              1 - slot: _sealShut(1 - slot, content, own.kdf),
          },
        ),
      );
      return const ChangeDone();
    });
  });

  /// Bu oturumdan kurulmuş ikinci PIN var mı. İkinci günlük, asıl günlüğün
  /// varlığını buradan öğrenemez.
  Future<bool> hasOtherPin(VaultSession session) =>
      _exclusive(() async => _freshNote(await _read(), session).otherPin);

  Future<BiometricState> biometricState() => _exclusive(_store.biometricState);

  /// Yalnızca asıl günlükte ve PIN kuruluyken çalışır.
  Future<BiometricOutcome> enableBiometrics(
    VaultSession session,
    BiometricPromptText text,
  ) => _exclusive(() async {
    final record = await _read();
    _freshNote(record, session);
    final content = session._open;
    if (!content.isPrimary || !record.pinSet) {
      return BiometricOutcome.unavailable;
    }
    return _store.writeBiometric(content.bytes, text);
  });

  Future<void> disableBiometrics(VaultSession session) => _exclusive(() async {
    if (session.isPrimary) await _store.deleteBiometric();
  });

  /// Oturum yalnızca sonuç [BiometricOutcome.done] ise doludur. Yanlış PIN
  /// sayacına bakmaz ve onu sıfırlamaz. Nedeni: `docs/key-vault.md`, Bekleme.
  Future<({BiometricOutcome outcome, VaultSession? session})>
  unlockWithBiometrics(BiometricPromptText text) => _exclusive(() async {
    final record = await _read();
    if (!record.pinSet) {
      return (outcome: BiometricOutcome.unavailable, session: null);
    }
    final read = await _store.readBiometric(text);
    final outcome = read.outcome;
    if (outcome == BiometricOutcome.done) {
      final content = SlotContent.tryParse(read.bytes);
      if (content != null && content.isPrimary) {
        for (var slot = 0; slot < 2; slot++) {
          final note = record.slots[slot].readNote(_crypto, slot, content);
          if (note != null) {
            return (
              outcome: outcome,
              session: VaultSession._(slot, content, note.epoch),
            );
          }
        }
      }
      content?.dispose();
    } else if (outcome != BiometricOutcome.invalidated) {
      return (outcome: outcome, session: null);
    }
    // Kayıt geçersiz ya da bu kasaya ait değil.
    await _store.deleteBiometric();
    return (outcome: BiometricOutcome.invalidated, session: null);
  });

  // İç işler.

  Future<T> _withPins<T>(
    Uint8List first,
    Uint8List? second,
    Future<T> Function(SecureKey first, SecureKey? second) action,
  ) {
    if (first.isEmpty || (second?.isEmpty ?? false)) {
      throw ArgumentError('PIN boş olamaz.');
    }
    final a = _crypto.takeSecret(first);
    final b = second == null ? null : _crypto.takeSecret(second);
    return _exclusive(() => action(a, b)).whenComplete(() {
      a.dispose();
      b?.dispose();
    });
  }

  /// [current] ile oturumun yuvasını açar, [newPin] varsa onu sınar, sonra
  /// [action] çalışır. Denemeyi kilit ekranının sayacına önceden yazar.
  ///
  /// [newPin] sınandıysa sayılı kalır: değişiklik başarılı olsa da, kasa
  /// yazılamasa da, oturum arada kapansa da. Sonuç o yollarda da tahminin
  /// doğru olup olmadığını belli eder. [newPin] yoksa doğru şimdiki PIN'den
  /// sonra geri alınır. PIN sınanamadan çıkan hata sayılmaz.
  Future<VaultChange> _counted(
    VaultRecord record,
    VaultSession session,
    SecureKey? current,
    Future<VaultChange> Function(Duration wait, bool taken) action, {
    SecureKey? newPin,
    SlotNote? note,
  }) async {
    final uptime = await _store.uptime();
    final before = await _readAttempts(uptime);
    final remaining = before.remaining(uptime);
    if (remaining > Duration.zero) return ChangeMustWait(remaining);

    final after = before.failed(uptime);
    final wait = waitAfter(after.failures);
    await _writeAttempts(after);
    var tested = false;
    final VaultChange result;
    try {
      if (current != null && !await _opensOwnSlot(record, session, current)) {
        return WrongCurrentPin(wait);
      }
      var taken = false;
      if (newPin != null) {
        taken = await _isTaken(record, session, note!, newPin);
        tested = true;
      }
      result = await action(wait, taken);
    } on Object {
      if (!tested) await _restoreAttempts(before);
      rethrow;
    }
    if (!tested) await _restoreAttempts(before);
    return result;
  }

  Future<bool> _opensOwnSlot(
    VaultRecord record,
    VaultSession session,
    SecureKey pin,
  ) async {
    final slot = record.slots[session._slot];
    final key = await _pinKey(
      pin,
      slot.kdf,
      slot.salt,
      record.deviceSecret,
      _pinContext,
    );
    try {
      final content = slot.open(_crypto, session._slot, key);
      content?.dispose();
      return content != null;
    } finally {
      key.dispose();
    }
  }

  /// [pin] bir yuvayı açıyor mu ya da ikinci günlükten kurulmuş PIN mi. Her
  /// oturumda üç türetme yapar.
  Future<bool> _isTaken(
    VaultRecord record,
    VaultSession session,
    SlotNote note,
    SecureKey pin,
  ) async {
    final open = await _tryPin(record, pin);
    open?.close();
    final key = await _pinKey(
      pin,
      record.slots[session._slot].kdf,
      note.salt,
      record.deviceSecret,
      _otherContext,
    );
    try {
      final matches = key.runUnlockedSync(
        (bytes) => _crypto.same(bytes, note.verifier),
      );
      return open != null || (note.otherPin && matches);
    } finally {
      key.dispose();
    }
  }

  /// Oturum güncel kasaya ait değilse [VaultFailure.staleSession].
  SlotNote _freshNote(VaultRecord record, VaultSession session) {
    final content = session._open;
    final epoch = session._epoch;
    if (epoch == null) throw VaultFailure.damaged;
    final slot = session._slot;
    final note = record.slots[slot].readNote(_crypto, slot, content);
    if (note == null || !_crypto.same(note.epoch, epoch)) {
      throw VaultFailure.staleSession;
    }
    return note;
  }

  VaultRecord _decode(Uint8List bytes) => VaultRecord.decode(bytes, _known);

  Future<VaultRecord> _read() async => _decode(
    await _store.read(StoreItem.vault) ?? (throw VaultFailure.missing),
  );

  Future<void> _write(VaultRecord record) =>
      _store.write(StoreItem.vault, record.encode());

  /// Yalnızca kasa varken çağrılır. Kasa kurulurken sayaç da yazıldığı için
  /// eksik kayıt, silinmiş demektir.
  Future<Attempts> _readAttempts(Duration uptime) async {
    Uint8List? bytes;
    try {
      bytes = await _store.read(StoreItem.attempts);
    } on VaultFailure catch (failure) {
      if (failure != VaultFailure.damaged) rethrow;
    }
    final attempts = Attempts.tryDecode(bytes);
    if (attempts != null) return attempts;
    final longest = Attempts.unreadable(uptime);
    await _writeAttempts(longest);
    return longest;
  }

  Future<void> _writeAttempts(Attempts attempts) =>
      _store.write(StoreItem.attempts, attempts.encode());

  Future<void> _restoreAttempts(Attempts before) async {
    try {
      await _writeAttempts(before);
    } on VaultFailure {
      // Deneme sayılmış kalır. Asıl sonuç ya da hata bildirilir.
    }
  }

  VaultRecord _newRecord() {
    final keys = [
      for (var i = 0; i < 2; i++) _crypto.randomBytes(VaultCrypto.keyLength),
    ];
    final primary = _crypto.randomBytes(1)[0] & 1;
    final deviceSecret = _crypto.randomBytes(VaultCrypto.keyLength);
    final content = SlotContent(
      isPrimary: true,
      key: keys[primary],
      companion: keys[1 - primary],
    );
    final key = _deviceKey(deviceSecret);
    try {
      final own = SlotRecord.seal(
        _crypto,
        slot: primary,
        kdf: _kdf,
        salt: _crypto.randomBytes(VaultCrypto.saltLength),
        content: content,
        key: key,
        note: SlotNote.fresh(_crypto),
      );
      final shut = _sealShut(1 - primary, content, _kdf);
      return VaultRecord(
        pinSet: false,
        deviceSecret: deviceSecret,
        slots: primary == 0 ? [own, shut] : [shut, own],
      );
    } finally {
      key.dispose();
      content.dispose();
      keys.forEach(wipe);
    }
  }

  SlotNote _withoutOther(SlotNote note) => SlotNote(
    otherPin: false,
    epoch: note.epoch,
    salt: _crypto.randomBytes(VaultCrypto.saltLength),
    verifier: _crypto.randomBytes(VaultCrypto.keyLength),
  );

  /// Öteki yuvayı yeni notla kapatır. Yeni damga, o günlükte açık kalmış eski
  /// oturumların kasayı değiştirmesini engeller.
  SlotRecord _sealOther(
    VaultRecord record,
    int slot,
    SlotContent primary,
    KdfParams kdf,
    Uint8List salt,
    SecureKey key,
  ) {
    final content = _otherContent(primary);
    try {
      final old = record.slots[slot].readNote(_crypto, slot, content);
      final fresh = SlotNote.fresh(_crypto);
      return SlotRecord.seal(
        _crypto,
        slot: slot,
        kdf: kdf,
        salt: salt,
        content: content,
        key: key,
        // İkinci günlükten bakınca durum aynı kalsın diye korunur.
        note: old == null
            ? fresh
            : SlotNote(
                otherPin: old.otherPin,
                epoch: fresh.epoch,
                salt: old.salt,
                verifier: old.verifier,
              ),
      );
    } finally {
      content.dispose();
    }
  }

  SlotContent _otherContent(SlotContent primary) => SlotContent(
    isPrimary: false,
    key: primary.companion,
    companion: _crypto.randomBytes(VaultCrypto.keyLength),
  );

  /// Öteki yuvayı saklanmayan rastgele bir anahtarla kapatır. Kayıt, PIN'li
  /// yuvadan ayırt edilemez. Anahtarı asıl günlük zaten bilir.
  SlotRecord _sealShut(int slot, SlotContent primary, KdfParams kdf) {
    final content = _otherContent(primary);
    final key = _crypto.randomKey();
    try {
      return SlotRecord.seal(
        _crypto,
        slot: slot,
        kdf: kdf,
        salt: _crypto.randomBytes(VaultCrypto.saltLength),
        content: content,
        key: key,
        note: SlotNote.fresh(_crypto),
      );
    } finally {
      key.dispose();
      content.dispose();
    }
  }

  SecureKey _deviceKey(Uint8List deviceSecret) {
    final secret = _crypto.takeSecret(Uint8List.fromList(deviceSecret));
    try {
      return _crypto.combine(secret, Uint8List(0), _deviceContext);
    } finally {
      secret.dispose();
    }
  }

  Future<SecureKey> _pinKey(
    SecureKey pin,
    KdfParams kdf,
    Uint8List salt,
    Uint8List deviceSecret,
    String context,
  ) async {
    final stretched = await _crypto.stretch(pin, kdf, salt);
    try {
      return _crypto.combine(stretched, deviceSecret, context);
    } finally {
      stretched.dispose();
    }
  }

  /// Her zaman iki türetme yapar.
  Future<VaultSession?> _tryPin(VaultRecord record, SecureKey pin) async {
    final keys = await Future.wait([
      for (final slot in record.slots)
        _pinKey(pin, slot.kdf, slot.salt, record.deviceSecret, _pinContext),
    ], cleanUp: (key) => key.dispose());
    try {
      return _firstOpen(record, keys);
    } finally {
      for (final key in keys) {
        key.dispose();
      }
    }
  }

  /// İki yuva da denenir, ilk açılanda durulmaz.
  VaultSession? _firstOpen(VaultRecord record, List<SecureKey> keys) {
    final sessions = <VaultSession>[
      for (var slot = 0; slot < 2; slot++)
        if (record.slots[slot].open(_crypto, slot, keys[slot])
            case final content?)
          VaultSession._(
            slot,
            content,
            record.slots[slot].readNote(_crypto, slot, content)?.epoch,
          ),
    ];
    if (sessions.length > 1) {
      for (final session in sessions) {
        session.close();
      }
      throw VaultFailure.damaged;
    }
    return sessions.firstOrNull;
  }
}
