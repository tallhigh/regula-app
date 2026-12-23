import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'kdf_benchmark.dart';

/// Bu makinedeki süreyi yazar, sınır koymaz. Cihaz ölçümü
/// `integration_test/key_vault_test.dart` içindedir.
void main() {
  test(
    'Argon2id süresi',
    () async => (await measureKdf()).forEach(stdout.writeln),
  );
}
