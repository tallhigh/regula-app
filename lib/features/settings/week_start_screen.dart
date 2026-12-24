import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/week_start.dart';
import 'package:regula/features/settings/choice_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// The day of the region, or one that the user chooses.
class WeekStartScreen extends ConsumerWidget {
  const WeekStartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final format = ref.watch(regionalFormatProvider);
    return ChoicePage<int?>(
      title: l10n.screenWeekStart,
      choices: [
        (
          null,
          l10n.weekStartRegion(format.weekday(format.regionFirstDayOfWeek)),
        ),
        for (final day in WeekStartNotifier.choices.keys)
          (day, format.weekday(day)),
      ],
      value: ref.watch(weekStartProvider),
      onSelect: ref.read(weekStartProvider.notifier).select,
    );
  }
}
