import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/services/error_trace.dart';
import 'package:regula/services/session/session.dart';

/// Fills the [ErrorTrace]. Errors are handled as before. Called once, in
/// `start.dart`.
///
/// An error in one diary must not show up in the report of the other. So the
/// trace is emptied when a diary closes, and again when one opens: work that
/// was still going on in the closed one can fail in between. Only errors from
/// the start of the app, before any diary, are kept.
void keepErrorTrace(ProviderContainer container) {
  final trace = container.read(errorTraceProvider);
  container.listen(sessionProvider, (before, _) {
    if (before is! SessionStarting) trace.clear();
  });
  final onFlutterError = FlutterError.onError;
  FlutterError.onError = (details) {
    trace.note(details.exception, details.stack);
    onFlutterError?.call(details);
  };
  final dispatcher = PlatformDispatcher.instance;
  final onError = dispatcher.onError;
  dispatcher.onError = (error, stack) {
    trace.note(error, stack);
    return onError?.call(error, stack) ?? false;
  };
}
