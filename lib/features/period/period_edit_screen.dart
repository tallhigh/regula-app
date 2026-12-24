import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/language.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/features/period/period_changes.dart';
import 'package:regula/features/period/period_edit_view.dart';
import 'package:regula/features/period/period_sheets.dart';
import 'package:regula/features/period/period_texts.dart';
import 'package:regula/features/today/today_data.dart'
    show emptyRulerDays, maxRulerDays;
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';

/// `design/png/Period-Edit.png`. What it does is described in
/// `docs/calendar.md`.
///
/// Leaves with a [PeriodUndo] if the period was deleted. The screen below
/// offers to undo it.
class PeriodEditScreen extends ConsumerStatefulWidget {
  const PeriodEditScreen({required this.period, super.key});

  /// The row id of the period. Null adds a new one.
  final int? period;

  @override
  ConsumerState<PeriodEditScreen> createState() => _PeriodEditScreenState();
}

class _PeriodEditScreenState extends ConsumerState<PeriodEditScreen> {
  /// Only a slow phone gets to see a text.
  static const _slow = Duration(milliseconds: 500);

  Timer? _slowTimer;
  PeriodEditPhase _phase = PeriodEditPhase.loading;
  bool _isSlow = false;
  bool _busy = false;
  bool _saveFailed = false;

  /// The stored period. Null for a new one.
  Period? _stored;

  /// All other periods, oldest first.
  List<Period> _others = const [];

  /// What is stored in the months read so far, by the first day of the month.
  final _months = <Day, MonthRecords>{};

  Day? _start;
  Day? _end;

  /// The days whose level was changed here.
  final _levels = <Day, Bleeding?>{};
  bool _excluded = false;

  /// The period saved last without leaving the screen.
  DayRange? _added;

  RegulaDatabase get _diary => ref.read(diaryProvider);
  Day get _today => ref.read(localNowProvider)().day;
  RegionalFormat get _format => ref.read(regionalFormatProvider);

