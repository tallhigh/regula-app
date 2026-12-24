import 'dart:typed_data';

import 'package:regula/domain/backup_rules.dart';
import 'package:regula/services/backup/backup_crypto.dart';
import 'package:regula/services/backup/backup_failure.dart';

/// What a backup may ask for. Without upper limits a hostile file could take
/// all memory of the phone.
class BackupLimits {
  const BackupLimits({
    this.minPasses = 2,
    this.maxPasses = 10,
    this.minMemoryKiB = 19 * 1024,
    this.maxMemoryKiB = 64 * 1024,
    this.maxFileBytes = maxBackupFileBytes,
  });

  final int minPasses;
  final int maxPasses;
  final int minMemoryKiB;
  final int maxMemoryKiB;

  /// Five years with something on every day need less than 0.5 MB.
  final int maxFileBytes;

  bool allow(BackupKdf params) =>
      params.passes >= minPasses &&
      params.passes <= maxPasses &&
      params.memoryKiB >= minMemoryKiB &&
      params.memoryKiB <= maxMemoryKiB;
}

/// The bytes around the encrypted content. `docs/backup-format.md` has the
/// layout. All numbers are big endian.
class BackupFile {
  const BackupFile._(this.kdf, this.salt, this.nonce, this.header, this.sealed);

  /// Reads [file] as far as it goes without the password. [digest] is
  /// BLAKE2b-256.
  factory BackupFile.read(
    Uint8List file, {
    required Uint8List Function(Uint8List) digest,
    required BackupLimits limits,
  }) {
    for (var i = 0; i < file.length && i < signature.length; i++) {
      if (file[i] != signature[i]) throw BackupFailure.notABackup;
    }
    if (file.length > limits.maxFileBytes) throw BackupFailure.tooLarge;
    if (file.length < headerLength + digestLength) {
      throw BackupFailure.truncated;
    }

    final header = Uint8List.sublistView(file, 0, headerLength);
    final fields = ByteData.sublistView(header);
    final version = fields.getUint16(_versionAt);
    final end = headerLength + fields.getUint32(_lengthAt);

    // Every version ends with this digest. So a changed file is not taken for
    // one of a newer version or for a wrong password.
    final body = file.length - digestLength;
    if (!_same(
      digest(Uint8List.sublistView(file, 0, body)),
      Uint8List.sublistView(file, body),
    )) {
      throw version == formatVersion && body < end
          ? BackupFailure.truncated
          : BackupFailure.damaged;
    }
    if (version > formatVersion) throw BackupFailure.newerVersion;
    if (version != formatVersion ||
        body != end ||
        end < headerLength + BackupCrypto.tagLength ||
        fields.getUint8(_kdfAt) != _argon2id13 ||
        fields.getUint8(_cipherAt) != _xChaCha20Poly1305) {
      throw BackupFailure.damaged;
    }
    final kdf = BackupKdf(
      passes: fields.getUint32(_passesAt),
      memoryKiB: fields.getUint32(_memoryAt),
    );
    if (!limits.allow(kdf)) throw BackupFailure.settingsOutOfRange;
    return BackupFile._(
      kdf,
      Uint8List.sublistView(header, _saltAt, _nonceAt),
      Uint8List.sublistView(header, _nonceAt, _lengthAt),
      header,
      Uint8List.sublistView(file, headerLength, end),
    );
  }

  /// "REGULA", then two control characters that a transfer as text changes.
  static const signature = [0x52, 0x45, 0x47, 0x55, 0x4C, 0x41, 0x1A, 0x0A];
  static const formatVersion = 1;
  static const headerLength = 64;
  static const digestLength = BackupCrypto.digestLength;

  static const _versionAt = 8;
  static const _kdfAt = 10;
  static const _cipherAt = 11;
  static const _passesAt = 12;
  static const _memoryAt = 16;
  static const _saltAt = 20;
  static const _nonceAt = 36;
  static const _lengthAt = 60;

  static const _argon2id13 = 1;
  static const _xChaCha20Poly1305 = 1;

  static Uint8List buildHeader({
    required BackupKdf kdf,
    required Uint8List salt,
    required Uint8List nonce,
    required int sealedLength,
  }) {
    final header = Uint8List(headerLength)
      ..setAll(0, signature)
      ..setAll(_saltAt, salt)
      ..setAll(_nonceAt, nonce);
    ByteData.sublistView(header)
      ..setUint16(_versionAt, formatVersion)
      ..setUint8(_kdfAt, _argon2id13)
      ..setUint8(_cipherAt, _xChaCha20Poly1305)
      ..setUint32(_passesAt, kdf.passes)
      ..setUint32(_memoryAt, kdf.memoryKiB)
      ..setUint32(_lengthAt, sealedLength);
    return header;
  }

  final BackupKdf kdf;
  final Uint8List salt;
  final Uint8List nonce;

  /// All of it is authenticated together with [sealed].
  final Uint8List header;
  final Uint8List sealed;

  /// Nothing here is secret, so the time it takes may depend on the bytes.
  static bool _same(Uint8List a, Uint8List b) {
    for (var i = 0; i < digestLength; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
