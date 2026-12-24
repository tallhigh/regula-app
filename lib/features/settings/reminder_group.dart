import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/features/log/log_time.dart' show clockText;
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/features/today/today_data.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

/// Whether the open diary has a record for today. The reminder of today is
/// dropped then. A diary that cannot be read counts as one without.
Future<bool> isLoggedToday(WidgetRef ref) async {
  final diary = ref.read(diaryProvider);
  final today = ref.read(localNowProvider)().day;
  try {
    return (await readToday(diary, today)).hasRecord;
  } on Exception {
    return false;
  }
}

/// The switch and the time of the daily reminder. It belongs to the device, so
/// it is the same in every diary (`docs/notifications.md`).
class ReminderGroup extends ConsumerStatefulWidget {
  const ReminderGroup({required this.onTime, super.key});

  final VoidCallback onTime;

  @override
  ConsumerState<ReminderGroup> createState() => _ReminderGroupState();
}

class _ReminderGroupState extends ConsumerState<ReminderGroup> {
  /// While the system asks for the permission too.
  bool _busy = false;

  /// How the last change went. Null if it worked.
  ReminderChange? _problem;

  Future<void> _set(bool on) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final reminders = ref.read(remindersProvider.notifier);
    final ReminderChange change;
    if (on) {
      final logged = await isLoggedToday(ref);
      change = await reminders.enableDailyReminder(loggedToday: logged);
    } else {
      change = await reminders.disableDailyReminder()
          ? ReminderChange.done
          : ReminderChange.failed;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = change == ReminderChange.done ? null : change;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reminder = ref.watch(remindersProvider);
    final granted = reminder.access == NotificationAccess.granted;
    final news = switch (_problem) {
      ReminderChange.failed => l10n.settingsReminderFailed,
      // Allowed in the settings of the phone meanwhile.
      _ when granted => null,
      ReminderChange.denied => l10n.settingsReminderDenied,
      ReminderChange.deniedForGood ||
      ReminderChange.switchedOff => l10n.settingsReminderBlocked,
      _ => reminder.on ? l10n.settingsReminderBlocked : null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RegulaSpace.x8,
      children: [
        RegulaListGroup(
          title: l10n.settingsNotifications,
          children: [
            RegulaSwitchRow(
              title: l10n.screenReminder,
              subtitle: l10n.settingsReminderDetail,
              value: reminder.on,
              onChanged: _set,
            ),
            RegulaListRow(
              title: l10n.settingsReminderTime,
              value: clockText(
                context,
                reminder.time.hour * 60 + reminder.time.minute,
              ),
              onTap: widget.onTime,
            ),
          ],
        ),
        if (news != null) SettingsNote.news(news),
      ],
    );
  }
}
