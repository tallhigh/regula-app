import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/services/file_protection.dart';

/// How long the app may stay in the background before it locks.
enum LockTimeout {
  immediately(Duration.zero),
  oneMinute(Duration(minutes: 1)),
  fiveMinutes(Duration(minutes: 5));

  const LockTimeout(this.duration);

  final Duration duration;
}

/// The chosen time. It belongs to the device, not to a diary: it is needed
/// while everything is locked, and a value per diary would tell them apart.
final lockTimeoutProvider = NotifierProvider<LockTimeoutNotifier, LockTimeout>(
  LockTimeoutNotifier.new,
);

class LockTimeoutNotifier extends Notifier<LockTimeout> {
  Directory? _folder;

  File get _file => File('${_folder!.path}/lock_timeout');

  @override
  LockTimeout build() => LockTimeout.immediately;

  /// Called by the session at the start. Unreadable means the strictest value.
  void load(Directory appData) {
    _folder = Directory('${appData.path}/settings');
    try {
      state =
          LockTimeout.values.asNameMap()[_file.readAsStringSync()] ??
          LockTimeout.immediately;
    } on FileSystemException {
      state = LockTimeout.immediately;
    }
  }

  /// False if the choice could not be stored. The old one then stays.
  Future<bool> select(LockTimeout timeout) async {
    final folder = _folder;
    if (folder == null) return false;
    try {
      await folder.create(recursive: true);
      await protectDirectory(folder);
      final draft = File('${_file.path}.new');
      await draft.writeAsString(timeout.name, flush: true);
      await draft.rename(_file.path);
    } on FileSystemException {
      return false;
    } on PlatformException {
      return false;
    }
    if (ref.mounted) state = timeout;
    return true;
  }
}
