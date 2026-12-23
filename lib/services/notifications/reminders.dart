import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/services/file_protection.dart';
import 'package:regula/services/notifications/notification_channel.dart';

/// The daily reminder as the settings screen shows it.
class DailyReminder {
  const DailyReminder({
    this.on = false,
    this.time = const ClockTime(21, 0),
    this.access = NotificationAccess.askable,
  });

  /// What the user chose. With [access] missing nothing is shown all the same.
  final bool on;
  final ClockTime time;
  final NotificationAccess access;

  DailyReminder _with({
    bool? on,
    ClockTime? time,
    NotificationAccess? access,
  }) => DailyReminder(
    on: on ?? this.on,
    time: time ?? this.time,
    access: access ?? this.access,
  );
}

/// The answer to turning the reminder on.
enum ReminderChange {
  done,

  /// The user said no. Trying again asks again.
  denied,

  /// The system does not ask any more. Only its settings help.
  deniedForGood,

  /// Switched off in the system settings.
  switchedOff,

  /// The choice could not be stored or planned. Nothing changed.
  failed,
}

/// The reminders of this device. They belong to no diary, and nothing here
/// knows which one is open. Rules and reasons: `docs/notifications.md`.
final remindersProvider = NotifierProvider<Reminders, DailyReminder>(
  Reminders.new,
);

/// The clock on the wall. Tests replace it.
final localNowProvider = Provider<LocalMoment Function()>(
  (ref) =>
      () => LocalMoment.fromDateTime(DateTime.now()),
);

class Reminders extends Notifier<DailyReminder> {
  /// The phone answers at once. Without an answer the next call gets its turn.
  static const _patience = Duration(seconds: 5);

  NotificationChannel get _channel => ref.read(notificationChannelProvider);
  LocalMoment get _now => ref.read(localNowProvider)();

  /// EPERM, the answer of iOS for a protected file on a locked phone.
  static const _notPermitted = 1;

  Directory? _folder;
  NotificationText? _text;

  /// The day of the last known record for "today". Only in memory: a file would
  /// be a trace of the record. Belongs to the device, not to a diary.
  Day? _loggedOn;

  /// Set while "Delete all data" has not cleared the reminders. Nothing is
  /// planned before that is done. Called when it is.
  void Function()? _clearing;

  Future<void> _last = Future.value();

  String get _path => '${_folder!.path}/reminder';

  @override
  DailyReminder build() => const DailyReminder();

