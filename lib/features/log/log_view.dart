import 'package:material_ui/material_ui.dart';
import 'package:regula/core/locale_case.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/features/log/log_data.dart';
import 'package:regula/features/log/log_time.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/duration_stepper.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/message_bar.dart';
import 'package:regula/ui/components/mood_picker.dart';
import 'package:regula/ui/components/option_grid.dart'
    show lineWidth, longestWordWidth;
import 'package:regula/ui/components/pain_scale.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_date_field.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/components/section_card.dart';
import 'package:regula/ui/components/segmented_control.dart';
import 'package:regula/ui/components/severity_chip.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// What the user can do on the screen.
class LogActions {
  const LogActions({
    required this.onDay,
    required this.onClose,
    required this.onReadAgain,
    required this.onDiscardDraft,
    required this.onLog,
    required this.onLabel,
    required this.onNoSymptoms,
    required this.onEditLabels,
    required this.onTake,
    required this.onTaken,
    required this.onOpenMedication,
    required this.onTyping,
    required this.onSuggestion,
    required this.onTypingTime,
    required this.onAddTyping,
    required this.onSave,
  });

  final ValueChanged<Day> onDay;
  final VoidCallback onClose;
  final VoidCallback onReadAgain;
  final VoidCallback onDiscardDraft;
  final ValueChanged<DayLog> onLog;

  /// Null takes the record away.
  final void Function(Label label, DayLabel? record) onLabel;
  final ValueChanged<bool> onNoSymptoms;
  final VoidCallback onEditLabels;

  /// A medication of an earlier day was taken on this one too.
  final ValueChanged<Medication> onTake;

  /// A tap on a medication that is recorded.
  final ValueChanged<MedicationEntry> onTaken;
  final VoidCallback onOpenMedication;
  final ValueChanged<MedicationKind> onTyping;
  final ValueChanged<Medication> onSuggestion;
  final VoidCallback onTypingTime;
  final VoidCallback onAddTyping;
  final VoidCallback onSave;
}

/// `design/png/Log.png`. It keeps nothing and writes nothing.
class LogView extends StatelessWidget {
  const LogView({
    required this.day,
    required this.today,
    required this.format,
    required this.stored,
    required this.form,
    required this.readFailed,
    required this.isSlow,
    required this.isWaiting,
    required this.saveFailed,
    required this.isFuture,
    required this.draftIsBack,
    required this.nameMissing,
    required this.note,
    required this.medicationName,
    required this.medicationDose,
    required this.actions,
    super.key,
  });

  /// The first tap on plus starts here, so that a usual night takes few taps.
  static const _firstSleep = 7 * 60;

  /// Medications of the last days stand ready with a switch, but only a few.
  static const _readyDays = 30;
  static const _maxReady = 4;

  static const _maxSuggestions = 4;

  final Day day;
  final Day today;
  final RegionalFormat format;

  /// Null until the diary has been read, or if that failed.
  final StoredDay? stored;
  final LogForm? form;
  final bool readFailed;
  final bool isSlow;

  /// The day is being saved or another one read. A tap would get lost.
  final bool isWaiting;
  final bool saveFailed;

