import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/app/language.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';

/// Keeps the planned reminders up to date: at the start, in the language of the
/// app and whenever it comes to the front. Called once, in `start.dart`.
///
/// Works while the app is locked too, no reminder depends on a diary.
AppLifecycleListener keepReminders(ProviderContainer container) {
  Reminders reminders() => container.read(remindersProvider.notifier);
  container.listen(
    appLocaleProvider,
    (_, locale) => reminders().useText(notificationTextIn(locale)),
    fireImmediately: true,
  );
  return AppLifecycleListener(onResume: () => reminders().refresh());
}

NotificationText notificationTextIn(Locale locale) {
  final l10n = lookupAppLocalizations(locale);
  return NotificationText(
    title: l10n.notificationTitle,
    channel: l10n.notificationChannelName,
    daily: l10n.notificationDailyBody,
    subscription: l10n.notificationSubscriptionBody,
  );
}
