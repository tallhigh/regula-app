import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/services/session/session.dart';

/// Gives everything below it the open diary as [diaryProvider].
///
/// The key belongs to one opening. Locking removes the container with all
/// providers of the diary, and the next opening starts with an empty one. The
/// widgets below are thrown away in the same step, with everything they keep.
class SessionScope extends ConsumerWidget {
  const SessionScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(sessionProvider)) {
        SessionOpen(:final diary) => ProviderScope(
          key: ObjectKey(diary),
          overrides: [diaryProvider.overrideWithValue(diary)],
          child: child,
        ),
        _ => child,
      };
}
