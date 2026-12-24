import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The only places that may import the entitlement. A screen that sells or
/// needs a paid feature adds its own line here, on purpose.
///
/// Rule 8 of CLAUDE.md: records, history, the lock, backup and CSV are always
/// free. Their code never gets a line here, now or later. That covers
/// `lib/data`, `lib/services/key_vault` and every screen or service for daily
/// records, history, the lock, backup and CSV.
const _mayImport = <String>[
  'lib/domain/entitlement.dart',
  'lib/features/labels/add_custom_label.dart',
  // Only the card about a found pattern. The rest of the screen is free.
  'lib/features/patterns/found_pattern_card.dart',
  // Only the card with the plan. Every other row of the settings is free.
  'lib/features/settings/plan_section.dart',
  // The screen that sells the plans. Nothing else may lie in this folder.
  'lib/features/paywall/',
  // Only starts the service, so that a waiting payment is confirmed.
  'lib/app/start.dart',
  'lib/services/purchases/',
];

final _import = RegExp(
  r'''^\s*(?:import|export|part)\b[^;]*(?:\bentitlement\.dart|\bpurchases/)''',
  multiLine: true,
);

bool _importsEntitlement(String source) => _import.hasMatch(source);

bool _allowed(String path) => _mayImport.any(
  (entry) => entry.endsWith('/') ? path.startsWith(entry) : path == entry,
);

List<File> _dartFiles(String path) => [
  for (final entry in Directory(path).listSync(recursive: true))
    if (entry is File && entry.path.endsWith('.dart')) entry,
];

void main() {
  test('only listed files import the entitlement', () {
    final files = _dartFiles('lib');
    expect(files.length, greaterThan(50));
    final offenders = [
      for (final file in files)
        if (!_allowed(file.path) &&
            _importsEntitlement(file.readAsStringSync()))
          file.path,
    ];
    expect(offenders, isEmpty);
  });

  test('sees every way to import it', () {
    for (final line in [
      "import 'package:regula/domain/entitlement.dart';",
      "import '../domain/entitlement.dart';",
      "export 'package:regula/services/purchases/entitlement_service.dart';",
      "import\n    'package:regula/services/purchases/store_gateway.dart'\n"
          '    show StoreProduct;',
    ]) {
      expect(_importsEntitlement(line), isTrue, reason: line);
    }
    expect(
      _importsEntitlement("import 'package:regula/domain/day.dart';"),
      isFalse,
    );
    expect(_allowed('lib/data/regula_database.dart'), isFalse);
    expect(_allowed('lib/services/key_vault/key_vault.dart'), isFalse);
  });

  test('the purchase service never touches the diary or the vault', () {
    for (final file in _dartFiles('lib/services/purchases')) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('package:regula/data')));
      expect(source, isNot(contains('key_vault')));
      expect(source, isNot(contains('debugPrint')));
    }
  });
}
