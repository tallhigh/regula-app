import 'dart:typed_data';

import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/key_vault/secure_store.dart';
import 'package:regula/services/key_vault/vault_failure.dart';

/// Whether a diary is open. Nothing here tells which of the two it is.
sealed class SessionState {
  const SessionState();
}

/// The app starts. Nothing can be shown yet.
final class SessionStarting extends SessionState {
  const SessionStarting();
}

/// The confirmed erasure runs. No lock screen, no PIN and no face is asked for.
/// [SessionOpen.afterErasing] or [SessionFailed] tells how it ended.
final class SessionErasing extends SessionState {
  const SessionErasing();
}

final class SessionLocked extends SessionState {
  const SessionLocked();
}

final class SessionOpen extends SessionState {
  const SessionOpen(this.diary, {this.afterErasing = false});

  /// Screens use `diaryProvider` instead.
  final RegulaDatabase diary;

  /// The diary is empty because "Delete all data" or [LockControls.startOver]
  /// has just finished.
  final bool afterErasing;
}

/// The start or an erasure failed. [LockControls.retry] tries again, and so
/// does coming back to the app.
final class SessionFailed extends SessionState {
  const SessionFailed(this.problem);

  final SessionProblem problem;
}

enum SessionProblem implements Exception {
  /// The phone is locked, its storage cannot be read now.
  deviceLocked,

  /// There is a diary but its key is gone.
  keyMissing,

  /// The vault or the diary cannot be read, or the file of the diary is lost.
  damaged,

  /// A newer app version wrote the diary.
  newerVersion,

  /// Any other error of the storage, a full one for example.
  storage;

  /// SQLITE_CORRUPT, the low byte of an extended code:
  /// https://sqlite.org/rescode.html#corrupt.
  static const _sqliteCorrupt = 11;

  static SessionProblem of(Object error) => switch (error) {
    SessionProblem() => error,
    VaultFailure.deviceLocked => deviceLocked,
    VaultFailure.missing => keyMissing,
    VaultFailure.damaged => damaged,
    DatabaseFailure(kind: DatabaseFailureKind.keyRejected) => damaged,
    DatabaseFailure(kind: DatabaseFailureKind.unsupportedSchema) =>
      newerVersion,
    // A file that was cut off: its first page is sound, the rest is missing.
    DatabaseFailure(:final resultCode?)
        when resultCode & 0xff == _sqliteCorrupt =>
      damaged,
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

/// For the lock screen and the screen of a failed start.
abstract interface class LockControls {
  /// [pin] is zeroed.
  Future<UnlockAttempt> unlockWithPin(Uint8List pin);
  Future<UnlockAttempt> unlockWithBiometrics(BiometricPromptText text);

  /// Goes on with an empty diary in place of one that is lost or damaged, after
  /// the user has confirmed it. For [UnlockFailed] and [SessionFailed] with
  /// [SessionProblem.damaged].
  ///
  /// [pin] is the PIN of that diary, zeroed here and counted like any other
  /// try. Leave it out after [SessionFailed]. A PIN can be set there too, if an
  /// erasure has failed: the answer is then [UnlockInterrupted], nothing
  /// happens, and [retry] leads to the lock screen.
  ///
  /// The diary is looked at once more. One that opens is not touched and simply
  /// shown: [UnlockDone] with [SessionOpen.afterErasing] false.
  Future<UnlockAttempt> startOver([Uint8List? pin]);
  Future<BiometricState> biometricState();

  /// What is left of the waiting time after wrong PINs.
  Future<Duration> remainingWait();

  /// Drops the open diary and its key at once. Without a PIN there is no lock
  /// and nothing happens.
  void lock();

  /// Tries again after [SessionFailed]. Does nothing in any other state.
  Future<void> retry();
}

/// For the widget around the whole app. The lock screen uses [appReturned], to
/// wait for the decision before it asks for face or finger. Nothing else.
abstract interface class LifecycleControls {
  /// The app is in the background, not merely behind a system window.
  void appLeft();

  /// The app is in front again. Its content may be shown when this is done.
  /// Answers that are still open from an earlier return are waited for too.
  /// A decision to lock breaks off an unlocking that began before it.
  Future<void> appReturned();

  void lock();
}

/// What the privacy screens may ask and do. The only place that depends on
/// which diary is open, and it never says so: every answer fits the open diary
/// as if there were no other one.
abstract interface class PrivacyControls {
  /// Whether the app asks for a PIN. The same in both diaries: the other one
  /// only opens with a PIN.
  Future<bool> hasPin();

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
  /// the same diary, empty, see [SessionErasing]. False if it failed. If
  /// nothing was erased at all, the diary stays open.
  Future<bool> eraseData();
}
