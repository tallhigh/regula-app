import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Records, history, the lock, backup and CSV are free. The code behind them
/// must not even know that an entitlement exists.
void main() {
  test('storage and the lock never look at the entitlement', () {
    final files = [
      for (final path in ['lib/data', 'lib/services/key_vault'])
        ...Directory(path)
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart')),
    ];
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('entitlement')), reason: file.path);
      expect(source, isNot(contains('Entitlement')), reason: file.path);
      expect(source, isNot(contains('services/purchases')), reason: file.path);
    }
  });

  test('the purchase service never touches the diary or the vault', () {
    for (final file in Directory(
      'lib/services/purchases',
    ).listSync().whereType<File>()) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('package:regula/data')));
      expect(source, isNot(contains('key_vault')));
      expect(source, isNot(contains('debugPrint')));
    }
  });
}
