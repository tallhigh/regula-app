import 'dart:io';
import 'dart:typed_data';

import 'package:regula/data/database_key.dart';
import 'package:regula/services/file_protection.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/session/diary_files.dart';
import 'package:regula/services/session/session_types.dart';
import 'package:sodium/sodium_sumo.dart';

/// The keys of the two databases. Each is random and lies next to its diary,
/// sealed with the key that the vault holds for that diary.
///
/// So "Delete all data" can replace the key of a diary while the vault, which
/// one PIN alone cannot rewrite, stays as it is. Reasons and limits:
/// `docs/session.md`.
///
/// ```text
/// 1  format version   24 nonce   48 sealed key
/// ```
final class SealedKeys {
  const SealedKeys(this._crypto, this._files);

  static const _version = 1;
  static const _sealedAt = 1 + VaultCrypto.nonceLength;
  static const _length = _sealedAt + DatabaseKey.length + VaultCrypto.tagLength;

  final VaultCrypto _crypto;
  final DiaryFiles _files;

  /// Makes a new key and replaces the one on the disk, if any. Only for a diary
  /// that has no file: an existing one could not be opened any more.
  Future<DatabaseKey> create(int slot, Uint8List vaultKey) async {
    final file = _files.key(slot);
    file.parent.createSync(recursive: true);
    // The key comes before the database, which protects the folder too.
    await protectDirectory(file.parent);
    final bytes = _crypto.randomBytes(DatabaseKey.length);
    try {
      final nonce = _crypto.randomBytes(VaultCrypto.nonceLength);
      final sealed = _withWrapKey(
        vaultKey,
        (key) =>
            _crypto.seal(bytes, key: key, nonce: nonce, header: _header(slot)),
      );
      File('${file.path}.new')
        ..writeAsBytesSync([_version, ...nonce, ...sealed], flush: true)
        ..renameSync(file.path);
      return DatabaseKey(bytes);
    } finally {
      wipe(bytes);
    }
  }

  /// Whether a newer app version sealed the key of [slot]. No PIN is needed.
  bool isNewer(int slot) =>
      _files.hasKey(slot) && _isNewer(_files.key(slot).readAsBytesSync());

  static bool _isNewer(Uint8List record) =>
      record.isNotEmpty && record[0] > _version;

  /// A lost or changed key is an error, never replaced: the diary is there.
  DatabaseKey read(int slot, Uint8List vaultKey) {
    final file = _files.key(slot);
    if (!_files.hasKey(slot)) throw SessionProblem.damaged;
    final record = file.readAsBytesSync();
    // Before the length, which may be another one there.
    if (_isNewer(record)) throw SessionProblem.newerVersion;
    if (record.length != _length || record[0] != _version) {
      throw SessionProblem.damaged;
    }
    final bytes = _withWrapKey(
      vaultKey,
      (key) => _crypto.open(
        Uint8List.sublistView(record, _sealedAt),
        key: key,
        nonce: Uint8List.sublistView(record, 1, _sealedAt),
        header: _header(slot),
      ),
    );
    if (bytes == null) throw SessionProblem.damaged;
    try {
      return DatabaseKey(bytes);
    } finally {
      wipe(bytes);
    }
  }

  T _withWrapKey<T>(Uint8List vaultKey, T Function(SecureKey key) action) {
    final secret = _crypto.takeSecret(Uint8List.fromList(vaultKey));
    try {
      // Another context than the note of the slot, which has the same source.
      final key = _crypto.combine(secret, Uint8List(0), 'regula/diary/wrap/v1');
      try {
        return action(key);
      } finally {
        key.dispose();
      }
    } finally {
      secret.dispose();
    }
  }

  static Uint8List _header(int slot) => Uint8List.fromList([_version, slot]);
}
