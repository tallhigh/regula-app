import 'package:flutter/services.dart';

const _channel = MethodChannel('regula/native_cover');

/// Lets iOS ask whether the app may be seen again.
///
/// iOS puts a window over the app before it leaves the front. It takes the
/// window away only after [ready] has answered true, and otherwise keeps it
/// and asks again. Android has no such window and never asks.
void answerNativeCover(Future<bool> Function()? ready) =>
    _channel.setMethodCallHandler(
      ready == null
          ? null
          : (call) => switch (call.method) {
              'mayUncover' => ready(),
              _ => throw MissingPluginException(),
            },
    );
