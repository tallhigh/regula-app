import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/appearance.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/language_names.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/features/onboarding/topic_texts.dart';
import 'package:regula/features/settings/app_version.dart';
import 'package:regula/features/settings/appearance_screen.dart';
import 'package:regula/features/settings/language_screen.dart';
import 'package:regula/features/settings/licenses.dart';
import 'package:regula/features/settings/plan_section.dart';
import 'package:regula/features/settings/reminder_group.dart';
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// `design/png/Settings.png`. What it does is described in `docs/settings.md`.
///
/// Every diary shows the same rows. Only the group about tracking says what is
/// in the open one.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

/// What the open diary holds about tracking.
typedef _Tracking = ({
  bool showPredictions,
  List<Label> openLabels,
  Set<TrackingTopic> topics,
});

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  /// Null until the diary has been read, or if that failed.
  _Tracking? _tracking;
  bool _readFailed = false;
  bool _saveFailed = false;

  /// Null while it is not known. The row then says nothing about it.
  bool? _hasPin;

  /// Only the newest read counts, and none that started before a change.
  int _reads = 0;
  bool _opening = false;

  /// False while another tab or screen covers this one.
  bool _visible = false;

  RegulaDatabase get _diary => ref.read(diaryProvider);

  /// Labels, topics and the PIN can change on other screens, so all is read
  /// again whenever this one comes back into view.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    if (!visible) return;
    _saveFailed = false;
    unawaited(_read());
    unawaited(_readPin());
  }

  Future<void> _read() async {
    final read = ++_reads;
    final diary = _diary;
    _Tracking? next;
    try {
      next = (
        showPredictions: await diary.readShowPredictions(),
        openLabels: [
          for (final label in await diary.readLabels())
            if (label.enabled) label,
        ],
        topics: await diary.readTrackingTopics() ?? const {},
      );
    } on Exception {
      // The user is told below.
    }
    if (!mounted || read != _reads) return;
    setState(() {
      _tracking = next;
      _readFailed = next == null;
    });
  }

  Future<void> _readPin() async {
    bool? hasPin;
    try {
      hasPin = await ref.read(privacyControlsProvider).hasPin();
    } on Exception {
      // The screen behind the row tells about it.
    }
    if (mounted) setState(() => _hasPin = hasPin);
  }

  /// The switch moves at once. Today and the calendar read the diary again when
  /// they come into view, after this write.
  Future<void> _showPredictions(bool show) async {
    final (showPredictions: _, :openLabels, :topics) = _tracking!;
    final change = ++_reads;
    setState(() {
      _saveFailed = false;
      _tracking = (
        showPredictions: show,
        openLabels: openLabels,
        topics: topics,
      );
    });
    try {
      await _diary.writeShowPredictions(show);
    } on Exception {
      if (!mounted) return;
      setState(() => _saveFailed = true);
      if (change == _reads) await _read();
    }
  }

  /// One screen for a double tap.
  Future<void> _open(AppRoute route) async {
    if (_opening) return;
    _opening = true;
    try {
      await context.push<void>(route.path);
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            RegulaSpace.screen,
            RegulaSpace.x12,
            RegulaSpace.screen,
            RegulaSpace.x16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: RegulaSpace.card,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: RegulaSpace.minTouch,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.tabSettings,
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                  ),
                ),
              ),
              PlanSection(onPlans: () => _open(AppRoute.paywall)),
              _trackingGroup(l10n),
              RegulaListGroup(
                title: l10n.settingsData,
                children: [
                  _link(
                    l10n.screenPrivacy,
                    AppRoute.privacy,
                    subtitle: l10n.settingsPrivacyDetail,
                  ),
                  // Until the privacy screen has them, this is the only way to
                  // them. Not whether a second PIN is set: the answer would
                  // differ between the diaries.
                  _link(switch (_hasPin) {
                    true => l10n.pinChange,
                    false => l10n.pinSet,
                    null => l10n.screenAppLock,
                  }, AppRoute.appLock),
                  _link(l10n.screenOtherPin, AppRoute.otherPin),
                  _link(l10n.screenReport, AppRoute.report),
                ],
              ),
              ReminderGroup(onTime: () => _open(AppRoute.reminder)),
              _displayGroup(l10n),
              RegulaListGroup(
                title: l10n.settingsAbout,
                children: [
                  _link(l10n.screenSources, AppRoute.sources),
                  _link(l10n.screenPrivacyPolicy, AppRoute.privacyPolicy),
                  RegulaListRow(
                    title: l10n.settingsLicenses,
                    trailing: const RegulaIcon.chevron(),
                    onTap: () => openLicenses(context),
                  ),
                  _link(
                    l10n.screenReportProblem,
                    AppRoute.reportProblem,
                    subtitle: l10n.settingsReportDetail,
                  ),
                  RegulaListRow(title: l10n.settingsVersion, value: appVersion),
                ],
              ),
              Text(
                l10n.settingsDisclaimer,
                style: RegulaText.note.copyWith(color: colors.sub),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _link(String title, AppRoute route, {String? subtitle}) =>
      RegulaListRow(
        title: title,
        subtitle: subtitle,
        trailing: const RegulaIcon.chevron(),
        onTap: () => _open(route),
      );

  Widget _setting(String title, String? value, AppRoute route) =>
      RegulaListRow(title: title, value: value, onTap: () => _open(route));

  Widget _trackingGroup(AppLocalizations l10n) {
    final tracking = _tracking;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RegulaSpace.x8,
      children: [
        RegulaListGroup(
          title: l10n.settingsTracking,
          children: [
            if (tracking == null)
              // Neither on nor off as long as that is not known.
              RegulaListRow(title: l10n.showPredictions)
            else
              RegulaSwitchRow(
                title: l10n.showPredictions,
                value: tracking.showPredictions,
                onChanged: _showPredictions,
              ),
            _setting(
              l10n.screenLabels,
              tracking == null
                  ? null
                  : l10n.settingsLabelCount(
                      // As on the label screen: one without a name in this
                      // version is not shown.
                      tracking.openLabels
                          .where((label) => labelText(l10n, label) != null)
                          .length,
                    ),
              AppRoute.labels,
            ),
            _setting(l10n.screenTrackedTopics, switch (tracking?.topics) {
              null => null,
              final topics when topics.isEmpty => l10n.settingsTopicsNone,
              final topics =>
                topics
                    .map((topic) => topicText(l10n, topic).title)
                    .reduce(l10n.settingsTopicsJoin),
            }, AppRoute.trackedTopics),
          ],
        ),
        if (_saveFailed) SettingsNote.news(l10n.saveFailed),
        if (_readFailed) ...[
          SettingsNote.news(l10n.loadFailed),
          RegulaButton.secondary(
            label: l10n.tryAgain,
            onPressed: () {
              setState(() => _readFailed = false);
              unawaited(_read());
            },
          ),
        ],
      ],
    );
  }

  Widget _displayGroup(AppLocalizations l10n) {
    final language = ref.watch(languageProvider);
    final format = ref.watch(regionalFormatProvider);
    return RegulaListGroup(
      title: l10n.settingsDisplay,
      children: [
        _setting(
          l10n.screenLanguage,
          language == null
              ? deviceLanguageText(l10n, ref.watch(deviceLocalesProvider))
              : languageNames[language.toLanguageTag()],
          AppRoute.language,
        ),
        _setting(
          l10n.screenAppearance,
          appearanceText(l10n, ref.watch(appearanceProvider)),
          AppRoute.appearance,
        ),
        _setting(
          l10n.screenWeekStart,
          format.weekday(format.firstDayOfWeek),
          AppRoute.weekStart,
        ),
      ],
    );
  }
}
