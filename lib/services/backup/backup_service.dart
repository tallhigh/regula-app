import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/backup_rules.dart';
import 'package:regula/domain/diary_content.dart';
import 'package:regula/domain/diary_merge.dart';
import 'package:regula/services/backup/backup_crypto.dart';
import 'package:regula/services/backup/backup_failure.dart';
import 'package:regula/services/backup/backup_format.dart';
import 'package:regula/services/backup/backup_json.dart';
import 'package:regula/services/backup/csv_export.dart';
import 'package:sodium/sodium_sumo.dart';

/// Loads the service when a screen needs it. Tests put in a fast one.
final backupLoaderProvider = Provider<Future<BackupService> Function()>(
  (ref) => BackupService.load,
);

enum RestoreMode {
  /// The diary on the phone is deleted, the one from the file takes its place.
  replace,

  /// Both are put together, see `mergeDiaries`.
  merge,
}

/// The content of a backup after every check. Nothing is written yet.
///
/// Holds health data and has no `toString` on purpose.
class OpenedBackup {
  const OpenedBackup._(this._content);

  final DiaryContent _content;
}

/// Makes and reads backups and CSV files. It works on bytes only: whoever calls
/// it hands them to the system and never writes them to a log.
///
/// It knows one database, the open diary, and nothing of the vault or of any
/// other diary. The methods throw nothing but [BackupFailure] and
/// `DatabaseFailure`. The diary is as before after each of them.
class BackupService {
  /// Tests pass a [kdf] that is fast and [limits] that accept it.
  BackupService(
    this._sodium, {
    this.kdf = BackupKdf.standard,
    this.limits = const BackupLimits(),
  }) : _crypto = BackupCrypto(_sodium);

  static Future<BackupService> load() async =>
      BackupService(await SodiumSumoInit.init());

  final SodiumSumo _sodium;
  final BackupCrypto _crypto;
  final BackupKdf kdf;
  final BackupLimits limits;

  /// An encrypted backup of [diary].
  ///
  /// [password] is UTF-8 and is cleared, also after a failure.
  Future<Uint8List> create(RegulaDatabase diary, Uint8List password) async {
    final longEnough = isBackupPasswordLongEnough(password);
    final secret = _crypto.takeSecret(password);
    try {
      if (!longEnough) throw BackupFailure.passwordTooShort;
      final content = await diary.readContent();
      final salt = _crypto.randomBytes(BackupCrypto.saltLength);
      final nonce = _crypto.randomBytes(BackupCrypto.nonceLength);
      final key = await _crypto.stretch(secret, kdf, salt);
      try {
        final file = await _seal(_sodium, key, content, kdf, salt, nonce);
        if (file.length > limits.maxFileBytes) throw BackupFailure.tooLarge;
        return file;
      } finally {
        key.dispose();
      }
    } finally {
      secret.dispose();
    }
  }

  /// Checks a file as far as it goes without the password, so that a screen can
  /// say what is wrong before it asks for one.
  void check(Uint8List file) => _read(file);

  /// Decrypts [file] and checks all of its content.
  ///
  /// [password] is UTF-8 and is cleared, also after a failure.
  Future<OpenedBackup> open(Uint8List file, Uint8List password) async {
    final longEnough = isBackupPasswordLongEnough(password);
    final secret = _crypto.takeSecret(password);
    try {
      final backup = _read(file);
      // No backup was ever made with a shorter one.
      if (!longEnough) throw BackupFailure.wrongPassword;
      final key = await _crypto.stretch(secret, backup.kdf, backup.salt);
      try {
        return OpenedBackup._(await _unseal(_sodium, key, backup));
      } finally {
        key.dispose();
      }
    } finally {
      secret.dispose();
    }
  }

  /// Writes an opened backup into [diary], all of it or nothing.
  ///
  /// Every row gets a new id, so all screens have to read again.
  Future<void> restore(
    RegulaDatabase diary,
    OpenedBackup backup,
    RestoreMode mode,
  ) {
    final file = backup._content;
    final replace = mode == RestoreMode.replace;
    return diary.changeContent(
      dropOtherSettings: replace,
      (stored) => _merge(replace ? const DiaryContent() : stored, file),
    );
  }

  /// All days of [diary] as a CSV file. It is not encrypted, and the screen has
  /// to say so before.
  Future<Uint8List> exportCsv(
    RegulaDatabase diary,
    CsvTexts texts, {
    CsvSeparator separator = CsvSeparator.semicolon,
  }) async {
    // The texts come from the app's translations, which stay in this isolate.
    final rows = csvRows(await diary.readContent(), texts);
    return _encodeCsv(rows, separator);
  }

  BackupFile _read(Uint8List file) =>
      BackupFile.read(file, digest: _crypto.digest, limits: limits);
}

// These are not methods, so that no closure carries the service into another
// isolate.

Future<DiaryContent> _merge(DiaryContent phone, DiaryContent file) =>
    Isolate.run(() => mergeDiaries(phone: phone, file: file));

Future<Uint8List> _encodeCsv(List<List<String>> rows, CsvSeparator separator) =>
    Isolate.run(() => encodeCsv(rows, separator));

Future<Uint8List> _seal(
  SodiumSumo sodium,
  SecureKey key,
  DiaryContent content,
  BackupKdf kdf,
  Uint8List salt,
  Uint8List nonce,
) => sodium.runIsolated((keys, _) {
  final json = encodeContent(content);
  try {
    try {
      // A file that cannot be restored would only be found out when the phone is gone.
      decodeContent(json);
    } on BackupFailure {
      throw BackupFailure.diaryNotReadable;
    }
    final header = BackupFile.buildHeader(
      kdf: kdf,
      salt: salt,
      nonce: nonce,
      sealedLength: json.length + BackupCrypto.tagLength,
    );
    final sealed = BackupCrypto(sodium)
        .seal(json, key: keys.single, nonce: nonce, header: header);
    final body =
        (BytesBuilder(copy: false)
              ..add(header)
              ..add(sealed))
            .takeBytes();
    return (BytesBuilder(copy: false)
          ..add(body)
          ..add(BackupCrypto(sodium).digest(body)))
        .takeBytes();
  } finally {
    wipe(json);
  }
}, secureKeys: [key]);

Future<DiaryContent> _unseal(
  SodiumSumo sodium,
  SecureKey key,
  BackupFile backup,
) => sodium.runIsolated((keys, _) {
  final json = BackupCrypto(sodium).open(
    backup.sealed,
    key: keys.single,
    nonce: backup.nonce,
    header: backup.header,
  );
  // The digest was right, so nothing but the password is left.
  if (json == null) throw BackupFailure.wrongPassword;
  try {
    return decodeContent(json);
  } finally {
    wipe(json);
  }
}, secureKeys: [key]);
