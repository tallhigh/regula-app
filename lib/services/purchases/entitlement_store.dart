import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/file_protection.dart';

/// Keeps the last answer of the store on the device, outside every diary.
abstract interface class EntitlementStore {
  LastKnownEntitlement? read();

  Future<void> write(LastKnownEntitlement last);
}

/// A small file. It holds the entitlement and two dates, no health data and no
/// purchase identifier.
class FileEntitlementStore implements EntitlementStore {
  FileEntitlementStore(this._directory);

  /// The folder on this device.
  ///
  /// `dart:io` knows only the temporary folder. On both platforms it sits
  /// directly in the private folder of the app.
  factory FileEntitlementStore.onDevice() {
    final app = Directory.systemTemp.parent.path;
    return FileEntitlementStore(
      Directory(
        Platform.isIOS
            ? '$app/Library/Application Support/entitlement'
            : '$app/files/entitlement',
      ),
    );
  }

  final Directory _directory;

  File get _file => File('${_directory.path}/last.json');

  /// Null if there is nothing readable. The store is asked again anyway.
  @override
  LastKnownEntitlement? read() {
    try {
      final json = jsonDecode(_file.readAsStringSync());
      if (json case {
        'entitlement': final String name,
        'paidUntil': final int? paidUntil,
        'confirmedAt': final int confirmedAt,
      }) {
        return LastKnownEntitlement(
          entitlement: Entitlement.values.byName(name),
          paidUntil: paidUntil == null ? null : _date(paidUntil),
          confirmedAt: _date(confirmedAt),
        );
      }
      return null;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  /// A failed write is not an error for the user: the entitlement is already
  /// valid in memory and the store is asked again on the next start.
  @override
  Future<void> write(LastKnownEntitlement last) async {
    try {
      await _directory.create(recursive: true);
      await protectDirectory(_directory);
      final draft = File('${_file.path}.new');
      await draft.writeAsString(
        jsonEncode({
          'entitlement': last.entitlement.name,
          'paidUntil': last.paidUntil?.millisecondsSinceEpoch,
          'confirmedAt': last.confirmedAt.millisecondsSinceEpoch,
        }),
        flush: true,
      );
      await draft.rename(_file.path);
    } on FileSystemException {
      return;
    } on PlatformException {
      return;
    }
  }

  static DateTime _date(int milliseconds) =>
      DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
}
