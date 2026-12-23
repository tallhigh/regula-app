import 'dart:typed_data';

import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:sodium/sodium_sumo.dart';

/// Argon2id ayarı. Yuva kaydında saklanır, böylece sonradan yükseltilebilir.
final class KdfParams {
  const KdfParams({required this.passes, required this.memoryKiB});

  /// OWASP alt sınırı 19 MiB ve 2 turdur (paralellik 1).
  static const standard = KdfParams(passes: 3, memoryKiB: 64 * 1024);

  /// Kasanın kabul ettiği ayarlar. Kayıttan gelen başka bir değer bozuk
  /// sayılır, yoksa bozuk kayıt terabaytlarca bellek isteyebilirdi. Varsayılan
  /// yükseltilince eskisi burada kalır.
  static const known = [standard];

  final int passes;
  final int memoryKiB;

  @override
  bool operator ==(Object other) =>
      other is KdfParams &&
      other.passes == passes &&
      other.memoryKiB == memoryKiB;

  @override
  int get hashCode => Object.hash(passes, memoryKiB);
}

/// libsodium üzerine ince katman. Burada kripto yazılmaz, yalnızca çağrılır.
class VaultCrypto {
  VaultCrypto(this._sodium);

  static Future<VaultCrypto> load() async =>
      VaultCrypto(await SodiumSumoInit.init());

  static const keyLength = 32;
  static const saltLength = 16;
  static const nonceLength = 24;
  static const tagLength = 16;

  final SodiumSumo _sodium;

  Uint8List randomBytes(int length) => _sodium.randombytes.buf(length);

  /// Süresi içeriğe bağlı değildir.
  bool same(Uint8List a, Uint8List b) => _sodium.memcmp(a, b);

  SecureKey randomKey() => _sodium.secureRandom(keyLength);

  /// [bytes] kilitli belleğe kopyalanır ve sıfırlanır.
  SecureKey takeSecret(Uint8List bytes) {
    try {
      return _sodium.secureCopy(bytes);
    } finally {
      wipe(bytes);
    }
  }

  /// Argon2id (sürüm 1.3, paralellik 1). Arayüzü durdurmamak için ayrı
  /// isolate'te çalışır.
  Future<SecureKey> stretch(
    SecureKey pin,
    KdfParams params,
    Uint8List salt,
  ) async {
    final sodium = _sodium;
    final passes = params.passes;
    final memory = params.memoryKiB * 1024;
    try {
      return await sodium.runIsolated((keys, _) {
        return keys.single.runUnlockedSync(
          (bytes) => sodium.crypto.pwhash.callRaw(
            outLen: keyLength,
            password: Int8List.sublistView(bytes),
            salt: salt,
            opsLimit: passes,
            memLimit: memory,
            alg: CryptoPwhashAlgorithm.argon2id13,
          ),
        );
      }, secureKeys: [pin]);
    } on SodiumException {
      // Yalnızca bellek yetmezse olur. Yanlış PIN ile karışmamalı.
      throw VaultFailure.storage;
    }
  }

  /// HKDF-SHA256: [secret] ile cihaz sırrını [context] için tek anahtara
  /// indirir.
  SecureKey combine(SecureKey secret, Uint8List deviceSecret, String context) {
    final hkdf = _sodium.crypto.kdfHkdfSha256;
    final master = secret.runUnlockedSync(
      (ikm) => hkdf.extract(salt: deviceSecret, ikm: ikm),
    );
    try {
      return hkdf.expand(
        masterKey: master,
        context: context,
        outLen: keyLength,
      );
    } finally {
      master.dispose();
    }
  }

  /// XChaCha20-Poly1305.
  Uint8List seal(
    Uint8List message, {
    required SecureKey key,
    required Uint8List nonce,
    required Uint8List header,
  }) => _sodium.crypto.aeadXChaCha20Poly1305IETF.encrypt(
    message: message,
    nonce: nonce,
    key: key,
    additionalData: header,
  );

  /// Anahtar yanlışsa ya da kayıt değişmişse `null`.
  Uint8List? open(
    Uint8List cipherText, {
    required SecureKey key,
    required Uint8List nonce,
    required Uint8List header,
  }) {
    try {
      return _sodium.crypto.aeadXChaCha20Poly1305IETF.decrypt(
        cipherText: cipherText,
        nonce: nonce,
        key: key,
        additionalData: header,
      );
    } on SodiumException {
      return null;
    }
  }
}

/// Dart belleğindeki [bytes] sıfırlanır. Çöp toplayıcının daha önce
/// taşıdığı kopyalara ulaşılamaz.
void wipe(Uint8List bytes) => bytes.fillRange(0, bytes.length, 0);
