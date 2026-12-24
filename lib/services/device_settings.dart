import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/services/file_protection.dart';

/// Choices about how the app looks. They belong to the device, not to a diary:
/// the lock screen follows them too, and a value per diary would tell the
/// diaries apart.
enum DeviceSetting {
  language('language'),
  appearance('appearance'),
  weekStart('week_start');

  const DeviceSetting(this.file);

  final String file;
}

abstract interface class DeviceSettings {
  /// Null if nothing was chosen or it cannot be read. Answers at once, so that
  /// the first picture of the app is already right.
  String? read(DeviceSetting setting);

  /// Null takes the choice away. Throws an [Exception] if it could not be
  /// stored. The old choice then stays.
  Future<void> write(DeviceSetting setting, String? value);
}

final deviceSettingsProvider = Provider<DeviceSettings>(
  (ref) => FileDeviceSettings.onDevice(),
);

/// One small file for each setting, beside the other settings of the device.
/// They hold one word and no health data.
class FileDeviceSettings implements DeviceSettings {
  FileDeviceSettings(this._folder);

  factory FileDeviceSettings.onDevice() =>
      FileDeviceSettings(locate(Directory.systemTemp, ios: Platform.isIOS));

  /// The folder on this device, found as in `FileEntitlementStore.locate`: the
  /// platform channel would answer only after the first picture. Null if [temp]
  /// does not look as expected, then nothing can be stored.
  @visibleForTesting
  static Directory? locate(Directory temp, {required bool ios}) {
    final parts = temp.path.split('/').where((part) => part.isNotEmpty);
    final expected = ios ? const {'tmp'} : const {'code_cache', 'cache'};
    if (!temp.isAbsolute ||
        parts.length < 2 ||
        !expected.contains(parts.last)) {
      return null;
    }
    final app = temp.parent.path;
    return Directory(
      ios ? '$app/Library/Application Support/settings' : '$app/files/settings',
    );
  }

  final Directory? _folder;
  Future<void> _last = Future.value();

  @override
  String? read(DeviceSetting setting) {
    final folder = _folder;
    if (folder == null) return null;
    try {
      return File('${folder.path}/${setting.file}').readAsStringSync();
    } on FileSystemException {
      return null;
    }
  }

  /// One after the other, or two quick choices would share the second file.
  @override
  Future<void> write(DeviceSetting setting, String? value) {
    final result = _last.then((_) => _write(setting, value));
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> _write(DeviceSetting setting, String? value) async {
    final folder = _folder;
    if (folder == null) throw const FileSystemException();
    final file = File('${folder.path}/${setting.file}');
    if (value == null) {
      try {
        await file.delete();
      } on PathNotFoundException {
        // Nothing was chosen.
      }
      return;
    }
    await folder.create(recursive: true);
    await protectDirectory(folder);
    // Renamed, so the file never holds half a word.
    final draft = File('${file.path}.new');
    await draft.writeAsString(value, flush: true);
    await draft.rename(file.path);
  }
}
