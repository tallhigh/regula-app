import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/services/device_settings.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('regula_device'));
  tearDown(() => root.deleteSync(recursive: true));

  test('a choice outlives the process and can be taken away', () async {
    final folder = Directory('${root.path}/settings');
    final settings = FileDeviceSettings(folder);
    expect(settings.read(DeviceSetting.language), isNull);
    await settings.write(DeviceSetting.language, null);
    await settings.write(DeviceSetting.language, 'tr');
    await settings.write(DeviceSetting.weekStart, 'sunday');
    final again = FileDeviceSettings(folder);
    expect(again.read(DeviceSetting.language), 'tr');
    expect(again.read(DeviceSetting.weekStart), 'sunday');
    expect(again.read(DeviceSetting.appearance), isNull);
    await again.write(DeviceSetting.language, null);
    expect(settings.read(DeviceSetting.language), isNull);
    expect(
      [for (final file in folder.listSync()) file.uri.pathSegments.last],
      ['week_start'],
    );
  });

  test('the last of quick choices wins', () async {
    final settings = FileDeviceSettings(root);
    await Future.wait([
      for (final tag in ['tr', 'en', 'de'])
        settings.write(DeviceSetting.language, tag),
    ]);
    expect(settings.read(DeviceSetting.language), 'de');
  });

  test('a write that fails is told and does not stop the next one', () async {
    File('${root.path}/settings').writeAsStringSync('in the way');
    final folder = Directory('${root.path}/settings');
    final settings = FileDeviceSettings(folder);
    await expectLater(
      settings.write(DeviceSetting.language, 'tr'),
      throwsException,
    );
    File(folder.path).deleteSync();
    await settings.write(DeviceSetting.language, 'en');
    expect(settings.read(DeviceSetting.language), 'en');
    await expectLater(
      FileDeviceSettings(null).write(DeviceSetting.language, 'tr'),
      throwsException,
    );
  });

  test('the folder lies beside the other settings of the device', () {
    String? at(String temp, {required bool ios}) =>
        FileDeviceSettings.locate(Directory(temp), ios: ios)?.path;
    expect(
      at('/data/user/0/app/code_cache', ios: false),
      '/data/user/0/app/files/settings',
    );
    expect(
      at('/x/Data/Application/1/tmp/', ios: true),
      '/x/Data/Application/1/Library/Application Support/settings',
    );
    expect(at('/var/folders/T', ios: false), isNull);
  });
}
