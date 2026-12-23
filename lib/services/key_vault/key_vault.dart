import 'dart:async';
import 'dart:typed_data';

import 'package:regula/services/key_vault/lockout.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:regula/services/key_vault/vault_record.dart';
import 'package:sodium/sodium_sumo.dart';

/// Bir günlüğün veritabanı anahtarı. [slot] (0 veya 1) kurulumda rastgele
/// seçilir ve hangi veritabanı dosyasının açılacağını söyler.
typedef DiaryKey = ({int slot, Uint8List bytes});

/// Açık günlük. İş bitince [close] çağrılır, anahtar baytları sıfırlanır.
final class VaultSession {
  VaultSession._(this._slot, this._content);

  final int _slot;
  final SlotContent _content;
  bool _closed = false;

  /// Bir `await` sonrasında yeniden okunmalıdır. İşlem sürerken [close]
  /// çağrılırsa hata verir, böylece sıfırlanmış anahtar kasaya yazılmaz.
  SlotContent get _open =>
      _closed ? throw StateError('Oturum kapalı.') : _content;

  DiaryKey get diary => (slot: _slot, bytes: _open.key);

  /// Yalnızca asıl günlükte doludur. İki veritabanı dosyasını oluşturmak ve
  /// eksik olanı tamamlamak içindir.
  DiaryKey? get otherDiary =>
      isPrimary ? (slot: 1 - _slot, bytes: _open.companion) : null;

  /// Biyometri ve ikinci PIN yalnızca asıl günlükte yönetilir.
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

/// [notAccepted] neden bildirmez: şimdiki PIN'in aynısı, öteki günlüğün PIN'i
/// ve bu oturumda yapılamayan işlem aynı sonucu verir. Arayüz tek ve genel
/// bir metin gösterir.
enum VaultChange { done, notAccepted }

/// Veritabanı anahtarlarını üretir ve korur. Tasarım: `docs/key-vault.md`.
final class KeyVault {
  KeyVault({
    required this._store,
    required this._crypto,
    this._kdf = KdfParams.standard,
  });

  static Future<KeyVault> open() async => KeyVault(
    store: const PlatformSecureStore(),
    crypto: await VaultCrypto.load(),
  );

  static const _pinContext = 'regula/vault/pin/v1';
  static const _deviceContext = 'regula/vault/device/v1';

  final SecureStore _store;
  final VaultCrypto _crypto;

  /// Yalnızca yeni kasada kullanılır. Var olan kasa kendi ayarını korur.
  final KdfParams _kdf;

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
      return (created: false, pinRequired: VaultRecord.decode(bytes).pinSet);
    }
    if (appDataExists) throw VaultFailure.missing;

    await _store.deleteBiometric();
    await _store.delete(StoreItem.attempts);
    await _store.writeInstallMarker();
    await _store.write(StoreItem.attempts, Attempts.none.encode());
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
      _withPin(pin, (secret) async {
        final before = await _readAttempts();
        final uptime = await _store.uptime();
        final remaining = before.remaining(uptime);
        if (remaining > Duration.zero) return MustWait(remaining);

        // Önce yazılır. Uygulama deneme sırasında kapatılırsa da sayılır.
        final after = before.failed(uptime);
        await _store.write(StoreItem.attempts, after.encode());

        final VaultSession? session;
        try {
          session = await _tryPin(await _read(), secret);
        } on Object {
          // PIN sınanamadı, deneme sayılmaz.
          await _store.write(StoreItem.attempts, before.encode());
          rethrow;
        }
        if (session == null) return WrongPin(waitAfter(after.failures));
        await _store.write(StoreItem.attempts, Attempts.none.encode());
        return Unlocked(session);
      });

  /// Süren bekleme, yoksa sıfır.
  Future<Duration> remainingWait() => _exclusive(
    () async => (await _readAttempts()).remaining(await _store.uptime()),
  );

