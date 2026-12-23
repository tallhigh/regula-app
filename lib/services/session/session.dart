import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/database_key.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/services/app_shell.dart' as app_shell;
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:regula/services/session/diary_files.dart';
import 'package:regula/services/session/lock_timeout.dart';

// What screens need from the vault. They do not import it themselves.
export 'package:regula/services/key_vault/key_vault.dart'
    show
        ChangeDone,
        ChangeMustWait,
        ChangeNotAccepted,
        VaultChange,
        WrongCurrentPin;
export 'package:regula/services/key_vault/secure_store.dart'
    show BiometricOutcome, BiometricPromptText, BiometricState;
export 'package:regula/services/session/lock_timeout.dart';

/// Whether a diary is open. Nothing here tells which of the two it is.
sealed class SessionState {
  const SessionState();
}

/// The app starts or a diary is being erased. Nothing can be shown yet.
final class SessionStarting extends SessionState {
  const SessionStarting();
}

final class SessionLocked extends SessionState {
  const SessionLocked();
}

final class SessionOpen extends SessionState {
  const SessionOpen(this.diary);

  /// Screens use `diaryProvider` instead.
  final RegulaDatabase diary;
}

/// The start failed. Coming back to the app or [SessionController.start] tries
/// again.
final class SessionFailed extends SessionState {
  const SessionFailed(this.problem);

  final SessionProblem problem;
}

enum SessionProblem {
  /// The phone is locked, its storage cannot be read now.
  deviceLocked,

  /// There is a diary but its key is gone.
  keyMissing,

  /// The vault or the diary cannot be read.
  damaged,

  /// A newer app version wrote the diary.
  newerVersion,

  /// Any other error of the storage, a full one for example.
  storage;

  static SessionProblem _of(Object error) => switch (error) {
    VaultFailure.deviceLocked => deviceLocked,
    VaultFailure.missing => keyMissing,
    VaultFailure.damaged => damaged,
    DatabaseFailure(kind: DatabaseFailureKind.keyRejected) => damaged,
    DatabaseFailure(kind: DatabaseFailureKind.unsupportedSchema) =>
      newerVersion,
    _ => storage,
  };
}

/// The answer to one try to unlock.
sealed class UnlockAttempt {
  const UnlockAttempt();
}

final class UnlockDone extends UnlockAttempt {
  const UnlockDone();
}

/// [wait] can be zero.
final class UnlockWrongPin extends UnlockAttempt {
  const UnlockWrongPin(this.wait);

  final Duration wait;
}

/// The PIN was not tried.
final class UnlockMustWait extends UnlockAttempt {
  const UnlockMustWait(this.remaining);

  final Duration remaining;
}

/// Face or finger did not open the diary. Never [BiometricOutcome.done].
final class UnlockNoBiometrics extends UnlockAttempt {
  const UnlockNoBiometrics(this.outcome);

  final BiometricOutcome outcome;
}

/// The app was locked again meanwhile, or no lock screen was waiting.
final class UnlockInterrupted extends UnlockAttempt {
  const UnlockInterrupted();
}

final class UnlockFailed extends UnlockAttempt {
  const UnlockFailed(this.problem);

  final SessionProblem problem;
}

/// What the privacy screens may ask and do. The only place that depends on
/// which diary is open, and it never says so: every answer fits the open diary
/// as if there were no other one.
abstract interface class PrivacyControls {
  /// For the row of the second PIN.
  Future<bool> hasOtherPin();

  /// [currentPin] is needed if a PIN is set. PIN bytes are always zeroed.
  Future<VaultChange> setPin(Uint8List pin, {Uint8List? currentPin});
  Future<VaultChange> removePin(Uint8List currentPin);

  /// [currentPin] is needed if [hasOtherPin].
  Future<VaultChange> setOtherPin(Uint8List pin, {Uint8List? currentPin});
  Future<VaultChange> removeOtherPin(Uint8List currentPin);

  Future<BiometricState> biometricState();
  Future<BiometricOutcome> enableBiometrics(BiometricPromptText text);
  Future<void> disableBiometrics();

  /// "Delete all data", after the user has confirmed it. The app then shows
  /// the same diary, empty. False if nothing could be opened again.
  Future<bool> eraseData();
}

