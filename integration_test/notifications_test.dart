import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:regula/app/reminder_upkeep.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/services/app_shell.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';

/// Gerçek bildirim servisiyle zamanlama, iptal ve silme. Cihazdaki açık günlüğü
/// ve hatırlatma ayarını siler, kişisel veri olan kurulumda çalıştırılmaz. PIN
/// kurulu olmamalı.
///
///     fvm flutter test integration_test/notifications_test.dart -d <cihaz>
///
/// `ADIM: izin ver` satırında izin sorusunu onayla. Android'de önceden
/// `adb shell pm grant` ile de verilebilir.
///
/// `--dart-define=LEAVE=true` son testten sonra bir hatırlatmayı bekler durumda
/// bırakır: birkaç dakika sonraya kurulur, uygulama kapalıyken gelir.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const channel = PlatformNotificationChannel();
  final text = notificationTextIn(const Locale('tr'));

  LocalMoment inMinutes(int minutes) =>
      LocalMoment.fromDateTime(DateTime.now().add(Duration(minutes: minutes)));

  test('izin, 30 gün, bugünün iptali, silme', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final session = container.listen(sessionProvider, (_, _) {});
    while (session.read() is SessionStarting) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(session.read(), isA<SessionOpen>(), reason: 'PIN kurulu olmamalı');
    final reminders = container.read(remindersProvider.notifier)..useText(text);

    debugPrint('İzin, önce: ${(await channel.access()).name}');
    debugPrint('ADIM: izin ver');
    expect(
      await reminders.enableDailyReminder(loggedToday: false),
      ReminderChange.done,
    );
    // An hour from now, or the day would be over.
    final later = inMinutes(60);
    final today = Day.fromDateTime(DateTime.now());
    expect(later.day, today, reason: 'gece yarısına bir saatten az kaldı');
    expect(
      await reminders.setReminderTime(later.time, loggedToday: false),
      isTrue,
    );
    var planned = await channel.planned(NotificationKind.daily);
    debugPrint(
      'Kurulunca ${planned.length}: ${planned.first} - ${planned.last}',
    );
    expect(planned, [
      for (var i = 0; i < 30; i++) LocalMoment(today.addDays(i), later.time),
    ]);

    await reminders.noteLoggedToday();
    await reminders.refresh();
    planned = await channel.planned(NotificationKind.daily);
    debugPrint('Kayıttan sonra ${planned.length}: ${planned.first}');
    expect(planned.first.day, today.addDays(1));
    expect(planned, hasLength(30));

    await reminders.planTrialEndReminder(today.addDays(10));
    expect(await channel.planned(NotificationKind.subscription), hasLength(1));

    expect(await container.read(privacyControlsProvider).eraseData(), isTrue);
    for (final kind in NotificationKind.values) {
      expect(await channel.planned(kind), isEmpty);
    }
    expect(container.read(remindersProvider).on, isFalse);
    final settings = Directory('${(await appDataDirectory()).path}/settings');
    expect(File('${settings.path}/reminder').existsSync(), isFalse);
    debugPrint('Silmeden sonra bekleyen 0');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test(
    'iOS saati geçen isteği bekleyenlerde tutmaz',
    () async {
      final soon = inMinutes(1);
      await channel.plan(NotificationKind.daily, [soon], text);
      while (LocalMoment.fromDateTime(DateTime.now()) != soon) {
        expect(await channel.planned(NotificationKind.daily), [soon]);
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      final watch = Stopwatch()..start();
      while ((await channel.planned(NotificationKind.daily)).isNotEmpty) {
        expect(watch.elapsed.inSeconds, lessThan(5));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      debugPrint('Saatten sonra ${watch.elapsedMilliseconds} ms bekledi');
    },
    skip: !Platform.isIOS,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('yakın bir bildirim', () async {
    const leave = bool.fromEnvironment('LEAVE');
    final soon = inMinutes(2);
    await channel.plan(NotificationKind.daily, [soon], text);
    expect(await channel.planned(NotificationKind.daily), [soon]);
    debugPrint('Beklenen: $soon, "${text.title}", "${text.daily}"');
    if (!leave) await channel.clear();
  });
}
