import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/reminder_schedule.dart';

/// Whether the system shows notifications of the app.
enum NotificationAccess {
  granted,

  /// Not allowed yet. The system can still ask the user.
  askable,

  /// Refused. Only the system settings can change it.
  refused,

  /// Switched off in the system settings.
  switchedOff,
}

/// The separate plans. Planning one leaves the other alone.
enum NotificationKind { daily, subscription }

/// Everything the platform gets to show. Fixed sentences that never change with
/// the records, see `docs/notifications.md`.
class NotificationText {
  const NotificationText({
    required this.title,
    required this.channel,
    required this.daily,
    required this.subscription,
  });

  final String title;

  /// Name of the category in the Android settings.
  final String channel;
  final String daily;
  final String subscription;

  String bodyOf(NotificationKind kind) => switch (kind) {
    NotificationKind.daily => daily,
    NotificationKind.subscription => subscription,
  };
}

/// The notification service of the phone. Tests replace it.
abstract interface class NotificationChannel {
  Future<NotificationAccess> access();

  /// Shows the question of the system, if it still can be asked.
  Future<NotificationAccess> requestAccess();

  /// What is planned and not shown yet, in order.
  Future<List<LocalMoment>> planned(NotificationKind kind);

  /// Replaces everything planned for [kind] with [moments].
  Future<void> plan(
    NotificationKind kind,
    List<LocalMoment> moments,
    NotificationText text,
  );

  /// Drops everything that is planned, shown or stored.
  Future<void> clear();
}

final notificationChannelProvider = Provider<NotificationChannel>(
  (ref) => const PlatformNotificationChannel(),
);

/// `ios/Runner/LocalNotifications.swift` and `LocalNotifications.kt`.
class PlatformNotificationChannel implements NotificationChannel {
  const PlatformNotificationChannel();

  static const _channel = MethodChannel('regula/notifications');

  @override
  Future<NotificationAccess> access() => _access('access');

  @override
  Future<NotificationAccess> requestAccess() => _access('requestAccess');

  Future<NotificationAccess> _access(String method) async => NotificationAccess
      .values
      .byName((await _channel.invokeMethod<String>(method))!);

  @override
  Future<List<LocalMoment>> planned(NotificationKind kind) async {
    final moments = await _channel.invokeListMethod<String>(
      'planned',
      kind.name,
    );
    return [for (final moment in moments!) _parse(moment)]..sort();
  }

  static LocalMoment _parse(String moment) {
    final [day, time] = moment.split('T');
    final [hour, minute] = time.split(':');
    return LocalMoment(
      Day.parse(day),
      ClockTime(int.parse(hour), int.parse(minute)),
    );
  }

  @override
  Future<void> plan(
    NotificationKind kind,
    List<LocalMoment> moments,
    NotificationText text,
  ) => _channel.invokeMethod('plan', {
    'kind': kind.name,
    'moments': [for (final moment in moments) '$moment'],
    'title': text.title,
    'body': text.bodyOf(kind),
    'channel': text.channel,
  });

  @override
  Future<void> clear() => _channel.invokeMethod('clear');
}