/// The device behind the session. Tests replace it.
final class SessionDevice {
  const SessionDevice({
    this.openVault = KeyVault.open,
    this.dataDirectory = app_shell.appDataDirectory,
    this.timeSinceBackground = app_shell.timeSinceBackground,
  });

  final Future<KeyVault> Function() openVault;
  final Future<Directory> Function() dataDirectory;
  final Future<Duration?> Function() timeSinceBackground;
}

final sessionDeviceProvider = Provider<SessionDevice>(
  (ref) => const SessionDevice(),
);

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

final privacyControlsProvider = Provider<PrivacyControls>(
  (ref) => ref.watch(sessionProvider.notifier),
);

/// The open diary. Every provider that reads a diary watches this one and
/// lists it in its `dependencies`.
///
/// It has a value only below `SessionScope`, which makes a new container for
/// each opening. So no value of one diary, not even the "previous value" of an
/// `AsyncValue`, can be seen in the other.
final diaryProvider = Provider<RegulaDatabase>(
  (ref) => throw StateError('No diary is open here.'),
  dependencies: const [],
);

/// Opens the diary that belongs to a PIN and drops everything on locking.
///
/// Rules and reasons: `docs/session.md`. Nothing here is ever logged.
class SessionController extends Notifier<SessionState>
    implements PrivacyControls {
  late SessionDevice _device;
  KeyVault? _vault;
  DiaryFiles? _files;
  VaultSession? _session;
  bool _pinSet = false;

  bool _inBackground = false;
  Timer? _lockTimer;

  /// Grows with every lock. Work that began before a lock must not open a
  /// diary after it.
  int _locks = 0;

  Future<void> _last = Future.value();

  /// Opening, closing and erasing never overlap.
  Future<T> _inOrder<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  SessionState build() {
    _device = ref.watch(sessionDeviceProvider);
    // Both diaries are open for a moment, each with its own file.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    RegulaDatabase? diary;
    listenSelf((_, next) => diary = next is SessionOpen ? next.diary : null);
    ref.onDispose(() {
      _locks++;
      _lockTimer?.cancel();
      _session?.close();
      if (diary case final diary?) unawaited(_close(diary));
    });
    unawaited(_inOrder(_start));
    return const SessionStarting();
  }

  /// Tries again after [SessionFailed].
  Future<void> start() {
    if (state is SessionFailed) state = const SessionStarting();
    return _inOrder(_start);
  }

  Future<void> _start() async {
    if (!ref.mounted || state is! SessionStarting) return;
    final locks = _locks;
    try {
      final root = await _device.dataDirectory();
      final files = _files = DiaryFiles(root);
      final appDataExists = files.hasData();
      files.erasing.forEach(files.delete);
      if (!ref.mounted) return;
      ref.read(lockTimeoutProvider.notifier).load(root);

      final vault = _vault = await _device.openVault();
      _pinSet = (await vault.prepare(appDataExists: appDataExists)).pinRequired;
      if (!ref.mounted) return;
      final session = _pinSet ? null : await vault.openWithoutPin();
      if (session == null) {
        _pinSet = true;
        state = const SessionLocked();
      } else {
        await _show(session, locks);
      }
    } on Object catch (error) {
      if (ref.mounted) state = SessionFailed(SessionProblem._of(error));
    }
  }

  // Lock screen.

  /// [pin] is zeroed.
  Future<UnlockAttempt> unlockWithPin(Uint8List pin) => _unlock((vault) async {
    return switch (await vault.unlockWithPin(pin)) {
      Unlocked(:final session) => (session, const UnlockDone()),
      WrongPin(:final wait) => (null, UnlockWrongPin(wait)),
      MustWait(:final remaining) => (null, UnlockMustWait(remaining)),
    };
  }).whenComplete(() => pin.fillRange(0, pin.length, 0));

  Future<UnlockAttempt> unlockWithBiometrics(BiometricPromptText text) =>
      _unlock((vault) async {
        final read = await vault.unlockWithBiometrics(text);
        return (read.session, UnlockNoBiometrics(read.outcome));
      });

  Future<UnlockAttempt> _unlock(
    Future<(VaultSession?, UnlockAttempt)> Function(KeyVault vault) ask,
  ) {
    final locks = _locks;
    return _inOrder(() async {
      if (!ref.mounted || state is! SessionLocked || locks != _locks) {
        return const UnlockInterrupted();
      }
      try {
        final (session, answer) = await ask(_vault!);
        if (session == null) return answer;
        return await _show(session, locks)
            ? const UnlockDone()
            : const UnlockInterrupted();
      } on Object catch (error) {
        return UnlockFailed(SessionProblem._of(error));
      }
    });
  }

  /// What is left of the waiting time after wrong PINs.
  Future<Duration> remainingWait() async =>
      await _vault?.remainingWait() ?? Duration.zero;

  /// Opens the diary of [session]. False if the app was locked meanwhile.
  Future<bool> _show(VaultSession session, int locks) async {
    RegulaDatabase? diary;
    try {
      if (locks == _locks) diary = await _openDiary(session);
    } on Object {
      session.close();
      rethrow;
    }
    if (diary == null || locks != _locks) {
      session.close();
      if (diary != null) await _close(diary);
      return false;
    }
    _session = session;
    state = SessionOpen(diary);
    return true;
  }

  Future<RegulaDatabase> _openDiary(VaultSession session) async {
    final files = _files!;
    final own = session.diary;
    final diary = await _openSlot(
      own.slot,
      DatabaseKey(own.bytes),
      // The welcome screens run only in the first diary. In the other one
      // they would show up right after a PIN.
      skipWelcome: !session.isPrimary,
    );
    if (session.otherDiary case final other?
        when !files.database(other.slot).existsSync() ||
            files.erasing.contains(other.slot)) {
      try {
        await _close(
          await _openSlot(
            other.slot,
            DatabaseKey(other.bytes),
            skipWelcome: true,
          ),
        );
      } on Object {
        // This diary is fine. The next opening tries again.
      }
    }
    return diary;
  }

  /// Opens or creates one diary and finishes an erasure that was cut short.
  /// Clears [key].
  Future<RegulaDatabase> _openSlot(
    int slot,
    DatabaseKey key, {
    required bool skipWelcome,
  }) async {
    final files = _files!;
    final RegulaDatabase diary;
    final bool erased;
    try {
      erased = files.erasing.contains(slot);
      if (erased) files.delete(slot);
      diary = await RegulaDatabase.open(files.database(slot), key);
    } finally {
      key.clear();
    }
    if (erased) {
      try {
        await diary.setUpLabels(const {});
        files.finishErasing(slot);
      } on Object {
        await _close(diary);
        rethrow;
      }
      return diary;
    }
    try {
      // On a diary with a label list both calls do the same.
      await (skipWelcome
          ? diary.setUpLabels(const {})
          : diary.updateLabelCatalog());
    } on DatabaseFailure {
      // A full phone must not keep the user from reading the diary.
    }
    return diary;
  }

  static Future<void> _close(RegulaDatabase diary) async {
    try {
      await diary.close();
    } on DatabaseFailure {
      // Nothing the user could do. The diary is not used again.
    }
  }

  // Locking.

  /// Drops the open diary and its key at once. Without a PIN there is no lock
  /// and nothing happens.
  void lock() {
    if (!_pinSet) return;
    _locks++;
    _session?.close();
    _session = null;
    if (state case SessionOpen(:final diary)) {
      state = const SessionLocked();
      unawaited(_inOrder(() => _close(diary)));
    }
  }

  /// The app is in the background, not merely behind a system window.
  void appLeft() {
    _inBackground = true;
    _lockTimer?.cancel();
    final timeout = ref.read(lockTimeoutProvider).duration;
    if (timeout == Duration.zero) {
      lock();
    } else {
      // The system may stop the process, so [appReturned] checks again.
      _lockTimer = Timer(timeout, lock);
    }
  }

  /// The app is in front again. Its content may be shown when this is done.
  Future<void> appReturned() async {
    if (!_inBackground) return;
    _inBackground = false;
    _lockTimer?.cancel();
    if (state is SessionFailed) return start();
    if (!_pinSet) return;
    Duration? away;
    try {
      away = await _device.timeSinceBackground().timeout(
        const Duration(seconds: 2),
      );
    } on Object {
      // Unknown counts as too long.
    }
    if (!ref.mounted) return;
    if (away == null || away >= ref.read(lockTimeoutProvider).duration) lock();
  }

  // PrivacyControls.

  static const _notAccepted = ChangeNotAccepted(Duration.zero);

  Future<T> _withSession<T>(
    Future<T> Function(KeyVault vault, VaultSession session) action, {
    required T ifLocked,
  }) async {
    final session = _session;
    if (session == null) return ifLocked;
    try {
      return await action(_vault!, session);
    } on VaultFailure catch (failure) {
      if (failure != VaultFailure.staleSession) rethrow;
      lock();
      return ifLocked;
    } on StateError {
      // The lock closed the session while the vault was working.
      if (identical(session, _session)) rethrow;
      return ifLocked;
    }
  }

  Future<VaultChange> _change(
    List<Uint8List?> pins,
    Future<VaultChange> Function(KeyVault vault, VaultSession session) action,
  ) => _withSession(action, ifLocked: _notAccepted).whenComplete(() {
    for (final pin in pins) {
      pin?.fillRange(0, pin.length, 0);
    }
  });

  @override
  Future<bool> hasOtherPin() => _withSession(
    (vault, session) => vault.hasOtherPin(session),
    ifLocked: false,
  );

  @override
  Future<VaultChange> setPin(Uint8List pin, {Uint8List? currentPin}) =>
      _change([pin, currentPin], (vault, session) async {
        final change = await vault.setPin(session, pin, currentPin: currentPin);
        if (change is ChangeDone) _pinSet = true;
        return change;
      });

  @override
  Future<VaultChange> removePin(Uint8List currentPin) =>
      _change([currentPin], (vault, session) async {
        final change = await vault.removePin(session, currentPin: currentPin);
        if (change is ChangeDone) {
          _pinSet = false;
          // Locked while the vault was writing: no PIN opens it any more.
          if (ref.mounted && state is SessionLocked) {
            state = const SessionStarting();
            await _inOrder(_start);
          }
        }
        return change;
      });

  @override
  Future<VaultChange> setOtherPin(Uint8List pin, {Uint8List? currentPin}) =>
      _change(
        [pin, currentPin],
        (vault, session) =>
            vault.setOtherPin(session, pin, currentPin: currentPin),
      );

  @override
  Future<VaultChange> removeOtherPin(Uint8List currentPin) => _change([
    currentPin,
  ], (vault, session) => vault.removeOtherPin(session, currentPin: currentPin));

  @override
  Future<BiometricState> biometricState() async =>
      await _vault?.biometricState() ?? BiometricState.unavailable;

  @override
  Future<BiometricOutcome> enableBiometrics(BiometricPromptText text) =>
      _withSession(
        (vault, session) => vault.enableBiometrics(session, text),
        ifLocked: BiometricOutcome.unavailable,
      );

  @override
  Future<void> disableBiometrics() => _withSession(
    (vault, session) => vault.disableBiometrics(session),
    ifLocked: null,
  );

  /// Erases the open diary. From the first diary also the other one, whose key
  /// it holds. The other way round nothing outside the open diary is touched.
  @override
  Future<bool> eraseData() async {
    final session = _session;
    final open = state;
    if (session == null || open is! SessionOpen) return false;
    final files = _files!;
    final own = session.diary;
    final other = session.otherDiary;
    try {
      files.startErasing({own.slot, ?other?.slot});
    } on FileSystemException {
      return false;
    }
    // Copies, because a lock zeroes the session while this goes on.
    final ownKey = DatabaseKey(own.bytes);
    final otherKey = other == null ? null : DatabaseKey(other.bytes);
    final locks = _locks;
    state = const SessionStarting();

    return _inOrder(() async {
      await _close(open.diary);
      // Side by side, so both diaries take about the same time.
      final otherDone = other == null
          ? Future<void>.value()
          : _openSlot(other.slot, otherKey!, skipWelcome: true).then(
              _close,
              // The mark stays, so the next opening finishes it.
              onError: (Object _) {},
            );
      RegulaDatabase? diary;
      Object? problem;
      try {
        diary = await _openSlot(own.slot, ownKey, skipWelcome: true);
      } on Object catch (error) {
        problem = error;
      }
      await otherDone;

      if (diary != null && locks == _locks) {
        state = SessionOpen(diary);
        return true;
      }
      if (diary != null) await _close(diary);
      if (!ref.mounted) return false;
      _session?.close();
      _session = null;
      state = _pinSet || problem == null
          ? const SessionLocked()
          : SessionFailed(SessionProblem._of(problem));
      return diary != null;
    });
  }
}
