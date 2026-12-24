import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/label_texts.dart';
import 'package:regula/features/log/log_changes.dart';
import 'package:regula/features/log/log_data.dart';
import 'package:regula/features/log/log_time.dart';
import 'package:regula/features/log/log_view.dart';
import 'package:regula/features/period/period_question.dart';
import 'package:regula/features/period/period_texts.dart';
import 'package:regula/features/today/today_questions.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/question_sheet.dart';

/// `design/png/Log.png`. What it does is described in `docs/log.md`.
class LogScreen extends ConsumerStatefulWidget {
  const LogScreen({required this.day, super.key});

  /// The day to show first. The arrows lead to others.
  final Day day;

  @override
  ConsumerState<LogScreen> createState() => _LogScreenState();
}

enum _Leave { save, discard }

enum _Taken { time, remove }

class _LogScreenState extends ConsumerState<LogScreen> {
  /// How often the day is compared with the clock, as on the Today screen.
  static const _dayCheck = Duration(minutes: 1);

  /// Only a slow phone gets to see a text.
  static const _slow = Duration(milliseconds: 500);

  /// How long after the last change the draft is written.
  static const _draftWait = Duration(milliseconds: 300);

  /// The same as long as this screen lives. Needed after `dispose` too.
  late final RegulaDatabase _diary = ref.read(diaryProvider);

  late final AppLifecycleListener _lifecycle;
  late final Timer _clock;
  Timer? _slowTimer;
  Timer? _draftTimer;

  final _note = TextEditingController();
  final _name = TextEditingController();
  final _dose = TextEditingController();

  /// While the texts are set from the form, they are no input.
  bool _filling = false;

  late Day _day = widget.day;

  /// The day was today when it was opened, and the user has not been told that
  /// it no longer is.
  bool _wasToday = false;

  /// Null until the diary has been read, or if that failed.
  StoredDay? _stored;
  LogForm? _form;
  bool _readFailed = false;
  bool _isSlow = false;
  bool _isWaiting = false;
  bool _saveFailed = false;
  bool _isFuture = false;
  bool _draftIsBack = false;
  bool _nameMissing = false;

  /// Only the newest read counts.
  int _reads = 0;

  /// One question, saving or other screen at a time.
  bool _busy = false;

  /// What the diary holds as the draft of [_day].
  String? _draft;
  Future<void> _draftWrites = Future.value();
  int _draftCount = 0;

  /// The newest draft did not get into the diary. It is tried again with the
  /// next change, when the app is left, and every minute.
  bool _draftFailed = false;

  /// From the first write until the diary has been read again. The changes on
  /// the screen can be saved by then, so they are no draft any more. The one
  /// from before stays until the day is written.
  bool _isWriting = false;

  /// The answer about bleeding on several days could not be written.
  bool _periodFailed = false;

  /// The day the reminders know about.
  Day? _noted;

  Day get _today => ref.read(localNowProvider)().day;

  int get _minuteNow {
    final time = ref.read(localNowProvider)().time;
    return time.hour * 60 + time.minute;
  }

