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
import 'package:regula/services/key_vault/vault_crypto.dart';
import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/diary_files.dart';
import 'package:regula/services/session/lock_timeout.dart';
import 'package:regula/services/session/sealed_keys.dart';
import 'package:regula/services/session/session_types.dart';

/// The device behind the session. Tests replace it.
final class SessionDevice {
  const SessionDevice({
    this.openVault = KeyVault.open,
    this.loadCrypto = VaultCrypto.load,
    this.dataDirectory = app_shell.appDataDirectory,
    this.takeBackgroundTime = app_shell.takeBackgroundTime,
    this.openDiary = RegulaDatabase.open,
  });

  final Future<KeyVault> Function() openVault;

  /// For the keys of the databases. The vault has its own.
  final Future<VaultCrypto> Function() loadCrypto;
  final Future<Directory> Function() dataDirectory;
  final Future<Duration?> Function() takeBackgroundTime;
  final Future<RegulaDatabase> Function(File file, DatabaseKey key) openDiary;
}

final sessionDeviceProvider = Provider<SessionDevice>(
  (ref) => const SessionDevice(),
);

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);

/// Opens the diary that belongs to a PIN and drops everything on locking.
///
/// Rules and reasons: `docs/session.md`. Nothing here is ever logged.
///
/// Only `session.dart` and tests import this file.
class SessionController extends Notifier<SessionState>
    implements LockControls, LifecycleControls, PrivacyControls {
  late SessionDevice _device;
  KeyVault? _vault;
  DiaryFiles? _files;
  SealedKeys? _keys;
  VaultSession? _session;
  bool _pinSet = false;

  bool _inBackground = false;
  Timer? _lockTimer;

  /// Done when every return so far has been decided. Null if none is open.
  Future<void>? _returns;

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

  @override
  Future<void> retry() async {
    if (state is! SessionFailed) return;
    state = const SessionStarting();
    await _inOrder(_start);
  }

  Future<void> _start() async {
    if (!ref.mounted || state is! SessionStarting) return;
    final locks = _locks;
    try {
      final root = await _device.dataDirectory();
      final files = _files = DiaryFiles(root);
      final hasData = files.hasData();
      // Otherwise every diary answers with the problem of the mark once its PIN
      // is known, see [startOver].
      final readable = files.canReadErasing;
      if (readable) files.erasing.forEach(files.delete);
      if (!ref.mounted) return;
      ref.read(lockTimeoutProvider.notifier).load(root);
      ref.read(remindersProvider.notifier).load(root);
      ref.read(onboardingProvider.notifier).load(root);
      if (readable && files.erasingReminders) await _clearReminders();
      if (!ref.mounted) return;

      _keys = SealedKeys(await _device.loadCrypto(), files);
      final vault = _vault = await _device.openVault();
      final prepared = await vault.prepare(
        appDataExists: hasData || files.made && await _isThere(vault),
      );
      _pinSet = prepared.pinRequired;
      // A mark next to a new vault is a leftover, from a phone backup maybe.
      if (prepared.created) files.forgetMade();
      if (!ref.mounted) return;
      final session = _pinSet ? null : await vault.openWithoutPin();
      if (session == null) {
        _pinSet = true;
        state = const SessionLocked();
      } else {
        await _show(session, locks);
      }
    } on Object catch (error) {
      if (ref.mounted) state = SessionFailed(SessionProblem.of(error));
    }
  }

  /// The mark that both diaries were made goes away with the app. So next to a
  /// vault it means that the diaries are lost, not that the app is new. Without
  /// a vault it means nothing, it may come from a phone backup.
  static Future<bool> _isThere(KeyVault vault) async {
    try {
      await vault.remainingWait();
      return true;
    } on VaultFailure catch (failure) {
      // `prepare` runs into any other failure too and reports it.
      return failure != VaultFailure.missing;
    }
  }

  // Lock screen.

  @override
  Future<UnlockAttempt> unlockWithPin(Uint8List pin) =>
      _unlock((vault) => _askPin(vault, pin)).whenComplete(() => _zero(pin));

  static Future<(VaultSession?, UnlockAttempt)> _askPin(
    KeyVault vault,
    Uint8List pin,
  ) async => switch (await vault.unlockWithPin(pin)) {
    Unlocked(:final session) => (session, const UnlockDone()),
    WrongPin(:final wait) => (null, UnlockWrongPin(wait)),
    MustWait(:final remaining) => (null, UnlockMustWait(remaining)),
  };

  static void _zero(Uint8List pin) => pin.fillRange(0, pin.length, 0);

  @override
  Future<UnlockAttempt> startOver([Uint8List? pin]) =>
      _unlock(startOver: true, (vault) async {
        if (pin != null) return _askPin(vault, pin);
        // Null if a PIN is set, so this is no way around it.
        return (await vault.openWithoutPin(), const UnlockInterrupted());
      }).whenComplete(() {
        if (pin != null) _zero(pin);
      });

  @override
  Future<UnlockAttempt> unlockWithBiometrics(BiometricPromptText text) =>
      _unlock((vault) async {
        final read = await vault.unlockWithBiometrics(text);
        return (read.session, UnlockNoBiometrics(read.outcome));
      });

  Future<UnlockAttempt> _unlock(
    Future<(VaultSession?, UnlockAttempt)> Function(KeyVault vault) ask, {
    bool startOver = false,
  }) {
    final locks = _locks;
    return _inOrder(() async {
      if (!ref.mounted || locks != _locks) return const UnlockInterrupted();
      final waiting = switch (state) {
        SessionLocked() => true,
        SessionFailed(problem: SessionProblem.damaged) => startOver,
        _ => false,
      };
      if (!waiting) return const UnlockInterrupted();
      try {
        final (session, answer) = await ask(_vault!);
        if (session == null) return answer;
        return await _show(session, locks, startOver: startOver)
            ? const UnlockDone()
            : const UnlockInterrupted();
      } on Object catch (error) {
        final problem = SessionProblem.of(error);
        if (ref.mounted) {
          if (state case SessionFailed(problem: final old)
              when old != problem) {
            state = SessionFailed(problem);
          }
        }
        return UnlockFailed(problem);
      }
    });
  }

  @override
  Future<Duration> remainingWait() async =>
      await _vault?.remainingWait() ?? Duration.zero;

  /// Opens the diary of [session]. False if the app was locked meanwhile.
  ///
  /// With [startOver] a damaged one is replaced. Nothing but the failure of
  /// this very opening leads there, so a sound diary cannot be erased.
  Future<bool> _show(
    VaultSession session,
    int locks, {
    bool startOver = false,
  }) async {
    RegulaDatabase? diary;
    var emptied = false;
    try {
      if (locks == _locks) {
        try {
          diary = await _openDiary(session);
        } on Object catch (error) {
          if (!startOver ||
              locks != _locks ||
              SessionProblem.of(error) != SessionProblem.damaged) {
            rethrow;
          }
          await _giveUp(session);
          diary = await _openDiary(session);
          emptied = true;
        }
      }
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
    state = SessionOpen(diary, afterErasing: emptied);
    return true;
  }

  /// Marks the damaged diary in [slot] for erasure. The next opening replaces
  /// it, also if the app stops in between.
  ///
  /// If the mark of an earlier erasure is what cannot be read, that erasure is
  /// completed, from either diary: both are emptied. But the mark may be one of
  /// a newer app version, so nothing is erased next to anything else of it.
  Future<void> _giveUp(VaultSession session) async {
    final files = _files!;
    if (!files.erasingUnknown) {
      return files.startErasing({session.diary.slot}, reminders: false);
    }
    if (_keys!.isNewer(0) || _keys!.isNewer(1)) {
      throw SessionProblem.newerVersion;
    }
    for (final key in [session.diary, ?session.otherDiary]) {
      await _requireNoneNewer(key);
    }
    files.eraseAllForUnknown();
    await _clearReminders();
    files.erasing.forEach(files.delete);
  }

  /// Throws if a newer app version wrote the diary of [vaultKey], or if that
  /// cannot be told now. A lost or damaged diary has nothing to tell.
  Future<void> _requireNoneNewer(DiaryKey vaultKey) async {
    final files = _files!;
    final slot = vaultKey.slot;
    if (!files.has(slot) || files.isCut(slot)) return;
    try {
      final key = _keys!.read(slot, vaultKey.bytes);
      try {
        await _close(await _device.openDiary(files.database(slot), key));
      } finally {
        key.clear();
      }
    } on Object catch (error) {
      if (SessionProblem.of(error) != SessionProblem.damaged) rethrow;
    }
  }

  Future<RegulaDatabase> _openDiary(VaultSession session) async {
    final files = _files!;
    final diary = await _openSlot(
      _copy(session.diary),
      // The welcome screens run only in the first diary. In the other one
      // they would show up right after a PIN.
      skipWelcome: !session.isPrimary,
    );
    if (session.otherDiary case final other?) {
      try {
        if (files.erasing.contains(other.slot) ||
            !files.made && !files.has(other.slot)) {
          await _close(await _openSlot(_copy(other), skipWelcome: true));
        }
        if (!files.made) await files.markMade();
      } on Object {
        // This diary is fine. The next opening tries again.
      }
    }
    return diary;
  }

  static DiaryKey _copy(DiaryKey key) =>
      DiaryKey(key.slot, Uint8List.fromList(key.bytes));

  /// Opens one diary and finishes an erasure that was cut short. Creates the
  /// file only then and on the first start: a file that is lost later is an
  /// error, never a new empty diary. A new file always gets a new key. Zeroes
  /// [vaultKey].
  Future<RegulaDatabase> _openSlot(
    DiaryKey vaultKey, {
    required bool skipWelcome,
  }) async {
    final files = _files!;
    final slot = vaultKey.slot;
    final RegulaDatabase diary;
    final bool erased;
    try {
      erased = files.erasing.contains(slot);
      if (!erased && files.isCut(slot)) throw SessionProblem.damaged;
      final fresh = erased || !files.has(slot);
      if (!erased && fresh && files.made) throw SessionProblem.damaged;
      if (fresh) files.delete(slot);
      final key = fresh
          ? await _keys!.create(slot, vaultKey.bytes)
          : _keys!.read(slot, vaultKey.bytes);
      try {
        diary = await _device.openDiary(files.database(slot), key);
      } finally {
        key.clear();
      }
    } finally {
      wipe(vaultKey.bytes);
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

  @override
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

  @override
  void appLeft() {
    // Without a return in between it is still the same absence.
    if (_inBackground) return;
    _inBackground = true;
    final timeout = ref.read(lockTimeoutProvider).duration;
    if (timeout == Duration.zero) {
      lock();
    } else {
      // The system may stop the process, so the return is checked again.
      _lockTimer = Timer(timeout, lock);
    }
  }

  @override
  Future<void> appReturned() {
    if (_inBackground) {
      _inBackground = false;
      _lockTimer?.cancel();
      // One after the other, and none is dropped: an answer still decides when
      // the app has already left again.
      final earlier = _returns;
      final all = earlier == null
          ? _decideReturn()
          : earlier.then((_) => _decideReturn());
      _returns = all;
      unawaited(
        all.whenComplete(() {
          if (identical(all, _returns)) _returns = null;
        }),
      );
    }
    return _returns ?? Future.value();
  }

  Future<void> _decideReturn() async {
    Duration? away;
    try {
      // Asked without a PIN too, because the platform starts anew after it.
      away = await _device.takeBackgroundTime().timeout(
        const Duration(seconds: 2),
      );
    } on Object {
      // Unknown counts as too long.
    }
    if (!ref.mounted) return;
    if (away == null || away >= ref.read(lockTimeoutProvider).duration) lock();
    await retry();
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
  Future<bool> hasPin() async => _pinSet;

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

  /// The same in both diaries, the reminders belong to the device. A failure
  /// does not hold up the diary: the mark stays until the reminders are cleared,
  /// by a later call to them or by the next start.
  Future<void> _clearReminders() async {
    try {
      await ref
          .read(remindersProvider.notifier)
          .clear(onDone: _files!.finishErasingReminders)
          .timeout(const Duration(seconds: 5));
    } on Object {
      // See above.
    }
  }

  /// Erases the open diary and gives it a new key. From the first diary also
  /// the other one, whose vault key it holds. The other way round nothing
  /// outside the open diary is touched.
  @override
  Future<bool> eraseData() async {
    final session = _session;
    final open = state;
    if (session == null || open is! SessionOpen) return false;
    final files = _files!;
    final slots = {session.diary.slot, ?session.otherDiary?.slot};
    try {
      files.startErasing(slots);
    } on FileSystemException {
      return false;
    }
    // Copies, because a lock zeroes the session while this goes on.
    final own = _copy(session.diary);
    final other = switch (session.otherDiary) {
      final other? => _copy(other),
      null => null,
    };
    final locks = _locks;
    state = const SessionErasing();

    return _inOrder(() async {
      await _close(open.diary);
      await _clearReminders();
      // Side by side, which keeps the times closer but not equal: erasing from
      // the first diary takes about 45 % longer. See `docs/session.md`.
      final otherDone = other == null
          ? Future<void>.value()
          : _openSlot(other, skipWelcome: true).then(
              _close,
              // The mark stays, so the next opening finishes it.
              onError: (Object _) {},
            );
      RegulaDatabase? diary;
      Object? problem;
      try {
        diary = await _openSlot(own, skipWelcome: true);
      } on Object catch (error) {
        problem = error;
      }
      await otherDone;

      if (diary != null && locks == _locks) {
        state = SessionOpen(diary, afterErasing: true);
        return true;
      }
      if (diary != null) await _close(diary);
      if (!ref.mounted) return false;
      _session?.close();
      _session = null;
      state = problem == null
          ? const SessionLocked()
          : SessionFailed(SessionProblem.of(problem));
      return diary != null;
    });
  }
}
