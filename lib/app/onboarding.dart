import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/session.dart';

/// Whether the introduction is done. Until then no other screen can be opened.
/// Null while that is being found out.
///
/// It is kept once for the whole device and never in a diary: an introduction
/// right after a PIN would give the second diary away. "Delete all data" does
/// not reset it. The app then shows an empty Today.
final onboardingDoneProvider = Provider<bool?>((ref) {
  ref.watch(_endingProvider);
  return switch (ref.watch(onboardingProvider)) {
    OnboardingProgress.unread || OnboardingProgress.done => true,
    OnboardingProgress.unstarted => null,
    _ => false,
  };
});

/// Ends the introduction where it must not run (again).
///
/// - A locked session: there is a PIN. Only the last step or a screen after the
///   introduction can have set it.
/// - No file, but a diary with content: the file was lost. The introduction
///   would replace the topics and the last period of that diary.
final _endingProvider = Provider<void>((ref) {
  Future<void> look(SessionState session) async {
    // A provider must not change another one while it is built.
    await null;
    if (!ref.mounted) return;
    final store = ref.read(onboardingProvider.notifier);
    if (session is SessionLocked) {
      if (ref.read(onboardingProvider) != OnboardingProgress.done) {
        await store.finish();
      }
      return;
    }
    if (session is! SessionOpen) return;
    bool waiting() =>
        ref.mounted &&
        ref.read(onboardingProvider) == OnboardingProgress.unstarted &&
        identical(ref.read(sessionProvider), session);
    if (!waiting()) return;
    final bool used;
    try {
      used = await session.diary.hasRecords();
    } on Exception {
      // The diary could not be read, or it was closed meanwhile.
      if (waiting()) store.skipForNow();
      return;
    }
    if (!waiting()) return;
    if (used) {
      await store.finish();
    } else if (!await store.moveTo(OnboardingProgress.intro) && waiting()) {
      // Nothing can be stored now, so nothing the user enters would be either.
      store.skipForNow();
    }
  }

  ref.listen(
    sessionProvider,
    (_, session) => unawaited(look(session)),
    fireImmediately: true,
  );
});
