import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/session.dart';

/// The screen of a step.
AppRoute welcomeRouteOf(OnboardingProgress step) => switch (step) {
  OnboardingProgress.topics => AppRoute.welcomeTopics,
  OnboardingProgress.lastPeriod => AppRoute.welcomeLastPeriod,
  OnboardingProgress.lock => AppRoute.welcomeLock,
  _ => AppRoute.welcome,
};

/// What the steps have in common: reading the diary first, storing the answers
/// before the next step opens, and one press at a time.
abstract class WelcomeStepState<T extends ConsumerStatefulWidget>
    extends ConsumerState<T> {
  /// False until the stored answers are known.
  bool loaded = false;
  bool loadFailed = false;
  bool saveFailed = false;
  bool _busy = false;

  RegulaDatabase get diary => ref.read(diaryProvider);

  /// Reads the answers of an earlier visit.
  Future<void> read();

  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    try {
      await read();
      if (mounted) setState(() => loaded = true);
    } on Exception {
      if (mounted) setState(() => loadFailed = true);
    }
  }

  void loadAgain() {
    setState(() => loadFailed = false);
    unawaited(load());
  }

  /// Runs [action] unless an earlier one still runs.
  Future<void> once(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  /// Stores the answers in the diary with [save], then the step on the device.
  /// In the other order a closed app would skip an answer that was never stored.
  ///
  /// If [save] is refused, the diary is in use and the introduction ends.
  Future<void> goOn(OnboardingProgress next, Future<bool> Function() save) =>
      once(() async {
        setState(() => saveFailed = false);
        var saved = false;
        try {
          final store = ref.read(onboardingProvider.notifier);
          if (!await save()) {
            await store.finish();
            return;
          }
          saved = await store.moveTo(next);
        } on Exception {
          // The user is told below.
        }
        if (!mounted) return;
        if (!saved) return setState(() => saveFailed = true);
        // Lasts until the user comes back.
        await context.push<void>(welcomeRouteOf(next).path);
      });
}
