import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('regula/file_protection');

/// Keeps [directory] out of iCloud and computer backups and gives it, and
/// every file created in it later, `NSFileProtectionComplete`.
///
/// Android needs nothing here: backups are off in the manifest.
Future<void> protectDirectory(Directory directory) async {
  if (!Platform.isIOS) return;
  await _channel.invokeMethod<void>('protectDirectory', directory.path);
}