  /// Açık günlüğün PIN'ini kurar veya değiştirir. Veritabanı anahtarı aynı
  /// kalır, yalnızca yeniden sarılır.
  Future<VaultChange> setPin(VaultSession session, Uint8List pin) =>
      _changePin(session, pin, other: false);

  /// Öteki günlüğün PIN'i. Yalnızca asıl günlükte ve PIN kuruluyken çalışır.
  Future<VaultChange> setOtherPin(VaultSession session, Uint8List pin) =>
      _changePin(session, pin, other: true);

  Future<VaultChange> _changePin(
    VaultSession session,
    Uint8List pin, {
    required bool other,
  }) => _withPin(pin, (secret) async {
    final record = await _read();
    if (other && !(session.isPrimary && record.pinSet)) {
      return VaultChange.notAccepted;
    }

    final slot = other ? 1 - session._slot : session._slot;
    final clash = await _tryPin(record, secret);
    final salt = _crypto.randomBytes(VaultCrypto.saltLength);
    // Ayar kasadakiyle aynı kalır. Tek yuvayı yükseltmek iki kaydı birbirinden
    // ayırırdı.
    final kdf = record.slots[slot].kdf;
    final key = await _pinKey(secret, kdf, salt, record.deviceSecret);
    try {
      if (clash != null) {
        clash.close();
        return VaultChange.notAccepted;
      }
      final content = session._open;
      final target = other ? _otherContent(content) : content;
      try {
        await _write(
          record.copyWith(
            pinSet: true,
            slots: {
              slot: SlotRecord.seal(
                _crypto,
                slot: slot,
                header: SlotRecord.header(kdf, salt),
                content: target,
                key: key,
                note: !other && _note(record, session),
              ),
              if (other)
                session._slot: record.slots[session._slot].withNote(
                  _crypto,
                  session._slot,
                  content,
                  note: true,
                ),
            },
          ),
        );
      } finally {
        if (other) target.dispose();
      }
      return VaultChange.done;
    } finally {
      key.dispose();
    }
  });

  /// Kilidi kaldırır. Öteki günlüğün PIN'i ve biyometri de kalkar, çünkü
  /// uygulama artık PIN sormadan asıl günlüğü açar. Yalnızca asıl günlükte
  /// çalışır.
  Future<VaultChange> removePin(VaultSession session) => _exclusive(() async {
    final record = await _read();
    if (!session.isPrimary) return VaultChange.notAccepted;
    if (!record.pinSet) return VaultChange.done;

    await _store.deleteBiometric();
    final content = session._open;
    final key = _deviceKey(record.deviceSecret);
    try {
      await _write(
        record.copyWith(
          pinSet: false,
          slots: {
            session._slot: _seal(
              session._slot,
              content,
              key,
              record.slots[session._slot].kdf,
            ),
            1 - session._slot: _sealShut(1 - session._slot, content, record),
          },
        ),
      );
    } finally {
      key.dispose();
    }
    return VaultChange.done;
  });

  Future<VaultChange> removeOtherPin(VaultSession session) =>
      _exclusive(() async {
        final record = await _read();
        final content = session._open;
        if (!content.isPrimary) return VaultChange.notAccepted;
        await _write(
          record.copyWith(
            slots: {
              session._slot: record.slots[session._slot].withNote(
                _crypto,
                session._slot,
                content,
                note: false,
              ),
              1 - session._slot: _sealShut(1 - session._slot, content, record),
            },
          ),
        );
        return VaultChange.done;
      });

  /// Yalnızca asıl günlükte doğru yanıt verir, ötekinde hep `false`.
  Future<bool> hasOtherPin(VaultSession session) =>
      _exclusive(() async => _note(await _read(), session));

  Future<BiometricState> biometricState() => _exclusive(_store.biometricState);