  /// The day cannot be saved because it is after today.
  final bool isFuture;
  final bool draftIsBack;
  final bool nameMissing;
  final TextEditingController note;
  final TextEditingController medicationName;
  final TextEditingController medicationDose;
  final LogActions actions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final (stored, form) = (this.stored, this.form);
    final isReady = stored != null && form != null;
    return Scaffold(
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: isWaiting,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  // Another day starts at the top.
                  key: ValueKey(day),
                  padding: const EdgeInsets.fromLTRB(
                    RegulaSpace.screen,
                    RegulaSpace.x12,
                    RegulaSpace.screen,
                    RegulaSpace.x16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: RegulaSpace.x12,
                    children: [
                      _DayBar(
                        title: _title,
                        subtitle: switch (stored) {
                          final stored? => switch (cycleDay(
                            stored.periods,
                            day,
                          )) {
                            final number? => l10n.logCycleDay(number),
                            null => null,
                          },
                          null => null,
                        },
                        onPrevious: () => actions.onDay(day.addDays(-1)),
                        onNext: day < today
                            ? () => actions.onDay(day.addDays(1))
                            : null,
                        onClose: actions.onClose,
                      ),
                      if (isReady)
                        ..._cards(context, l10n, stored, form)
                      else if (readFailed) ...[
                        _message(
                          l10n.loadFailed,
                          RegulaText.bodyLarge.copyWith(color: colors.ink),
                        ),
                        RegulaButton.secondary(
                          label: l10n.tryAgain,
                          onPressed: actions.onReadAgain,
                        ),
                      ] else if (isSlow)
                        _message(
                          l10n.todayLoading,
                          RegulaText.bodyLarge.copyWith(color: colors.sub),
                        ),
                    ],
                  ),
                ),
              ),
              if (isReady)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    RegulaSpace.screen,
                    RegulaSpace.x12,
                    RegulaSpace.screen,
                    RegulaSpace.x12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: RegulaSpace.x8,
                    children: [
                      if (saveFailed || isFuture)
                        _message(
                          isFuture ? l10n.periodInFuture : l10n.saveFailed,
                          RegulaText.bodySmall.copyWith(color: colors.blood),
                        ),
                      RegulaButton.primary(
                        label: l10n.save,
                        onPressed: actions.onSave,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// With the year if it is not this one, as elsewhere.
  String get _title => day.year == today.year
      ? format.weekdayDayMonth(day.year, day.month, day.day)
      : format.weekdayDate(day.year, day.month, day.day);

  static Widget _message(String text, TextStyle style) =>
      Semantics(liveRegion: true, child: Text(text, style: style));

  static Widget _hint(BuildContext context, String text) =>
      Text(text, style: RegulaText.note.copyWith(color: context.colors.sub));

  List<Widget> _cards(
    BuildContext context,
    AppLocalizations l10n,
    StoredDay stored,
    LogForm form,
  ) {
    final log = form.log;
    return [
      if (draftIsBack)
        RegulaMessageBar(
          message: l10n.logDraftBack,
          actions: [(l10n.logDraftDiscard, actions.onDiscardDraft)],
        ),
      RegulaSectionCard(
        title: l10n.flowLabel,
        child: FlowPicker(
          value: log.bleeding?.index,
          onChanged: (level) => actions.onLog(
            log.copyWith(
              bleeding: () => level == null ? null : Bleeding.values[level],
            ),
          ),
        ),
      ),
      RegulaSectionCard(
        title: l10n.painLabel,
        child: PainScale(
          value: log.pain,
          onChanged: (pain) => actions.onLog(log.copyWith(pain: () => pain)),
        ),
      ),
      RegulaSectionCard(
        title: l10n.logSymptoms,
        action: RegulaButton.link(
          label: l10n.edit,
          onPressed: actions.onEditLabels,
        ),
        child: _symptoms(context, l10n, stored, form),
      ),
      RegulaSectionCard(
        title: l10n.moodLabel,
        child: MoodPicker(
          value: log.mood,
          onChanged: (mood) => actions.onLog(log.copyWith(mood: () => mood)),
        ),
      ),
      RegulaSectionCard(
        title: l10n.logSleep,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RegulaSpace.x12,
          children: [
            DurationStepper(
              semanticLabel: l10n.logSleep,
              minutes: log.sleepMinutes,
              first: _firstSleep,
              onChanged: (minutes) =>
                  actions.onLog(log.copyWith(sleepMinutes: () => minutes)),
            ),
            _hint(
              context,
              day == today ? l10n.logSleepToday : l10n.logSleepPast,
            ),
            // Below the stepper, so that its buttons stay where they are.
            if (log.sleepMinutes != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: RegulaButton.link(
                  label: l10n.logSleepClear,
                  onPressed: () =>
                      actions.onLog(log.copyWith(sleepMinutes: () => null)),
                ),
              ),
          ],
        ),
      ),
      RegulaSectionCard(
        title: l10n.topicMedication,
        child: _medications(context, l10n, stored, form),
      ),
      RegulaSectionCard(
        child: RegulaTextField(
          label: l10n.logNote,
          controller: note,
          multiline: true,
          hint: day == today ? l10n.logNoteHint : l10n.logNoteHintPast,
        ),
      ),
    ];
  }

  Widget _symptoms(
    BuildContext context,
    AppLocalizations l10n,
    StoredDay stored,
    LogForm form,
  ) {
    // One list in screen order, which goes by group. The group is not named: a
    // heading like "PCOS" would say something about the person. Only triggers
    // stand apart, because they are no symptoms.
    final symptoms = <Widget>[];
    final triggers = <Widget>[];
    for (final label in stored.labels.values) {
      final record = form.labels[label.id];
      // A closed label only where it is recorded, so nothing is hidden.
      final isShown =
          label.enabled ||
          record != null ||
          stored.form.labels.containsKey(label.id);
      final text = labelText(l10n, label);
      if (!isShown || text == null) continue;
      (stored.isSymptom(label.id) ? symptoms : triggers).add(
        _chip(label, text, record),
      );
    }
    Widget chips(List<Widget> children) => Wrap(
      spacing: RegulaSpace.x8,
      runSpacing: RegulaSpace.x8,
      children: children,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RegulaSpace.x12,
      children: [
        if (symptoms.isNotEmpty) ...[
          chips(symptoms),
          _hint(context, l10n.logSeverityHint),
        ],
        RegulaListGroup.inCard(
          children: [
            RegulaSwitchRow(
              title: l10n.logNoSymptoms,
              value: form.log.noSymptoms ?? false,
              onChanged: actions.onNoSymptoms,
            ),
          ],
        ),
        if (triggers.isNotEmpty) ...[
          Semantics(
            header: true,
            child: Text(
              l10n.labelGroupTrigger,
              style: RegulaText.note.copyWith(
                fontWeight: FontWeight.w600,
                color: context.colors.sub,
              ),
            ),
          ),
          chips(triggers),
        ],
      ],
    );
  }

  Widget _chip(Label label, String text, DayLabel? record) {
    DayLabel next(int? severity) => DayLabel(
      day: day,
      labelId: label.id,
      severity: severity,
      durationMinutes: record?.durationMinutes,
    );
    return switch (label.kind) {
      LabelKind.presence || LabelKind.duration => SeverityChip.presence(
        label: text,
        selected: record != null,
        onChanged: (on) => actions.onLabel(label, on ? next(null) : null),
      ),
      LabelKind.severity || LabelKind.severityAndDuration => SeverityChip(
        label: text,
        severity: record?.severity,
        onChanged: (severity) =>
            actions.onLabel(label, severity == null ? null : next(severity)),
      ),
    };
  }

  static bool _isRecorded(LogForm form, Medication medication) =>
      form.medications.any(
        (entry) =>
            entry.name == medication.name &&
            entry.dose == medication.dose &&
            entry.kind == medication.kind,
      );

  Widget _medications(
    BuildContext context,
    AppLocalizations l10n,
    StoredDay stored,
    LogForm form,
  ) {
    final ready = stored.usedMedications
        .where(
          (used) =>
              used.lastDay >= day.addDays(-_readyDays) &&
              !_isRecorded(form, used.medication),
        )
        .take(_maxReady);
    final rows = [
      for (final entry in form.medications)
        RegulaListRow(
          title: entry.title,
          subtitle: switch (entry.minuteOfDay) {
            final minute? => clockText(context, minute),
            null => l10n.logMedicationNoTime,
          },
          trailing: RegulaIcon(
            RegulaGlyph.check,
            semanticLabel: l10n.logMedicationTaken,
          ),
          onTap: () => actions.onTaken(entry),
        ),
      for (final (:medication, lastDay: _) in ready)
        RegulaSwitchRow(
          title: medicationTitle(medication.name, medication.dose),
          subtitle: day == today
              ? l10n.logMedicationNotYet
              : l10n.flowNotRecorded,
          value: false,
          onChanged: (_) => actions.onTake(medication),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RegulaSpace.x12,
      children: [
        if (rows.isNotEmpty) RegulaListGroup.inCard(children: rows),
        if (form.typing case final typing?)
          _typing(context, l10n, stored, typing)
        else
          RegulaButton.secondary(
            label: l10n.logMedicationAdd,
            onPressed: actions.onOpenMedication,
          ),
      ],
    );
  }

  Widget _typing(
    BuildContext context,
    AppLocalizations l10n,
    StoredDay stored,
    MedicationEntry typing,
  ) {
    final locale = Localizations.localeOf(context);
    final typed = typing.name.trim().toLowerCaseIn(locale);
    final suggestions = stored.usedMedications
        .map((used) => used.medication)
        .where(
          (medication) =>
              medication.name.toLowerCaseIn(locale).contains(typed) &&
              !(medication.name == typing.name &&
                  medication.dose == typing.cleaned.dose),
        )
        .take(_maxSuggestions)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RegulaSpace.x12,
      children: [
        RegulaTextField(
          label: l10n.logMedicationName,
          controller: medicationName,
          errorText: nameMissing ? l10n.logMedicationNameMissing : null,
        ),
        if (suggestions.isNotEmpty) ...[
          _hint(context, l10n.logMedicationEarlier),
          RegulaListGroup.inCard(
            children: [
              for (final medication in suggestions)
                RegulaListRow(
                  title: medicationTitle(medication.name, medication.dose),
                  onTap: () => actions.onSuggestion(medication),
                ),
            ],
          ),
        ],
        RegulaTextField(
          label: l10n.logMedicationDose,
          controller: medicationDose,
        ),
        SegmentedControl<MedicationKind>(
          semanticLabel: l10n.logMedicationKind,
          segments: {
            MedicationKind.medication: l10n.logMedicationKindMedication,
            MedicationKind.supplement: l10n.logMedicationKindSupplement,
          },
          value: typing.kind,
          onChanged: actions.onTyping,
        ),
        RegulaDateField(
          label: l10n.logMedicationTime,
          glyph: RegulaGlyph.clock,
          value: switch (typing.minuteOfDay) {
            final minute? => clockText(context, minute),
            null => l10n.logMedicationNoTime,
          },
          onTap: actions.onTypingTime,
        ),
        RegulaButton.secondary(
          label: l10n.logMedicationToList,
          onPressed: actions.onAddTyping,
        ),
      ],
    );
  }
}