  /// Planning and clearing never overlap. An open clearing comes first, and
  /// nothing happens before the stored choice is known.
  Future<T> _inOrder<T>(Future<T> Function() action, {required T ifNot}) {
    final result = _last.then((_) async {
      if (!ref.mounted || _folder == null) return ifNot;
      try {
        await _finishClearing();
        return ref.mounted ? await action() : ifNot;
      } on Exception {
        // The next call tries again.
        return ifNot;
      }
    });
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  // For the start of the app.

  /// Called by the session at the start, before any PIN.
  void load(Directory appData) {
    _folder = Directory('${appData.path}/settings');
    try {
      final stored = _read();
      state = state._with(on: stored?.on ?? false, time: stored?.time);
    } on FileSystemException {
      // The phone is locked. The session fails too and calls again later.
      _folder = null;
      return;
    }
    unawaited(refresh());
  }

  /// Called when the app language is known and whenever it changes.
  void useText(NotificationText text) {
    _text = text;
    unawaited(refresh());
  }

  /// Plans the next 30 days again. Called whenever the app comes to the front.
  Future<void> refresh() => _inOrder(() async {
    final text = _text;
    if (text == null) return;
    final access = await _channel.access().timeout(_patience);
    if (!ref.mounted) return;
    state = state._with(access: access);
    final planned = await _planned(NotificationKind.daily);
    _noticeSkipped(planned);
    await _planDaily(planned);
    // The language may be another one now.
    const other = NotificationKind.subscription;
    final trial = await _planned(other);
    if (trial.isNotEmpty) await _plan(other, trial, text);
  }, ifNot: null);

  // For the settings screen.

  /// Asks for the permission if it is missing. [loggedToday] tells whether the
  /// open diary has a record for today.
  Future<ReminderChange> enableDailyReminder({
    required bool loggedToday,
  }) async {
    try {
      var access = await _channel.access().timeout(_patience);
      // Not in order and without a limit: the question can stay open for long,
      // and "Delete all data" must not wait for it.
      if (access != NotificationAccess.granted) {
        access = await _channel.requestAccess();
      }
      if (!ref.mounted) return ReminderChange.failed;
      state = state._with(access: access);
      switch (access) {
        case NotificationAccess.granted:
          break;
        case NotificationAccess.askable:
          return ReminderChange.denied;
        case NotificationAccess.refused:
          return ReminderChange.deniedForGood;
        case NotificationAccess.switchedOff:
          return ReminderChange.switchedOff;
      }
    } on Exception {
      return ReminderChange.failed;
    }
    return await _choose(on: true, loggedToday: loggedToday)
        ? ReminderChange.done
        : ReminderChange.failed;
  }

  /// False if it failed. The reminder then stays on.
  Future<bool> disableDailyReminder() => _choose(on: false);

  /// False if it failed. The old time then stays.
  Future<bool> setReminderTime(ClockTime time, {required bool loggedToday}) =>
      _choose(time: time, loggedToday: loggedToday);

  // For the screens that store a record.

  /// Drops the reminder of today. To be called after every record for today,
  /// and when the log screen opens on a day that has one. In every diary alike.
  Future<void> noteLoggedToday() => _inOrder(() async {
    _loggedOn = _now.day;
    if (state.on) await _planDaily(const []);
  }, ifNot: null);

  // For the store. Not used yet: nothing tells when a trial ends.

  /// Plans the only reminder about the end of a trial. Never asks for the
  /// permission.
  Future<void> planTrialEndReminder(Day trialEnd) => _inOrder(() async {
    final text = _text;
    if (text == null) return;
    final moment = trialEndReminder(trialEnd: trialEnd, now: _now);
    await _plan(NotificationKind.subscription, [?moment], text);
  }, ifNot: null);

  // For the session.

  /// Part of "Delete all data": switches the reminder off and drops all that is
  /// planned or shown. Calls [onDone] when that is done. If it fails, every
  /// later call here tries again before it does anything else.
  Future<void> clear({void Function()? onDone}) {
    _clearing = onDone ?? () {};
    return _inOrder(() async {}, ifNot: null);
  }

  Future<void> _finishClearing() async {
    final done = _clearing;
    if (done == null) return;
    state = DailyReminder(access: state.access);
    _loggedOn = null;
    _remove();
    await _channel.clear().timeout(_patience);
    done();
    _clearing = null;
  }

  Future<bool> _choose({bool? on, ClockTime? time, bool loggedToday = false}) =>
      _inOrder(() async {
        final before = state;
        final next = before._with(on: on, time: time);
        try {
          final planned = await _planned(NotificationKind.daily);
          _noticeSkipped(planned);
          if (loggedToday) _loggedOn = _now.day;
          await _store(next);
          if (!ref.mounted) return false;
          state = next;
          await _planDaily(planned);
          return true;
        } on Exception {
          if (!ref.mounted) return false;
          state = before;
          await _store(before);
          return false;
        }
      }, ifNot: false);

  Future<List<LocalMoment>> _planned(NotificationKind kind) =>
      _channel.planned(kind).timeout(_patience);

  Future<void> _plan(
    NotificationKind kind,
    List<LocalMoment> moments,
    NotificationText text,
  ) => _channel.plan(kind, moments, text).timeout(_patience);

  /// A record noted by an earlier process shows only in its plan. Read before
  /// the time changes, the plan was made for the old one.
  void _noticeSkipped(List<LocalMoment> planned) {
    if (state.on &&
        isTodaySkipped(planned: planned, now: _now, time: state.time)) {
      _loggedOn = _now.day;
    }
  }

  Future<void> _planDaily(List<LocalMoment> planned) async {
    final text = _text;
    if (text == null) return;
    final now = _now;
    await _plan(NotificationKind.daily, [
      if (state.on)
        ...dailyReminders(
          now: now,
          time: state.time,
          skipToday: _loggedOn == now.day,
          planned: planned,
        ),
    ], text);
  }

  // The file: `on 21:00` or `off 21:00`.

  /// Null if there is none. One that cannot be read means off and is removed,
  /// or the reminder could never be changed again. Throws only if iOS keeps the
  /// file closed because the phone is locked.
  ({bool on, ClockTime time})? _read() {
    if (FileSystemEntity.typeSync(_path) == FileSystemEntityType.notFound) {
      return null;
    }
    try {
      final match = RegExp(r'^(on|off) ([01]\d|2[0-3]):([0-5]\d)$')
          .firstMatch(File(_path).readAsStringSync());
      if (match != null) {
        return (
          on: match[1] == 'on',
          time: ClockTime(int.parse(match[2]!), int.parse(match[3]!)),
        );
      }
    } on FileSystemException catch (error) {
      if (Platform.isIOS && error.osError?.errorCode == _notPermitted) rethrow;
      // Also thrown for bytes that are not UTF-8.
    }
    try {
      _remove();
    } on FileSystemException {
      // The next choice tries again.
    }
    return null;
  }

  Future<void> _store(DailyReminder reminder) async {
    final folder = _folder!;
    await folder.create(recursive: true);
    await protectDirectory(folder);
    if (FileSystemEntity.isDirectorySync(_path)) _remove();
    final draft = File('$_path.new');
    await draft.writeAsString(
      '${reminder.on ? 'on' : 'off'} ${reminder.time}',
      flush: true,
    );
    await draft.rename(_path);
  }

  void _remove() {
    if (FileSystemEntity.typeSync(_path) == FileSystemEntityType.notFound) {
      return;
    }
    File(_path).deleteSync(recursive: true);
  }
}