  LogChanges get _changes => switch ((_stored, _form)) {
    (final stored?, final form?) => LogChanges.between(stored, form),
    _ => const LogChanges(),
  };

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      // The first sign that the app may lock.
      onInactive: _keepDraft,
      onHide: _keepDraft,
      onResume: _checkDay,
    );
    _clock = Timer.periodic(_dayCheck, (_) => _checkDay());
    _note.addListener(_noteTyped);
    _name.addListener(_medicationTyped);
    _dose.addListener(_medicationTyped);
    unawaited(_read(widget.day));
  }

  @override
  void dispose() {
    _keepDraft();
    _lifecycle.dispose();
    _clock.cancel();
    _slowTimer?.cancel();
    _note.dispose();
    _name.dispose();
    _dose.dispose();
    super.dispose();
  }

  // Reading.

  /// Shows [day] with its draft, or with [changes] if they are given.
  Future<void> _read(Day day, {LogChanges? changes}) async {
    final read = ++_reads;
    if (_stored == null) {
      _slowTimer?.cancel();
      _slowTimer = Timer(_slow, () => setState(() => _isSlow = true));
    }
    final today = _today;
    StoredDay? stored;
    String? draft;
    var todayHasRecord = false;
    try {
      await _draftWrites;
      stored = await readStoredDay(_diary, day);
      draft = await _diary.readLogDraft(day);
      // The clock can have been set back. A record from then stays open to
      // changes, but no new day after today.
      if (day > today && !stored.hasRecord) {
        day = today;
        stored = await readStoredDay(_diary, day);
        draft = await _diary.readLogDraft(day);
      }
      if (_noted != today) {
        todayHasRecord = day == today
            ? stored.hasRecord
            : (await readStoredDay(_diary, today)).hasRecord;
      }
    } on Exception {
      // The user is told below.
      stored = null;
    }
    if (!mounted || read != _reads) return;
    _slowTimer?.cancel();
    final kept =
        changes ??
        (draft == null || stored == null
            ? null
            : LogChanges.restore(draft, stored));
    final form = stored == null ? null : kept?.applyTo(stored) ?? stored.form;
    setState(() {
      if (day != _day || _stored == null) _wasToday = day == today;
      _day = day;
      _stored = stored;
      _form = form;
      _draft = draft;
      _draftFailed = false;
      _periodFailed = false;
      _readFailed = stored == null;
      _isSlow = false;
      _isWaiting = false;
      _saveFailed = false;
      _isFuture = false;
      _nameMissing = false;
      _draftIsBack = changes == null && !_changes.isEmpty;
    });
    _fillTexts();
    if (todayHasRecord) _noteRecord();
  }

  void _readAgain() {
    setState(() => _readFailed = false);
    unawaited(_read(_day));
  }

  void _move(Day day) {
    // A change that was taken back can still be in the draft.
    _keepDraft();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isWaiting = true);
    unawaited(_read(day));
  }

  /// No reminder for a day that has a record. The same in every diary.
  void _noteRecord() {
    _noted = _today;
    unawaited(ref.read(remindersProvider.notifier).noteLoggedToday());
  }

  /// Goes on with the new day if nothing would be lost. Otherwise the user is
  /// asked when saving. The date stands at the top of the screen.
  void _checkDay() {
    if (_draftFailed) _keepDraft();
    if (!mounted || !_wasToday || _day == _today || _stored == null) return;
    if (_changes.isEmpty && !_busy && _form?.typing == null) {
      _move(_today);
    } else {
      // The arrow to the new day.
      setState(() {});
    }
  }

  // Changes.

  /// The only way to change the form. Goes through [LogChanges], so whatever is
  /// back at its stored value is as if it had never been touched.
  void _change(LogForm form) {
    final stored = _stored!;
    setState(() {
      _form = LogChanges.between(
        stored,
        form,
      ).applyTo(stored).copyWith(typing: () => form.typing);
      _saveFailed = false;
    });
    _draftTimer?.cancel();
    _draftTimer = Timer(_draftWait, _keepDraft);
  }

  /// Writes the unsaved changes into the diary, or takes the draft away if
  /// there are none. Does nothing if that is what the diary holds.
  void _keepDraft() {
    _draftTimer?.cancel();
    final stored = _stored;
    if (stored == null || _isWriting) return;
    final changes = _changes;
    final draft = changes.isEmpty ? null : changes.encode(stored);
    if (draft == _draft && !_draftFailed) return;
    _draft = draft;
    _draftFailed = false;
    final count = ++_draftCount;
    // At once and not after the earlier ones: the database keeps the order, and
    // the app may be about to lock.
    final write = _diary.writeLogDraft(_day, draft).onError<Exception>((_, _) {
      if (count == _draftCount) _draftFailed = true;
    });
    _draftWrites = Future.wait([_draftWrites, write]);
  }

  void _fillTexts() {
    final form = _form;
    if (form == null) return;
    _filling = true;
    void fill(TextEditingController controller, String text) {
      if (controller.text != text) controller.text = text;
    }

    fill(_note, form.log.note ?? '');
    fill(_name, form.typing?.name ?? '');
    fill(_dose, form.typing?.dose ?? '');
    _filling = false;
  }

  void _noteTyped() {
    final (stored, form) = (_stored, _form);
    if (_filling || stored == null || form == null) return;
    final text = _note.text;
    final old = stored.form.log.note;
    // Only blanks are no note, unless they are what is stored.
    final note = text == (old ?? '')
        ? old
        : text.trim().isEmpty
        ? null
        : text;
    // Also called when only the cursor moved.
    if (note == form.log.note) return;
    _change(form.copyWith(log: form.log.copyWith(note: () => note)));
  }

  void _setTyping(MedicationEntry? typing) {
    _nameMissing = false;
    _change(_form!.copyWith(typing: () => typing));
    _fillTexts();
  }

  void _medicationTyped() {
    final typing = _form?.typing;
    if (_filling || typing == null) return;
    if (_name.text == typing.name && _dose.text == (typing.dose ?? '')) return;
    _setTyping(
      MedicationEntry(
        name: _name.text,
        dose: _dose.text,
        kind: typing.kind,
        minuteOfDay: typing.minuteOfDay,
      ),
    );
  }

  void _setLabel(Label label, DayLabel? record) {
    final form = _form!;
    final next = form.withoutLabels((id) => id == label.id);
    _change(
      record == null
          ? next
          : next.copyWith(labels: {...next.labels, label.id: record}),
    );
  }

  Future<void> _setNoSymptoms(bool chosen) async {
    final l10n = AppLocalizations.of(context);
    final stored = _stored!;
    final names = [
      for (final MapEntry(key: id, value: label) in stored.labels.entries)
        if (_form!.labels.containsKey(id) && stored.isSymptom(id))
          ?labelText(l10n, label),
    ];
    if (chosen && names.isNotEmpty) {
      final agreed = await askQuestion(
        context,
        title: l10n.logNoSymptomsTitle,
        body: l10n.logNoSymptomsBody(names.reduce(l10n.calendarDayParts)),
        answers: [(l10n.logNoSymptomsYes, true)],
      );
      if (agreed != true || !mounted) return;
    }
    final form = _form!;
    final log = form.log.copyWith(noSymptoms: () => chosen ? true : null);
    _change(
      (chosen ? form.withoutLabels(stored.isSymptom) : form).copyWith(log: log),
    );
  }

  /// The time is only known for today.
  int? get _likelyMinute => _day == _today ? _minuteNow : null;

  void _take(Medication medication) => _addMedication(
    MedicationEntry(
      name: medication.name,
      dose: medication.dose,
      kind: medication.kind,
      minuteOfDay: _likelyMinute,
    ),
  );

  void _addMedication(MedicationEntry entry) {
    final form = _form!;
    _change(form.copyWith(medications: [...form.medications, entry]));
  }

  void _openMedication() => _setTyping(
    MedicationEntry(
      name: '',
      dose: null,
      kind: MedicationKind.medication,
      minuteOfDay: _likelyMinute,
    ),
  );

  void _setTypingKind(MedicationKind kind) {
    final typing = _form!.typing!;
    _setTyping(
      MedicationEntry(
        name: typing.name,
        dose: typing.dose,
        kind: kind,
        minuteOfDay: typing.minuteOfDay,
      ),
    );
  }

  void _suggest(Medication medication) => _setTyping(
    MedicationEntry(
      name: medication.name,
      dose: medication.dose,
      kind: medication.kind,
      minuteOfDay: _form!.typing!.minuteOfDay,
    ),
  );

  /// Moves what stands in the fields to the list. False if the name is missing.
  bool _addTyping() {
    final typing = _form!.typing?.cleaned;
    if (typing == null) return true;
    if (typing.name.isEmpty) {
      setState(() => _nameMissing = true);
      return false;
    }
    _setTyping(null);
    _addMedication(typing);
    return true;
  }

  Future<({int? minute})?> _pickMinute(int? minute) =>
      pickMinuteOfDay(context, minute: minute ?? _minuteNow);

  Future<void> _setTypingTime() async {
    final picked = await _pickMinute(_form!.typing!.minuteOfDay);
    final typing = _form?.typing;
    if (picked != null && typing != null && mounted) {
      _setTyping(typing.withMinute(picked.minute));
    }
  }

  Future<void> _editTaken(MedicationEntry entry) async {
    final l10n = AppLocalizations.of(context);
    void replace(MedicationEntry? next) {
      final form = _form!;
      _change(
        form.copyWith(
          medications: [
            for (final old in form.medications)
              if (!identical(old, entry)) old else ?next,
          ],
        ),
      );
    }

    final answer = await askQuestion(
      context,
      title: entry.title,
      body: switch (entry.minuteOfDay) {
        final minute? => clockText(context, minute),
        null => l10n.logMedicationNoTime,
      },
      answers: [
        (l10n.logMedicationChangeTime, _Taken.time),
        (l10n.logMedicationRemove, _Taken.remove),
      ],
    );
    if (!mounted) return;
    switch (answer) {
      case null:
        break;
      case _Taken.remove:
        replace(null);
      case _Taken.time:
        final picked = await _pickMinute(entry.minuteOfDay);
        if (picked != null && mounted) replace(entry.withMinute(picked.minute));
    }
  }

  // Saving and leaving.

  Future<void> _alone(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  /// Whether [_day] may be written now. Asks if midnight has passed since the
  /// day was opened as today.
  Future<bool> _mayWrite() async {
    final today = _today;
    if (_day > today && !_stored!.hasRecord) {
      setState(() => _isFuture = true);
      return false;
    }
    if (!_wasToday || _day == today) return true;
    final l10n = AppLocalizations.of(context);
    final agreed = await askQuestion(
      context,
      title: l10n.logDayOverTitle,
      body: l10n.logDayOverBody(
        dateText(ref.read(regionalFormatProvider), _day, today),
      ),
      answers: [(l10n.logDayOverYes, true)],
      cancel: l10n.logLeaveStay,
    );
    if (agreed != true || !mounted) return false;
    _wasToday = false;
    return true;
  }

  /// True if nothing is left to save.
  Future<bool> _save() async {
    final typing = _form?.typing;
    if (typing != null && !typing.isBlank && !_addTyping()) return false;
    _keepDraft();
    final changes = _changes;
    if (changes.isEmpty && !_periodFailed) return true;
    // What is typed from here on would not be in [changes].
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isWaiting = true;
      _saveFailed = false;
      _isFuture = false;
    });
    try {
      if (!changes.isEmpty) {
        final hasRecord = !_form!.isEmpty;
        if (!await _write(changes) || !mounted) return false;
        if (_day == _today && hasRecord) _noteRecord();
      }
      if (_periodFailed || changes.values.containsKey(LogField.bleeding)) {
        await _suggestPeriod();
      }
      return mounted;
    } on Exception {
      if (mounted) setState(() => _saveFailed = true);
      return false;
    } finally {
      if (mounted) setState(() => _isWaiting = false);
    }
  }

  /// False if the user changed their mind. An error means that nothing was
  /// written.
  Future<bool> _write(LogChanges changes) async {
    var inBetween = false;
    if (await startsPeriod(_diary, _day, changes)) {
      if (!mounted) return false;
      final meaning = await askBleedingMeaning(context);
      if (meaning == null) return false;
      inBetween = meaning == BleedingMeaning.inBetween;
    }
    Future<ConfirmationNeeded?> write({required bool confirmed}) async {
      _isWriting = true;
      await _draftWrites;
      return saveLogChanges(
        _diary,
        _day,
        changes,
        inBetween: inBetween,
        confirmed: confirmed,
      );
    }

    try {
      // The clock is asked right before each write.
      if (!mounted || !await _mayWrite()) return false;
      final needed = await write(confirmed: false);
      if (needed != null) {
        _isWriting = false;
        if (!mounted || !await _agree(needed)) return false;
        if (!mounted || !await _mayWrite()) return false;
        await write(confirmed: true);
      }
      _draft = null;
      _draftFailed = false;
      // What is stored now, and not the copy from before.
      StoredDay? stored;
      try {
        stored = await readStoredDay(_diary, _day);
      } on Exception {
        // The day is saved. Only showing it failed, and nothing of the old
        // changes may be left to be saved again.
      }
      if (!mounted) return false;
      setState(() {
        _stored = stored;
        _form = stored?.form;
        _readFailed = stored == null;
        _draftIsBack = false;
      });
      _fillTexts();
      return true;
    } finally {
      _isWriting = false;
    }
  }

  Future<bool> _agree(ConfirmationNeeded needed) => askPeriodChange(
    context,
    needed,
    format: ref.read(regionalFormatProvider),
    today: _today,
  );

  /// Bleeding between periods on several days in a row can be a period after
  /// all. The user decides, once for each stretch.
  Future<void> _suggestPeriod() async {
    final DayRange? days;
    try {
      days = await inBetweenDays(_diary, _day);
    } on Exception {
      // The day itself is saved. The next bleeding asks again.
      return;
    }
    _periodFailed = false;
    if (days == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    final answer = await askQuestion(
      context,
      title: l10n.logInBetweenTitle,
      body: l10n.logInBetweenBody(
        datesText(l10n, ref.read(regionalFormatProvider), days, _today),
      ),
      answers: [(l10n.logInBetweenYes, true)],
      cancel: l10n.todayNewPeriodNo,
    );
    if (!mounted) return;
    // Until it is written. Saving again then asks again.
    _periodFailed = true;
    if (answer != true) {
      await keepInBetween(_diary, days);
      _periodFailed = false;
      return;
    }
    final needed = await makePeriodOf(_diary, days, confirmed: false);
    if (!mounted) return;
    if (needed != null && await _agree(needed)) {
      await makePeriodOf(_diary, days, confirmed: true);
    }
    _periodFailed = false;
  }

  Future<void> _discard() async {
    setState(() {
      _form = _stored!.form;
      _draftIsBack = false;
      _saveFailed = false;
      _isFuture = false;
      _nameMissing = false;
    });
    _fillTexts();
    _keepDraft();
    await _draftWrites;
  }

  /// Whether the day on the screen can be left. Asks if something is unsaved.
  Future<bool> _mayLeave() async {
    if (_changes.isEmpty) return true;
    _keepDraft();
    final l10n = AppLocalizations.of(context);
    final answer = await askQuestion(
      context,
      title: l10n.logLeaveTitle,
      body: l10n.logLeaveBody,
      answers: [
        (l10n.save, _Leave.save),
        (l10n.logLeaveDiscard, _Leave.discard),
      ],
      cancel: l10n.logLeaveStay,
    );
    if (!mounted) return false;
    switch (answer) {
      case null:
        return false;
      case _Leave.save:
        return _save();
      case _Leave.discard:
        await _discard();
        return mounted;
    }
  }

  void _leave() {
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _close() async {
    if (await _mayLeave()) _leave();
  }

  Future<void> _goTo(Day day) async {
    // A day after today without a record becomes today, see [_read].
    if (await _mayLeave()) _move(day);
  }

  Future<void> _saveAndClose() async {
    if (await _save()) _leave();
  }

  /// The list of labels can be another one after that.
  Future<void> _editLabels() async {
    _keepDraft();
    await context.push<void>(AppRoute.labels.path);
    if (mounted) await _read(_day, changes: _changes);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _changes.isEmpty,
    onPopInvokedWithResult: (didPop, _) {
      // As in [_move]. The screen is disposed only after the transition.
      didPop ? _keepDraft() : unawaited(_alone(_close));
    },
    child: LogView(
      day: _day,
      today: _today,
      format: ref.watch(regionalFormatProvider),
      stored: _stored,
      form: _form,
      readFailed: _readFailed,
      isSlow: _isSlow,
      isWaiting: _isWaiting,
      saveFailed: _saveFailed,
      isFuture: _isFuture,
      draftIsBack: _draftIsBack,
      nameMissing: _nameMissing,
      note: _note,
      medicationName: _name,
      medicationDose: _dose,
      actions: LogActions(
        onDay: (day) => _alone(() => _goTo(day)),
        onClose: () => Navigator.maybePop(context),
        onReadAgain: _readAgain,
        onDiscardDraft: () => _alone(_discard),
        onLog: (log) => _change(_form!.copyWith(log: log)),
        onLabel: _setLabel,
        onNoSymptoms: (chosen) => _alone(() => _setNoSymptoms(chosen)),
        onEditLabels: () => _alone(_editLabels),
        onTake: _take,
        onTaken: (entry) => _alone(() => _editTaken(entry)),
        onOpenMedication: _openMedication,
        onTyping: _setTypingKind,
        onSuggestion: _suggest,
        onTypingTime: () => _alone(_setTypingTime),
        onAddTyping: _addTyping,
        onSave: () => _alone(_saveAndClose),
      ),
    ),
  );
}
