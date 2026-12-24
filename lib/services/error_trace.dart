import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where in the code the last errors happened, for a report the user sends by
/// hand. Only in memory, nothing is written or sent.
///
/// An error can carry a note, a label or SQL in its message. So the message is
/// never looked at: what is kept is the name of the type, and file and line of
/// our own code. No time and no number of errors either.
class ErrorTrace {
  static const _maxErrors = 3;
  static const _maxPlaces = 5;

  static final _place = RegExp(r'package:regula/([a-z0-9_/]+\.dart):(\d+)');
  static final _type = RegExp(r'^\w+');

  /// An error from here would tell about the PIN, the diaries or the plan.
  static final _silent = RegExp(
    '^(?:services/(?:session|key_vault|purchases)|'
    'features/(?:lock|privacy|paywall))/',
  );

  final _errors = <String>[];

  /// The newest error last.
  List<String> get lines => List.unmodifiable(_errors);

  void note(Object error, StackTrace? stack) {
    final places = [
      for (final match in _place.allMatches('$stack'))
        (file: match[1]!, line: match[2]!),
    ];
    if (places.isEmpty || places.any((place) => _silent.hasMatch(place.file))) {
      return;
    }
    final type = _type.stringMatch('${error.runtimeType}') ?? '';
    final text = [
      type,
      for (final (:file, :line) in places.take(_maxPlaces)) '  $file:$line',
    ].join('\n');
    // The same error can come with every frame.
    _errors
      ..remove(text)
      ..add(text);
    if (_errors.length > _maxErrors) _errors.removeAt(0);
  }
}

final errorTraceProvider = Provider<ErrorTrace>((ref) => ErrorTrace());

/// Called once, in `main.dart`. Errors are handled as before.
void keepErrorTrace(ProviderContainer container) {
  final trace = container.read(errorTraceProvider);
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
