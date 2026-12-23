import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/services/notifications/notification_channel.dart';

/// The notification service of one phone. It outlives the app process.
class FakeNotifications implements NotificationChannel {
  NotificationAccess current = NotificationAccess.granted;

  /// What the user answers to the question of the system.
  NotificationAccess answer = NotificationAccess.granted;
  int questions = 0;
  int clears = 0;

  /// Every call fails while set.
  bool broken = false;

  /// Only [clear] fails while set.
  bool clearBroken = false;

  /// Calls are never answered while set.
  bool silent = false;

  final plans = <NotificationKind, List<LocalMoment>>{};
  final bodies = <NotificationKind, String>{};

  List<LocalMoment> get daily => plans[NotificationKind.daily] ?? const [];
  List<LocalMoment> get subscription =>
      plans[NotificationKind.subscription] ?? const [];
  bool get isEmpty => daily.isEmpty && subscription.isEmpty;

  Future<void> _check() async {
    if (silent) await Completer<void>().future;
    if (broken) throw PlatformException(code: 'notifications');
  }

  @override
  Future<NotificationAccess> access() async {
    await _check();
    return current;
  }

  @override
  Future<NotificationAccess> requestAccess() async {
    await _check();
    questions++;
    return current = answer;
  }

  @override
  Future<List<LocalMoment>> planned(NotificationKind kind) async {
    await _check();
    return [...?plans[kind]];
  }

  @override
  Future<void> plan(
    NotificationKind kind,
    List<LocalMoment> moments,
    NotificationText text,
  ) async {
    await _check();
    plans[kind] = moments;
    bodies[kind] = text.bodyOf(kind);
  }

  @override
  Future<void> clear() async {
    clears++;
    await _check();
    if (clearBroken) throw PlatformException(code: 'broken');
    plans.clear();
  }
}

const testText = NotificationText(
  title: 'title',
  channel: 'channel',
  daily: 'daily',
  subscription: 'subscription',
);

/// `2026-12-23T21:00`.
LocalMoment at(String moment) => LocalMoment(
  Day.parse(moment.substring(0, 10)),
  ClockTime(
    int.parse(moment.substring(11, 13)),
    int.parse(moment.substring(14)),
  ),
);

/// `settings` is protected before anything is written into it.
void answerFileProtection() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('regula/file_protection'),
        (_) async => null,
      );
}
