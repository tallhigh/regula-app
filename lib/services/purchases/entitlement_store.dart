import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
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

  factory FileEntitlementStore.onDevice() =>
      FileEntitlementStore(locate(Directory.systemTemp, ios: Platform.isIOS));

  /// The folder on this device.
  ///
  /// `dart:io` knows only the temporary folder. On both platforms it sits
  /// directly in the private folder of the app. Null if [temp] does not look
  /// like that: then nothing is kept and the store is asked on every start.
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
      ios
          ? '$app/Library/Application Support/entitlement'
          : '$app/files/entitlement',
    );
  }

  final Directory? _directory;

  static File _fileIn(Directory directory) =>
      File('${directory.path}/last.json');

  /// Null if there is nothing readable. The store is asked again anyway.
  @override
  LastKnownEntitlement? read() {
    final directory = _directory;
    if (directory == null) return null;
    try {
      final json = jsonDecode(_fileIn(directory).readAsStringSync());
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
  ///
  /// The new text goes to a second file that then takes the place of the old
  /// one, so a crash never leaves half a record.
  @override
  Future<void> write(LastKnownEntitlement last) async {
    final directory = _directory;
    if (directory == null) return;
    try {
      await directory.create(recursive: true);
      await protectDirectory(directory);
      final file = _fileIn(directory);
      final draft = File('${file.path}.new');
      await draft.writeAsString(
        jsonEncode({
          'entitlement': last.entitlement.name,
          'paidUntil': last.paidUntil?.millisecondsSinceEpoch,
          'confirmedAt': last.confirmedAt.millisecondsSinceEpoch,
        }),
        flush: true,
      );
      await draft.rename(file.path);
    } on FileSystemException {
      return;
    } on PlatformException {
      return;
    }
  }

  /// Throws an [ArgumentError] for a date that no store can have given. Near
  /// the end of the range of [DateTime] adding a few days would throw later.
  static DateTime _date(int milliseconds) {
    final date = DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
    if (date.year > 9999) throw ArgumentError('Not a store date');
    return date;
  }
}
