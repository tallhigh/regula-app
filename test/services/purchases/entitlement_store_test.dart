import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/purchases/entitlement_store.dart';

void main() {
  late Directory root;
  late Directory directory;

  setUp(() {
    root = Directory.systemTemp.createTempSync('regula_entitlement');
    directory = Directory('${root.path}/state');
    addTearDown(() => root.deleteSync(recursive: true));
  });

  File file() => File('${directory.path}/last.json');

  test('nothing written yet', () {
    expect(FileEntitlementStore(directory).read(), isNull);
  });

  test('survives a restart', () async {
    for (final until in [DateTime.utc(2028, 2, 29, 23, 59), null]) {
      await FileEntitlementStore(directory).write(
        LastKnownEntitlement(
          entitlement: Entitlement.pro,
          paidUntil: until,
          confirmedAt: DateTime.utc(2026, 12, 31, 23, 59),
        ),
      );
      final last = FileEntitlementStore(directory).read()!;
      expect(last.entitlement, Entitlement.pro);
      expect(last.paidUntil, until);
      expect(last.confirmedAt, DateTime.utc(2026, 12, 31, 23, 59));
    }
  });

  test('holds the entitlement and two dates, nothing else', () async {
    await FileEntitlementStore(directory).write(
      LastKnownEntitlement(
        entitlement: Entitlement.plus,
        paidUntil: null,
        confirmedAt: DateTime.utc(2026),
      ),
    );
    final json = jsonDecode(file().readAsStringSync()) as Map<String, Object?>;
    expect(json.keys, {'entitlement', 'paidUntil', 'confirmedAt'});
    expect(directory.listSync(), hasLength(1));
  });

  test('a damaged file counts as no answer', () {
    directory.createSync();
    for (final content in [
      '',
      '{',
      '[]',
      '{"entitlement":"gold","paidUntil":null,"confirmedAt":0}',
      '{"entitlement":"pro","paidUntil":"x","confirmedAt":0}',
    ]) {
      file().writeAsStringSync(content);
      expect(FileEntitlementStore(directory).read(), isNull);
    }
  });

  test('a failed write does not throw', () async {
    File(directory.path).writeAsStringSync('in the way');
    await FileEntitlementStore(directory).write(
      LastKnownEntitlement(
        entitlement: Entitlement.plus,
        paidUntil: null,
        confirmedAt: DateTime.utc(2026),
      ),
    );
    expect(FileEntitlementStore(directory).read(), isNull);
  });
}