  /// Yalnızca asıl günlükte ve PIN kuruluyken çalışır.
  Future<BiometricOutcome> enableBiometrics(
    VaultSession session,
    BiometricPromptText text,
  ) => _exclusive(() async {
    final record = await _read();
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
  /// sayacına dokunmaz.
  Future<({BiometricOutcome outcome, VaultSession? session})>
  unlockWithBiometrics(BiometricPromptText text) => _exclusive(() async {
    final record = await _read();
    if (!record.pinSet) {
      return (outcome: BiometricOutcome.unavailable, session: null);
    }
    final (outcome, bytes) = await _store.readBiometric(text);
    if (outcome == BiometricOutcome.done) {
      final content = SlotContent.tryParse(bytes);
      if (content != null && content.isPrimary) {
        for (var slot = 0; slot < 2; slot++) {
          if (record.slots[slot].readNote(_crypto, slot, content) != null) {
            return (outcome: outcome, session: VaultSession._(slot, content));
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

  Future<T> _withPin<T>(
    Uint8List pin,
    Future<T> Function(SecureKey secret) action,
  ) {
    if (pin.isEmpty) throw ArgumentError('PIN boş olamaz.');
    final secret = _crypto.takeSecret(pin);
    return _exclusive(() => action(secret)).whenComplete(secret.dispose);
  }

  Future<VaultRecord> _read() async => VaultRecord.decode(
    await _store.read(StoreItem.vault) ?? (throw VaultFailure.missing),
  );

  Future<void> _write(VaultRecord record) =>
      _store.write(StoreItem.vault, record.encode());

  Future<Attempts> _readAttempts() async {
    final bytes = await _store.read(StoreItem.attempts);
    return bytes == null ? Attempts.none : Attempts.decode(bytes);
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
      final own = _seal(primary, content, key, _kdf);
      // Öteki yuva için geçici olarak aynı kayıt konur, hemen değiştirilir.
      final draft = VaultRecord(
        pinSet: false,
        deviceSecret: deviceSecret,
        slots: [own, own],
      );
      return draft.copyWith(
        slots: {1 - primary: _sealShut(1 - primary, content, draft)},
      );
    } finally {
      key.dispose();
      content.dispose();
      keys.forEach(wipe);
    }
  }

  SlotContent _otherContent(SlotContent primary) => SlotContent(
    isPrimary: false,
    key: primary.companion,
    companion: _crypto.randomBytes(VaultCrypto.keyLength),
  );

  SlotRecord _seal(
    int slot,
    SlotContent content,
    SecureKey key,
    KdfParams kdf,
  ) => SlotRecord.seal(
    _crypto,
    slot: slot,
    header: SlotRecord.header(kdf, _crypto.randomBytes(VaultCrypto.saltLength)),
    content: content,
    key: key,
    note: false,
  );

  /// Öteki yuvayı saklanmayan rastgele bir anahtarla kapatır. Kayıt, PIN'li
  /// yuvadan ayırt edilemez. Anahtarı asıl günlük zaten bilir.
  SlotRecord _sealShut(int slot, SlotContent primary, VaultRecord record) {
    final content = _otherContent(primary);
    final key = _crypto.randomKey();
    try {
      return _seal(slot, content, key, record.slots[slot].kdf);
    } finally {
      key.dispose();
      content.dispose();
    }
  }

  bool _note(VaultRecord record, VaultSession session) =>
      record.slots[session._slot].readNote(
        _crypto,
        session._slot,
        session._open,
      ) ??
      (throw VaultFailure.damaged);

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
  ) async {
    final stretched = await _crypto.stretch(pin, kdf, salt);
    try {
      return _crypto.combine(stretched, deviceSecret, _pinContext);
    } finally {
      stretched.dispose();
    }
  }

  /// Her zaman iki türetme yapar.
  Future<VaultSession?> _tryPin(VaultRecord record, SecureKey pin) async {
    final keys = await Future.wait([
      for (final slot in record.slots)
        _pinKey(pin, slot.kdf, slot.salt, record.deviceSecret),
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
          VaultSession._(slot, content),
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
