import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/language.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/features/onboarding/welcome_page.dart';
import 'package:regula/features/onboarding/welcome_steps.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/reminders.dart'
    show localNowProvider;
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/month_picker.dart';
import 'package:regula/ui/components/regula_button.dart';

/// `design/png/Onboarding-3.png`.
class WelcomeLastPeriodScreen extends ConsumerStatefulWidget {
  const WelcomeLastPeriodScreen({super.key});

  @override
  ConsumerState<WelcomeLastPeriodScreen> createState() =>
      _WelcomeLastPeriodScreenState();
}

class _WelcomeLastPeriodScreenState
    extends WelcomeStepState<WelcomeLastPeriodScreen> {
  late final AppLifecycleListener _lifecycle;
  Day? _start;
  late Day _month = _today;
  bool _predictions = true;

  /// Asked again every time, midnight can pass while the calendar is open.
  Day get _today => ref.read(localNowProvider)().day;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Future<void> read() async {
    _predictions = await diary.readShowPredictions();
    _start = (await diary.readPeriods()).lastOrNull?.start;
    _month = _start ?? _today;
  }

  Future<void> _goOn(Day? start) => goOn(
    OnboardingProgress.lock,
    () => diary.saveWelcomePeriod(start, showPredictions: _predictions),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final start = _start;
    final today = _today;
    return WelcomePage(
      step: OnboardingProgress.lastPeriod,
      heading: l10n.welcomeLastPeriodHeading,
      error: saveFailed ? l10n.saveFailed : null,
      actions: [
        RegulaButton.primary(
          label: l10n.continueAction,
          onPressed: loaded && start != null && start <= today
              ? () => _goOn(start)
              : null,
        ),
        RegulaButton.lowText(
          label: l10n.welcomeLastPeriodUnknown,
          onPressed: loaded
              ? () {
                  // Shown when the user comes back to this step.
                  setState(() => _start = null);
                  unawaited(_goOn(null));
                }
              : null,
        ),
      ],
      children: [
        if (loadFailed) WelcomeLoadError(onTryAgain: loadAgain),
        if (loaded) ...[
          PeriodDayPicker(
            semanticLabel: l10n.welcomeLastPeriodCalendar,
            month: _month,
            selected: start,
            lastDay: today,
            format: ref.watch(regionalFormatProvider),
            onMonthChanged: (month) => setState(() => _month = month),
            onSelected: (day) => setState(() => _start = day),
          ),
          RegulaSwitchCard(
            title: l10n.showPredictions,
            subtitle: l10n.showPredictionsDetail,
            value: _predictions,
            onChanged: (show) => setState(() => _predictions = show),
          ),
        ],
      ],
    );
  }
}
