import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('regula/app_shell');

/// The private folder of the app: Application Support on iOS, `filesDir` on
/// Android. The platform creates it.
Future<Directory> appDataDirectory() async =>
    Directory((await _channel.invokeMethod<String>('dataDirectory'))!);

/// How long ago the app went to the background, and forgets it. Null if it did
/// not go there since the last call.
///
/// The platform notes the start itself, on a clock that counts sleep and that
/// the user cannot set. Dart may be suspended before it could do that. If the
/// app leaves several times before this call, the first time counts.
Future<Duration?> takeBackgroundTime() async {
  final ms = await _channel.invokeMethod<int>('takeBackgroundTime');
  return ms == null ? null : Duration(milliseconds: ms);
}
