import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/settings/reminder_group.dart';
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/ui/components/clock_stepper.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/section_card.dart';

/// The time of the daily reminder. Whether it is on is a switch in the
/// settings.
class ReminderScreen extends ConsumerStatefulWidget {
  const ReminderScreen({super.key});

  @override
  ConsumerState<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends ConsumerState<ReminderScreen> {
  /// Null until the user changes the time.
  int? _chosen;
  bool _busy = false;
  bool _failed = false;

  Future<void> _save(int minute) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final reminders = ref.read(remindersProvider.notifier);
    final logged = await isLoggedToday(ref);
    final saved = await reminders.setReminderTime(
      ClockTime(minute ~/ 60, minute % 60),
      loggedToday: logged,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = !saved;
    });
    // The user can have left meanwhile.
    if (saved && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final time = ref.watch(remindersProvider.select((r) => r.time));
    final minute = _chosen ?? time.hour * 60 + time.minute;
    return SettingsPage(
      title: l10n.settingsReminderTime,
      children: [
        RegulaSectionCard(
          child: ClockStepper(
            minuteOfDay: minute,
            onChanged: (minute) => setState(() => _chosen = minute),
          ),
        ),
        if (_failed) SettingsNote.news(l10n.settingsReminderFailed),
        RegulaButton.primary(
          label: l10n.save,
          onPressed: _busy ? null : () => _save(minute),
        ),
      ],
    );
  }
}
