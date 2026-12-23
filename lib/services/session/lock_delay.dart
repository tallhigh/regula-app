import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/services/file_protection.dart';

/// How long the app may stay in the background before it locks.
enum LockDelay {
  immediately(Duration.zero),
  oneMinute(Duration(minutes: 1)),
  fiveMinutes(Duration(minutes: 5));

  const LockDelay(this.duration);

  final Duration duration;
}

/// The chosen delay. It belongs to the device, not to a diary: it is needed
/// while everything is locked, and a value per diary would tell them apart.
final lockDelayProvider = NotifierProvider<LockDelayNotifier, LockDelay>(
  LockDelayNotifier.new,
);

class LockDelayNotifier extends Notifier<LockDelay> {
  Directory? _folder;

  File get _file => File('${_folder!.path}/lock_delay');

  @override
  LockDelay build() => LockDelay.immediately;

  /// Called by the session at the start. Unreadable means the strictest value.
  void load(Directory appData) {
    _folder = Directory('${appData.path}/settings');
    try {
      state =
          LockDelay.values.asNameMap()[_file.readAsStringSync()] ??
          LockDelay.immediately;
    } on FileSystemException {
      state = LockDelay.immediately;
    }
  }

  /// False if the choice could not be stored. The old one then stays.
  Future<bool> select(LockDelay delay) async {
    final folder = _folder;
    if (folder == null) return false;
    try {
      await folder.create(recursive: true);
      await protectDirectory(folder);
      final draft = File('${_file.path}.new');
      await draft.writeAsString(delay.name, flush: true);
      await draft.rename(_file.path);
    } on FileSystemException {
      return false;
    } on PlatformException {
      return false;
    }
    if (ref.mounted) state = delay;
    return true;
  }
}
