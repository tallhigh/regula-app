import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/purchases/entitlement_service.dart';
import 'package:regula/services/purchases/entitlement_store.dart';
import 'package:regula/services/purchases/store_gateway.dart';

import 'fake_store.dart';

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

  group('the folder', () {
    test('sits next to the temporary folder of the app', () {
      expect(
        FileEntitlementStore.locate(
          Directory('/data/app/tmp'),
          ios: true,
        )!.path,
        '/data/app/Library/Application Support/entitlement',
      );
      for (final name in ['code_cache', 'cache']) {
        expect(
          FileEntitlementStore.locate(
            Directory('/data/app/$name'),
            ios: false,
          )!.path,
          '/data/app/files/entitlement',
        );
      }
    });

    test('is not guessed when the temporary folder looks different', () {
      for (final path in ['/tmp', '/', 'tmp', 'app/tmp', '/data/app/other']) {
        expect(
          FileEntitlementStore.locate(Directory(path), ios: true),
          isNull,
          reason: path,
        );
      }
      expect(
        FileEntitlementStore.locate(Directory('/data/local/tmp'), ios: false),
        isNull,
      );
    });
  });

  group('without a usable record the store decides', () {
    /// Starts the service on [record] and returns it before the first answer.
    EntitlementService start(EntitlementStore record, {bool down = false}) {
      final service = EntitlementService(
        store: FakeStore()
          ..down = down
          ..active = [const OwnedSubscription(StoreProduct.proYearly)],
        record: record,
        now: () => DateTime.utc(2026),
      );
      addTearDown(service.dispose);
      return service..start();
    }

    Future<void> expectStoreDecides(EntitlementStore record) async {
      expect(record.read(), isNull);
      final service = start(record);
      expect(service.current, Entitlement.free);
      await service.refresh();
      expect(service.current, Entitlement.pro);
    }

    test('no folder', () async {
      await expectStoreDecides(FileEntitlementStore(null));
    });

    test('a folder that cannot be written', () async {
      final locked = Directory('${root.path}/locked')..createSync();
      Process.runSync('chmod', ['500', locked.path]);
      addTearDown(() => Process.runSync('chmod', ['700', locked.path]));
      final inside = Directory('${locked.path}/entitlement');
      await expectStoreDecides(FileEntitlementStore(inside));
      expect(inside.existsSync(), isFalse);
    });

    test('a damaged file, which is then replaced', () async {
      directory.createSync();
      for (final content in [
        '{"entitlement":"plus","paidUn',
        '{"entitlement":"gold","paidUntil":null,"confirmedAt":0}',
        '{"entitlement":"plus","paidUntil":null,"confirmedAt":8640000000000000}',
        '{"entitlement":"plus","paidUntil":null,"confirmedAt":9e99}',
      ]) {
        file().writeAsStringSync(content);
        final record = FileEntitlementStore(directory);
        await expectStoreDecides(record);
        expect(record.read()!.entitlement, Entitlement.pro);
      }
    });

    test('a date in the future counts until the store answers', () async {
      // The phone clock may have been wrong when it was written, so a paying
      // user keeps the entitlement. The next answer brings the right date.
      final record = FileEntitlementStore(directory);
      Future<void> writeFuture() => record.write(
        LastKnownEntitlement(
          entitlement: Entitlement.plus,
          paidUntil: null,
          confirmedAt: DateTime.utc(2040),
        ),
      );
      await writeFuture();
      final offline = start(record, down: true);
      await offline.refresh();
      expect(offline.current, Entitlement.plus);

      final online = start(record);
      await online.refresh();
      expect(online.current, Entitlement.pro);
      expect(record.read()!.confirmedAt, DateTime.utc(2026));
    });
  });

  test('a write that was cut off leaves the old record', () async {
    final record = FileEntitlementStore(directory);
    await record.write(
      LastKnownEntitlement(
        entitlement: Entitlement.plus,
        paidUntil: null,
        confirmedAt: DateTime.utc(2026),
      ),
    );
    File('${file().path}.new').writeAsStringSync('{"entitle');
    expect(record.read()!.entitlement, Entitlement.plus);
  });
}
