import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How a file left the app.
enum FileHandover {
  /// The user chose a place or an app, and the system has the file.
  done,

  /// The user closed the menu.
  cancelled,
  failed,
}

/// What the file picker gave.
sealed class FilePick {
  const FilePick();
}

/// Has no `toString`: the name can say something about the user.
final class PickedFile extends FilePick {
  const PickedFile(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

final class PickCancelled extends FilePick {
  const PickCancelled();
}

/// Larger than allowed. It was not read.
final class PickTooLarge extends FilePick {
  const PickTooLarge();
}

final class PickFailed extends FilePick {
  const PickFailed();
}

/// The share menu and the file picker of the phone. What an implementation has
/// to do is written in `docs/backup-screens.md`. No method throws.
abstract interface class FileExchange {
  /// Whether this build has them at all. A screen says so before it asks for a
  /// password.
  bool get isAvailable;

  /// Opens the share menu with one file. An implementation takes its own copy
  /// of [bytes] during the call, before its first `await`, and never looks at
  /// [bytes] again: the caller clears them at a lock, when its screen is left or
  /// after the answer, whichever is first.
  Future<FileHandover> handOver(String name, Uint8List bytes);

  /// Lets the user choose one file. Its size is checked before it is read.
  Future<FilePick> pick({required int maxBytes});

  /// The diary was closed: takes an open menu away and drops every copy. The
  /// open call answers that it was cancelled, and what the phone still sends
  /// for it reaches nobody.
  void close();
}

/// Where there is no part in Swift or Kotlin: tests and computers.
class NoFileExchange implements FileExchange {
  const NoFileExchange();

  @override
  bool get isAvailable => false;

  @override
  Future<FileHandover> handOver(String name, Uint8List bytes) async =>
      FileHandover.failed;

  @override
  Future<FilePick> pick({required int maxBytes}) async => const PickFailed();

  @override
  void close() {}
}

final fileExchangeProvider = Provider<FileExchange>(
  (ref) => fileExchangeOn(Platform.operatingSystem),
);

@visibleForTesting
FileExchange fileExchangeOn(String system) => switch (system) {
  'ios' || 'android' => PlatformFileExchange(),
  _ => const NoFileExchange(),
};

/// `ios/Runner/FileExchange.swift` and `FileExchange.kt`.
///
/// One call at a time. A new one closes the one before.
class PlatformFileExchange implements FileExchange {
  static const _channel = MethodChannel('regula/files');

  /// Answers the open call as cancelled. Null if there is none.
  void Function()? _cancel;

  @override
  bool get isAvailable => true;

  // The channel encodes the arguments during the call, before anything waits.
  // That is the copy of [bytes].
  @override
  Future<FileHandover> handOver(String name, Uint8List bytes) => _ask(
    'handOver',
    {'name': name, 'bytes': bytes},
    (answer) => FileHandover.values.byName(answer! as String),
    cancelled: FileHandover.cancelled,
    failed: FileHandover.failed,
  );

  @override
  Future<FilePick> pick({required int maxBytes}) => _ask(
    'pick',
    maxBytes,
    (answer) => switch (answer) {
      {'name': final String name, 'bytes': final Uint8List bytes} =>
        bytes.length > maxBytes
            ? const PickTooLarge()
            : PickedFile(name, bytes),
      'tooLarge' => const PickTooLarge(),
      'cancelled' => const PickCancelled(),
      _ => const PickFailed(),
    },
    cancelled: const PickCancelled(),
    failed: const PickFailed(),
  );

  Future<T> _ask<T>(
    String method,
    Object arguments,
    T Function(Object? answer) read, {
    required T cancelled,
    required T failed,
  }) {
    close();
    // Null until the engine has told it. The phone looks for itself too.
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) {
      return Future.value(failed);
    }
    final open = Completer<T>();
    void answer(T value) {
      if (open.isCompleted) return;
      _cancel = null;
      open.complete(value);
    }

    _cancel = () => answer(cancelled);
    unawaited(
      _channel
          .invokeMethod<Object?>(method, arguments)
          .then(read)
          .then(answer, onError: (Object _) => answer(failed)),
    );
    return open.future;
  }

  @override
  void close() {
    final cancel = _cancel;
    if (cancel == null) return;
    cancel();
    // Nobody waits for it, and there is nothing to do if it fails.
    _channel.invokeMethod<void>('close').ignore();
  }
}
