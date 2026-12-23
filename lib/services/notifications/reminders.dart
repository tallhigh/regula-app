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
  NotificationChannel get _channel => ref.read(notificationChannelProvider);
  LocalMoment get _now => ref.read(localNowProvider)();

  Directory? _folder;
  NotificationText? _text;

  /// False while the stored choice is unknown. Plans are left alone then.
  bool _loaded = false;
  Future<void> _last = Future.value();

  File get _file => File('${_folder!.path}/reminder');

  @override
  DailyReminder build() => const DailyReminder();

  /// Planning and clearing never overlap.
  Future<T> _inOrder<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  // For the start of the app.

  /// Called by the session at the start, before any PIN.
  void load(Directory appData) {
    _folder = Directory('${appData.path}/settings');
    try {
      if (_file.existsSync()) {
        final (:on, :time) = _parse(_file.readAsStringSync());
        state = state._with(on: on, time: time);
      }
      _loaded = true;
    } on FileSystemException {
      // Try again at the next start.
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
    if (!ref.mounted || !_loaded || text == null) return;
    try {
      final access = await _channel.access();
      if (!ref.mounted) return;
      state = state._with(access: access);
      await _planDaily(skipToday: state.on && await _isTodaySkipped());
      // The language may be another one now.
      const other = NotificationKind.subscription;
      final planned = await _channel.planned(other);
      if (planned.isNotEmpty) await _channel.plan(other, planned, text);
    } on Exception {
      // The next return to the app tries again.
    }
  });

  // For the settings screen.

  /// Asks for the permission if it is missing. [loggedToday] tells whether the
  /// open diary has a record for today.
  Future<ReminderChange> enableDailyReminder({
    required bool loggedToday,
  }) async {
    try {
      var access = await _channel.access();
      // Not in order: the question can stay open for long, and "Delete all
      // data" must not wait for it.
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
    return await _choose(on: true, skipToday: loggedToday)
        ? ReminderChange.done
        : ReminderChange.failed;
  }

  /// False if it failed. The reminder then stays on.
  Future<bool> disableDailyReminder() => _choose(on: false, skipToday: false);

  /// False if it failed. The old time then stays.
  Future<bool> setReminderTime(ClockTime time, {required bool loggedToday}) =>
      _choose(time: time, skipToday: loggedToday);

  // For the screens that store a record.

  /// Drops the reminder of today. To be called after every record for today,
  /// in every diary alike.
  Future<void> noteLoggedToday() => _inOrder(() async {
    if (!ref.mounted || !state.on) return;
    try {
      await _planDaily(skipToday: true);
    } on Exception {
      // At worst one reminder too many.
    }
  });

  // For the store. Not used yet: nothing tells when a trial ends.

  /// Plans the only reminder about the end of a trial. Never asks for the
  /// permission.
  Future<void> planTrialEndReminder(Day trialEnd) => _inOrder(() async {
    final text = _text;
    if (!ref.mounted || text == null) return;
    final moment = trialEndReminder(trialEnd: trialEnd, now: _now);
    await _channel.plan(NotificationKind.subscription, [?moment], text);
  });

  // For the session.

  /// Part of "Delete all data": switches the reminder off and drops all that is
  /// planned or shown. Throws if that failed, the session then tries again.
  Future<void> clear() => _inOrder(() async {
    if (_file.existsSync()) _file.deleteSync();
    if (ref.mounted) {
      state = DailyReminder(access: state.access);
      _loaded = true;
    }
    await _channel.clear();
  });

  Future<bool> _choose({bool? on, ClockTime? time, required bool skipToday}) =>
      _inOrder(() async {
        if (!ref.mounted || !_loaded) return false;
        final before = state;
        final next = before._with(on: on, time: time);
        try {
          // Before the new time is known: whether today was dropped can only be
          // told with the old one.
          final skip = skipToday || await _isTodaySkipped();
          await _store(next);
          if (!ref.mounted) return false;
          state = next;
          await _planDaily(skipToday: skip);
          return true;
        } on Exception {
          if (!ref.mounted) return false;
          state = before;
          try {
            await _store(before);
          } on Exception {
            // The start of the app reads what is there.
          }
          return false;
        }
      });

  Future<bool> _isTodaySkipped() async => isTodaySkipped(
    planned: await _channel.planned(NotificationKind.daily),
    now: _now,
    time: state.time,
  );

  Future<void> _planDaily({required bool skipToday}) async {
    final text = _text;
    if (text == null) return;
    await _channel.plan(NotificationKind.daily, [
      if (state.on)
        ...dailyReminders(now: _now, time: state.time, skipToday: skipToday),
    ], text);
  }

  /// `on 21:00` or `off 21:00`.
  Future<void> _store(DailyReminder reminder) async {
    final folder = _folder!;
    await folder.create(recursive: true);
    await protectDirectory(folder);
    final draft = File('${_file.path}.new');
    await draft.writeAsString(
      '${reminder.on ? 'on' : 'off'} ${reminder.time}',
      flush: true,
    );
    await draft.rename(_file.path);
  }

  /// Off for anything that cannot be read.
  static ({bool on, ClockTime? time}) _parse(String text) {
    final match = RegExp(r'^(on|off) ([01]\d|2[0-3]):([0-5]\d)$')
        .firstMatch(text);
    if (match == null) return (on: false, time: null);
    return (
      on: match[1] == 'on',
      time: ClockTime(int.parse(match[2]!), int.parse(match[3]!)),
    );
  }
}
