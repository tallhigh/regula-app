import 'dart:typed_data';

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
}

/// Until the part in Swift and Kotlin is there.
class NoFileExchange implements FileExchange {
  const NoFileExchange();

  @override
  bool get isAvailable => false;

  @override
  Future<FileHandover> handOver(String name, Uint8List bytes) async =>
      FileHandover.failed;

  @override
  Future<FilePick> pick({required int maxBytes}) async => const PickFailed();
}

final fileExchangeProvider = Provider<FileExchange>(
  (ref) => const NoFileExchange(),
);
