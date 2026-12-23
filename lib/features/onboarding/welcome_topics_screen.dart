import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/features/onboarding/topic_texts.dart';
import 'package:regula/features/onboarding/welcome_page.dart';
import 'package:regula/features/onboarding/welcome_steps.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/ui/components/check_list.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// `design/png/Onboarding-2.png`. Going on without a topic is fine.
class WelcomeTopicsScreen extends ConsumerStatefulWidget {
  const WelcomeTopicsScreen({super.key});

  @override
  ConsumerState<WelcomeTopicsScreen> createState() =>
      _WelcomeTopicsScreenState();
}

class _WelcomeTopicsScreenState extends WelcomeStepState<WelcomeTopicsScreen> {
  Set<TrackingTopic> _chosen = const {};

  @override
  Future<void> read() async =>
      _chosen = await diary.readTrackingTopics() ?? const {};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return WelcomePage(
      step: OnboardingProgress.topics,
      heading: l10n.welcomeTopicsHeading,
      gap: RegulaSpace.card,
      error: saveFailed ? l10n.saveFailed : null,
      actions: [
        RegulaButton.primary(
          label: l10n.continueAction,
          onPressed: loaded
              ? () => goOn(OnboardingProgress.lastPeriod, () async {
                  await diary.chooseWelcomeTopics(_chosen);
                  return true;
                })
              : null,
        ),
      ],
      children: [
        if (loadFailed) WelcomeLoadError(onTryAgain: loadAgain),
        if (loaded) ...[
          RegulaCheckList(
            children: [
              for (final topic in TrackingTopic.values)
                RegulaCheckRow(
                  title: topicText(l10n, topic).title,
                  subtitle: topicText(l10n, topic).detail,
                  checked: _chosen.contains(topic),
                  onChanged: (checked) => setState(
                    () => _chosen = {
                      for (final other in TrackingTopic.values)
                        if (other == topic ? checked : _chosen.contains(other))
                          other,
                    },
                  ),
                ),
            ],
          ),
          Text(
            l10n.welcomeTopicsNote,
            style: RegulaText.bodySmall.copyWith(color: context.colors.sub),
          ),
        ],
      ],
    );
  }
}