/// The day between its arrows and the button that closes the screen. With large
/// text the day moves below them.
class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.title,
    required this.subtitle,
    required this.onPrevious,
    required this.onNext,
    required this.onClose,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onPrevious;

  /// Null on the last day there is.
  final VoidCallback? onNext;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final previous = RegulaIconButton(
      glyph: RegulaGlyph.back,
      semanticLabel: l10n.logPreviousDay,
      onPressed: onPrevious,
    );
    final next = RegulaIconButton(
      glyph: RegulaGlyph.forward,
      semanticLabel: l10n.logNextDay,
      onPressed: onNext,
    );
    final close = RegulaIconButton(
      glyph: RegulaGlyph.close,
      semanticLabel: l10n.close,
      onPressed: onClose,
    );
    final texts = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: RegulaText.section.copyWith(color: colors.ink),
          ),
        ),
        if (subtitle case final subtitle?)
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: RegulaText.note.copyWith(color: colors.sub),
          ),
      ],
    );
    final word = longestWordWidth(context, title, RegulaText.section);
    final line = lineWidth(context, title, RegulaText.section);
    return LayoutBuilder(
      builder: (context, constraints) {
        final room =
            constraints.maxWidth -
            3 * RegulaSpace.touchTarget -
            2 * RegulaSpace.x12 -
            RegulaSpace.x8;
        // At most two lines beside the buttons.
        if (word <= room && line <= 1.6 * room) {
          return Row(
            children: [
              previous,
              const SizedBox(width: RegulaSpace.x12),
              Expanded(child: texts),
              const SizedBox(width: RegulaSpace.x12),
              next,
              const SizedBox(width: RegulaSpace.x8),
              close,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RegulaSpace.x12,
          children: [
            Row(
              children: [
                previous,
                const SizedBox(width: RegulaSpace.x8),
                next,
                const Spacer(),
                close,
              ],
            ),
            texts,
          ],
        );
      },
    );
  }
}
