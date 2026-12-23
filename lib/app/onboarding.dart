import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/session.dart';

/// Whether the introduction is done. Until then no other screen can be opened.
/// Null while that is being found out.
///
/// It is kept once for the whole device and never in a diary: an introduction
/// right after a PIN would give the second diary away. "Delete all data" does
/// not reset it. The app then shows an empty Today.
final onboardingDoneProvider = Provider<bool?>((ref) {
  final mayRun = ref.watch(_gateProvider);
  return switch (ref.watch(onboardingProvider)) {
    OnboardingProgress.unread || OnboardingProgress.done => true,
    _ => mayRun ? false : null,
  };
});

final _gateProvider = NotifierProvider<_Gate, bool>(_Gate.new);

/// Lets the introduction run only in a diary that it may fill, whatever the file
/// on the device says, and closes the diary to it at the end.
///
/// - A locked session ends it: there is a PIN. Only the last step or a screen
///   after the introduction can have set it.
/// - No file, but a diary with content: the file was lost.
/// - A step in the file, but a diary closed to the introduction or in use: the
///   end could not be stored.
class _Gate extends Notifier<bool> {
  @override
  bool build() {
    ref
      ..listen(
        sessionProvider,
        (_, session) => unawaited(_look(session)),
        fireImmediately: true,
      )
      ..listen(onboardingProvider, (_, progress) {
        if (progress == OnboardingProgress.done) {
          unawaited(_look(ref.read(sessionProvider)));
        }
      });
    return false;
  }

  Future<void> _look(SessionState session) async {
    // A provider must not change another one while it is built.
    await null;
    if (!ref.mounted) return;
    final store = ref.read(onboardingProvider.notifier);
    final progress = ref.read(onboardingProvider);
    switch (session) {
      case SessionLocked()
          when progress != OnboardingProgress.done &&
              progress != OnboardingProgress.unread:
        await store.finish();
      case SessionOpen(:final diary) when progress == OnboardingProgress.done:
        await _close(diary);
      case SessionOpen(:final diary) when progress != OnboardingProgress.unread:
        // Asked again for every opening.
        state = false;
        bool waiting() =>
            ref.mounted &&
            ref.read(onboardingProvider) == progress &&
            identical(ref.read(sessionProvider), session);
        final isNew = progress == OnboardingProgress.unstarted;
        final bool allowed;
        try {
          allowed = isNew
              ? !await diary.hasRecords()
              : await diary.isWelcomeOpen();
          if (allowed && isNew) await diary.openToWelcome();
        } on Exception {
          // The diary could not be read, or it was closed meanwhile.
          if (waiting()) isNew ? store.skipForNow() : await store.finish();
          return;
        }
        if (!waiting()) return;
        if (!allowed) {
          await store.finish();
        } else if (isNew && !await store.moveTo(OnboardingProgress.intro)) {
          // Nothing can be stored now, so nothing the user enters would be
          // either.
          if (waiting()) store.skipForNow();
        } else if (ref.mounted) {
          state = true;
        }
      default:
    }
  }

  Future<void> _close(RegulaDatabase diary) async {
    try {
      await diary.closeToWelcome();
    } on Exception {
      // Tried again at the next opening. Until then what the user enters keeps
      // the introduction out, see `RegulaDatabase.isWelcomeOpen`.
    }
  }
}
