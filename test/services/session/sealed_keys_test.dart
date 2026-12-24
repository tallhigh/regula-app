import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/session/diary_files.dart';
import 'package:regula/services/session/sealed_keys.dart';
import 'package:regula/services/session/session_types.dart';

import 'support.dart';

void main() {
  late VaultCrypto crypto;
  late DiaryFiles files;
  late SealedKeys keys;
  late String made;

  /// The same for both slots, so that only the header tells them apart.
  final vaultKey = Uint8List.fromList(List.generate(32, (i) => i + 1));
  final damaged = throwsA(SessionProblem.damaged);

  setUp(() async {
    crypto = await VaultCrypto.load();
    files = DiaryFiles(TestPhone().root);
    keys = SealedKeys(crypto, files);
    final key = await keys.create(0, vaultKey);
    made = key.toSqlLiteral();
    key.clear();
  });

  test('a key opens in its own slot only, even with the same vault key', () {
    expect(keys.read(0, vaultKey).toSqlLiteral(), made);
    files.key(0).copySync(files.key(1).path);
    expect(() => keys.read(1, vaultKey), damaged);
  });

  test('another format version is refused', () {
    final record = files.key(0).readAsBytesSync();
    for (final version in [0, 2, 255]) {
      files.key(0).writeAsBytesSync([version, ...record.skip(1)]);
      expect(
        () => keys.read(0, vaultKey),
        throwsA(
          version == 0 ? SessionProblem.damaged : SessionProblem.newerVersion,
        ),
        reason: '$version',
      );
      expect(keys.isNewer(0), version != 0);
    }
    files.key(0).writeAsBytesSync(record);
    expect(keys.read(0, vaultKey).toSqlLiteral(), made);
  });

  test('the version is sealed too', () {
    final secret = crypto.takeSecret(Uint8List.fromList(vaultKey));
    final wrap = crypto.combine(secret, Uint8List(0), 'regula/diary/wrap/v1');
    final nonce = crypto.randomBytes(VaultCrypto.nonceLength);
    void write(List<int> header) => files.key(0).writeAsBytesSync([
      1,
      ...nonce,
      ...crypto.seal(
        Uint8List(32),
        key: wrap,
        nonce: nonce,
        header: Uint8List.fromList(header),
      ),
    ]);
    write([1, 0]);
    expect(() => keys.read(0, vaultKey), returnsNormally);
    // Sealed as version 2, then passed off as version 1.
    write([2, 0]);
    expect(() => keys.read(0, vaultKey), damaged);
    wrap.dispose();
    secret.dispose();
  });
}