  DayRange? get _range => switch ((_start, _end)) {
    (final start?, final end?) => DayRange(start, end),
    _ => null,
  };

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    _slowTimer?.cancel();
    _slowTimer = Timer(_slow, () => setState(() => _isSlow = true));
    var phase = PeriodEditPhase.failed;
    try {
      final id = widget.period;
      final periods = await _diary.readPeriods();
      final stored = periods.where((period) => period.id == id).firstOrNull;
      _others = [
        for (final period in periods)
          if (period.id != id) period,
      ];
      if (id != null && stored == null) {
        phase = PeriodEditPhase.missing;
      } else {
        _stored = stored;
        _start = stored?.start;
        _end = stored?.end;
        _excluded = stored?.excludedFromPrediction ?? false;
        await _readMonths();
        phase = PeriodEditPhase.ready;
      }
    } on Exception {
      // The user is told below.
    }
    if (!mounted) return;
    _slowTimer?.cancel();
    setState(() {
      _phase = phase;
      _isSlow = false;
    });
  }

  void _readAgain() {
    setState(() => _phase = PeriodEditPhase.loading);
    unawaited(_read());
  }

  /// The days of the cycle that the period starts. Null before there is one.
  DayRange? get _cycle {
    final start = _start;
    if (start == null) return null;
    final next = _others.where((period) => period.start > start).firstOrNull;
    final last = next?.start.addDays(-1) ?? _today;
    return last < start ? null : DayRange(start, last);
  }

  /// Reads the months that the rows and the ruler need.
  Future<void> _readMonths() async {
    final range = _range;
    if (range == null) return;
    final cycle = _cycle;
    final all = cycle == null || cycle.length > maxRulerDays
        ? range
        : range.span(cycle);
    for (
      var first = Day(all.start.year, all.start.month, 1);
      first <= all.end;
      first = nextMonth(first)
    ) {
      _months[first] ??= await _diary.readMonth(first.year, first.month);
    }
  }

  MonthRecords? _monthOf(Day day) => _months[Day(day.year, day.month, 1)];

  Bleeding? _levelOf(Day day) => _levels.containsKey(day)
      ? _levels[day]
      : _monthOf(day)?.dayLogs
            .where((log) => log.day == day)
            .firstOrNull
            ?.bleeding;

  /// Null without a period, or if the ticks would run into each other.
  CycleRulerData? _ruler() {
    final cycle = _cycle;
    final range = _range;
    if (cycle == null || range == null) return null;
    final running = !_others.any((period) => period.start > cycle.start);
    final days = running
        ? math.max(emptyRulerDays, (cycle.length / 7).ceil() * 7)
        : cycle.length;
    if (days > maxRulerDays) return null;
    return CycleRulerData(
      dayCount: days,
      today: running ? cycle.length : null,
      bleeding: [
        for (final day in cycle.days) _barOf(day, range, _stored?.range),
      ],
    );
  }

  RulerBleeding? _barOf(Day day, DayRange range, DayRange? stored) {
    final level = _levelOf(day);
    if (!range.contains(day)) {
      // A day that is taken out of the period loses its bleeding.
      return level == null || (stored?.contains(day) ?? false)
          ? null
          : RulerBleeding.values[level.index];
    }
    if (level != null) return RulerBleeding.values[level.index];
    // A day without a level belongs to the period all the same. The only other
    // kind is the empty day that a period may have in its middle.
    final isEmptyDay =
        stored != null &&
        stored.start == range.start &&
        stored.end == range.end &&
        !_levels.containsKey(day) &&
        !(_monthOf(day)?.markedDays.contains(day) ?? false);
    return isEmptyDay ? null : RulerBleeding.spotting;
  }

  /// Whether [day] would not count for the period. In a stored one that is also
  /// a day with bleeding in between.
  bool _isNone(Day day) {
    if (_levels.containsKey(day)) return _levels[day] == Bleeding.none;
    final log = _monthOf(day)?.dayLogs
        .where((log) => log.day == day)
        .firstOrNull;
    return (_stored == null ? log?.bleeding : log?.periodLevel) ==
        Bleeding.none;
  }

  /// Why the period cannot be saved.
  String? _problem(AppLocalizations l10n) {
    final range = _range;
    final stored = _stored;
    if (range == null) return null;
    // Nothing would be left of the period. Only the button for it deletes one,
    // because that can be undone.
    if (_levels.isNotEmpty && range.days.every(_isNone)) {
      return stored == null ? l10n.periodAllNone : l10n.periodAllNoneStored;
    }
    if (stored != null &&
        stored.start == range.start &&
        stored.end == range.end) {
      return null;
    }
    if (range.end > _today) return l10n.periodInFuture;
    final hit = periodsIn(_others, range);
    return hit.isEmpty
        ? null
        : l10n.periodOverlap(
            dateListText(l10n, _format, hit.map((p) => p.range), _today),
          );
  }

  Future<void> _setDates(Day start, Day end) async {
    setState(() {
      _start = start;
      _end = end;
      _added = null;
      _saveFailed = false;
    });
    try {
      await _readMonths();
      if (mounted) setState(() {});
    } on Exception {
      // Without the stored levels the rows would say something wrong.
      if (mounted) setState(() => _phase = PeriodEditPhase.failed);
    }
  }

  /// Runs one thing at a time, a double tap counts once.
  Future<void> _alone(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  Future<void> _pickStart({Day? month}) async {
    final today = _today;
    final start = await pickDay(
      context,
      title: AppLocalizations.of(context).periodFirstDay,
      format: _format,
      month: _start ?? month ?? today,
      selected: _start,
      firstDay: null,
      lastDay: today,
    );
    if (start == null || !mounted) return;
    final end = _end;
    final isNew = _start == null;
    await _setDates(start, end == null || end < start ? start : end);
    // Saves a tap for every period that is entered later.
    if (isNew && start < today && mounted) await _pickEnd();
  }

  Future<void> _pickEnd() async {
    final start = _start;
    if (start == null) return _pickStart();
    final end = await pickDay(
      context,
      title: AppLocalizations.of(context).periodLastDay,
      format: _format,
      month: _end ?? start,
      selected: _end,
      firstDay: start,
      lastDay: _today,
    );
    if (end != null && mounted) await _setDates(start, end);
  }

  Future<void> _pickLevel(Day day) async {
    final picked = await pickLevel(
      context,
      title: dateText(_format, day, _today),
      level: _levelOf(day),
    );
    if (picked != null && mounted) {
      setState(() => _levels[day] = picked.level);
    }
  }

  /// True after the period has been written.
  Future<bool> _write() async {
    final range = _range;
    // The day can have changed since the dates were checked.
    if (range == null || _problem(AppLocalizations.of(context)) != null) {
      setState(() {});
      return false;
    }
    setState(() => _saveFailed = false);
    try {
      final saved = await savePeriodAsking(
        context,
        _diary,
        format: _format,
        today: _today,
        id: _stored?.id,
        others: _others,
        range: range,
        levels: {
          for (final MapEntry(key: day, value: level) in _levels.entries)
            if (range.contains(day)) day: level,
        },
        excluded: _excluded == (_stored?.excludedFromPrediction ?? false)
            ? null
            : _excluded,
      );
      if (saved != null && mounted && range.contains(_today)) {
        unawaited(ref.read(remindersProvider.notifier).noteLoggedToday());
      }
      return saved != null && mounted;
    } on Exception {
      if (mounted) setState(() => _saveFailed = true);
      return false;
    }
  }

  Future<void> _save() async {
    if (_range == null && _added != null || await _write()) _leave();
  }

  Future<void> _saveAndNext() async {
    final range = _range;
    if (!await _write()) return;
    setState(() {
      _added = range;
      _start = _end = null;
      _excluded = false;
      _levels.clear();
      _months.clear();
      _phase = PeriodEditPhase.loading;
    });
    await _read();
    if (!mounted || _phase != PeriodEditPhase.ready) return;
    // The dates that are stored now. Days with "none" can have made it shorter,
    // and a neighbour longer.
    setState(() {
      _added = periodsIn(_others, range!).firstOrNull?.range;
    });
    // Older periods are entered from the newest to the oldest.
    await _pickStart(month: Day(range!.start.year, range.start.month, 1));
  }

  Future<void> _delete() async {
    setState(() => _saveFailed = false);
    try {
      final deleted = await PeriodUndo.delete(_diary, _stored!.id);
      if (mounted) _leave(deleted);
    } on Exception {
      if (mounted) setState(() => _saveFailed = true);
    }
  }

  void _leave([PeriodUndo? deleted]) {
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.of(context).pop(deleted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final format = ref.watch(regionalFormatProvider);
    final today = _today;
    final range = _range;
    final problem = _problem(l10n);
    final isNew = widget.period == null;
    return PeriodEditView(
      title: isNew ? l10n.screenPeriodNew : l10n.screenPeriodEdit,
      phase: _phase,
      isSlow: _isSlow,
      format: format,
      added: switch (_added) {
        final added? => l10n.periodAdded(datesText(l10n, format, added, today)),
        null => null,
      },
      start: _start == null ? null : dateText(format, _start!, today),
      end: _end == null ? null : dateText(format, _end!, today),
      problem: problem,
      saveFailed: _saveFailed,
      ruler: _ruler(),
      days: [
        if (range != null)
          for (final day in range.days)
            (
              day: day,
              name: dateText(format, day, today),
              level: _levelOf(day),
            ),
      ],
      excluded: _excluded,
      canFinish: range == null && _added != null,
      onReadAgain: _readAgain,
      onStart: () => _alone(_pickStart),
      onEnd: () => _alone(_pickEnd),
      onLevel: (day) => _alone(() => _pickLevel(day)),
      onExcluded: (excluded) => setState(() => _excluded = excluded),
      onSave: problem == null && (range != null || _added != null)
          ? () => _alone(_save)
          : null,
      onSaveAndNext: isNew && problem == null && range != null
          ? () => _alone(_saveAndNext)
          : null,
      onDelete: isNew ? null : () => _alone(_delete),
    );
  }
}

extension on DayRange {
  int get length => end.difference(start) + 1;
}
