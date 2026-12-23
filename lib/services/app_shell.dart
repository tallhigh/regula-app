import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('regula/app_shell');

/// The private folder of the app: Application Support on iOS, `filesDir` on
/// Android. The platform creates it.
Future<Directory> appDataDirectory() async =>
    Directory((await _channel.invokeMethod<String>('dataDirectory'))!);

/// Time since the app last went to the background, null if it never did.
///
/// The platform notes the start itself, on a clock that counts sleep and that
/// the user cannot set. Dart may be suspended before it could do that.
Future<Duration?> timeSinceBackground() async {
  final ms = await _channel.invokeMethod<int>('timeSinceBackground');
  return ms == null ? null : Duration(milliseconds: ms);
}
