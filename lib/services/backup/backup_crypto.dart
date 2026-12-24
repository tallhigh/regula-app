import 'dart:typed_data';

import 'package:regula/services/backup/backup_failure.dart';
import 'package:sodium/sodium_sumo.dart';

/// How much work Argon2id does. A backup carries it in its header.
class BackupKdf {
  const BackupKdf({required this.passes, required this.memoryKiB});

  /// The same as in the key vault, see `docs/key-vault.md`.
  static const standard = BackupKdf(passes: 3, memoryKiB: 64 * 1024);

  final int passes;
  final int memoryKiB;
}

/// Calls into libsodium for the backup. No cryptography is written here.
///
/// The key vault has a similar class. The backup does not import it: nothing
/// outside the session may know the vault, see `docs/session.md`.
class BackupCrypto {
  const BackupCrypto(this.sodium);

  static const keyLength = 32;
  static const saltLength = 16;
  static const nonceLength = 24;
  static const tagLength = 16;
  static const digestLength = 32;

  final SodiumSumo sodium;

  Uint8List randomBytes(int length) => sodium.randombytes.buf(length);

  /// Moves [bytes] into locked memory and clears them.
  SecureKey takeSecret(Uint8List bytes) {
    try {
      return sodium.secureCopy(bytes);
    } finally {
      wipe(bytes);
    }
  }

  /// Argon2id 1.3 with one lane, in another isolate.
  Future<SecureKey> stretch(
    SecureKey password,
    BackupKdf kdf,
    Uint8List salt,
  ) async {
    // The closure must not carry this object into the isolate.
    final sodium = this.sodium;
    final passes = kdf.passes;
    final memory = kdf.memoryKiB * 1024;
    try {
      return await sodium.runIsolated(
        (keys, _) => keys.single.runUnlockedSync(
          (bytes) => sodium.crypto.pwhash.callRaw(
            outLen: keyLength,
            password: Int8List.sublistView(bytes),
            salt: salt,
            opsLimit: passes,
            memLimit: memory,
            alg: CryptoPwhashAlgorithm.argon2id13,
          ),
        ),
        secureKeys: [password],
      );
    } on SodiumException {
      // The limits were checked before, so only memory can be missing.
      throw BackupFailure.outOfMemory;
    }
  }

  /// XChaCha20-Poly1305.
  Uint8List seal(
    Uint8List message, {
    required SecureKey key,
    required Uint8List nonce,
    required Uint8List header,
  }) => sodium.crypto.aeadXChaCha20Poly1305IETF.encrypt(
    message: message,
    nonce: nonce,
    key: key,
    additionalData: header,
  );

  /// Null if the key is wrong or a byte has changed.
  Uint8List? open(
    Uint8List sealed, {
    required SecureKey key,
    required Uint8List nonce,
    required Uint8List header,
  }) {
    try {
      return sodium.crypto.aeadXChaCha20Poly1305IETF.decrypt(
        cipherText: sealed,
        nonce: nonce,
        key: key,
        additionalData: header,
      );
    } on SodiumException {
      return null;
    }
  }

  /// BLAKE2b-256 without a key. It finds damage, it does not stop an attacker.
  Uint8List digest(Uint8List bytes) =>
      sodium.crypto.genericHash(message: bytes, outLen: digestLength);
}

/// Clears [bytes]. Copies that the garbage collector made are out of reach.
void wipe(Uint8List bytes) => bytes.fillRange(0, bytes.length, 0);
