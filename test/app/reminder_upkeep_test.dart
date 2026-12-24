import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/reminder_upkeep.dart';
import 'package:regula/services/device_settings.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';

import '../services/notifications/support.dart';
import '../support/device_settings.dart';

void main() {
  testWidgets('plans in the app language and at every return', (tester) async {
    final root = Directory.systemTemp.createTempSync('regula_upkeep');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/settings/reminder')
      ..parent.createSync()
      ..writeAsStringSync('on 21:00');
    var now = at('2026-12-23T10:00');
    final phone = FakeNotifications();
    final container = ProviderContainer(
      overrides: [
        notificationChannelProvider.overrideWithValue(phone),
        localNowProvider.overrideWithValue(() => now),
        deviceSettingsProvider.overrideWithValue(MemoryDeviceSettings()),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(keepReminders(container).dispose);
    // No diary is open and nothing asks for one.
    container.read(remindersProvider.notifier).load(root);
    await tester.pumpAndSettle();
    expect('${phone.daily.first}', '2026-12-23T21:00');
    expect(phone.bodies[NotificationKind.daily], 'Your diary is ready.');

    await container.read(languageProvider.notifier).select(const Locale('tr'));
    await tester.pumpAndSettle();
    expect(phone.bodies[NotificationKind.daily], 'Günlüğün hazır.');

    now = at('2026-12-25T10:00');
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect('${phone.daily.first}', '2026-12-25T21:00');
    expect(phone.questions, 0);
  });
}
