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
import 'package:regula/features/lock/lock_by_hand.dart';
import 'package:regula/features/period/period_question.dart';
import 'package:regula/features/today/today_changes.dart';
import 'package:regula/features/today/today_data.dart';
import 'package:regula/features/today/today_questions.dart';
import 'package:regula/features/today/today_view.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';

/// `design/png/Main.png`, `First-Use.png` and `Predictions-Off.png`. What it
/// does is described in `docs/today.md`.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

/// A tapped bleeding level, null to remove the record. The diary and the clock
/// are the ones of the tap, so a tap still counts if the screen goes away.
typedef _BleedingTap = ({
  RegulaDatabase diary,
  Day Function() today,
  Day day,
  Bleeding? level,
});

class _TodayScreenState extends ConsumerState<TodayScreen> {
  /// How often the day is compared with the clock. Waiting for midnight itself
  /// would go wrong when the clock, the time zone or the summer time changes.
  static const _dayCheck = Duration(minutes: 1);

  /// Reading takes a few milliseconds. Only a slow phone gets to see a text.
  static const _slow = Duration(milliseconds: 500);

  /// A second tap on the same level this soon is part of a double tap, not a
  /// wish to clear.
  static const _doubleTap = Duration(milliseconds: 300);

  late final AppLifecycleListener _lifecycle;
  Timer? _clock;
  Timer? _slowTimer;
  Timer? _tapTimer;

  /// False while another tab or screen covers this one.
  bool _visible = false;

  /// Null until the diary has been read, or if that failed.
  TodayData? _data;
  bool _readFailed = false;
  bool _isSlow = false;
  bool _saveFailed = false;

  /// Only the newest read counts, and none while something is being written.
  int _reads = 0;
  int _writes = 0;
  Future<void> _labelWrites = Future.value();
  bool _bleedingBusy = false;

  /// The newest tap that has not been written. An older one does not matter
  /// any more.
  _BleedingTap? _nextBleeding;

  /// Where the last tap on the bleeding levels went.
  int? _lastTapped;

  /// While a question sheet is open.
  bool _asking = false;
  bool _opening = false;

  /// The day the reminders know about.
  Day? _noted;

  RegulaDatabase get _diary => ref.read(diaryProvider);
  Day get _today => _dayOfClock()();

  /// Can still be asked when the screen has gone.
  Day Function() _dayOfClock() {
    final now = ref.read(localNowProvider);
    return () => now().day;
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: _stopClock,
      onResume: () {
        if (!_visible) return;
        _checkDay();
        _startClock();
      },
    );
  }

  /// Another screen can change the diary, so it is read again whenever this one
  /// comes back into view.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) {
      _opening = false;
      _saveFailed = false;
      _startClock();
      unawaited(_read());
    } else {
      _stopClock();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _stopClock();
    _slowTimer?.cancel();
    _tapTimer?.cancel();
    super.dispose();
  }

  void _startClock() {
    _stopClock();
    _clock = Timer.periodic(_dayCheck, (_) => _checkDay());
  }

  void _stopClock() {
    _clock?.cancel();
    _clock = null;
  }

  /// Shows the new day if there is one. An open question is about the old day,
  /// so it closes without an answer.
  void _checkDay() {
    final data = _data;
    if (data == null || data.day == _today) return;
    if (_asking) Navigator.of(context, rootNavigator: true).pop();
    unawaited(_read());
  }

  Future<T> _ask<T>(Future<T> Function() question) async {
    _asking = true;
    try {
      return await question();
    } finally {
      _asking = false;
    }
  }

  Future<void> _read({bool keepLabels = false}) async {
    final read = ++_reads;
    bool current() => mounted && read == _reads && _writes == 0;
    if (_data == null) {
      _slowTimer?.cancel();
      _slowTimer = Timer(_slow, () => setState(() => _isSlow = true));
    }
    final day = _today;
    final shown = _data;
    TodayData? next;
    try {
      next = await readToday(
        _diary,
        day,
        quickLabels: keepLabels && shown?.day == day
            ? shown?.quickLabels
            : null,
      );
    } on Exception {
      // The user is told below.
    }
    if (!current()) return;
    _slowTimer?.cancel();
    setState(() {
      _data = next;
      _readFailed = next == null;
      _isSlow = false;
      if (shown?.day != day) _saveFailed = false;
    });
    if (next != null && next.hasRecord && _noted != day) _noteRecord(day);
  }

  void _readAgain() {
    setState(() => _readFailed = false);
    unawaited(_read());
  }

  /// No reminder for a day that has a record. The same in every diary.
  void _noteRecord(Day day) {
    if (day != _today) return;
    _noted = day;
    unawaited(ref.read(remindersProvider.notifier).noteLoggedToday());
  }

  /// Runs [write] and shows what the diary holds after it. [write] returns
  /// whether it left a record for [day]. It looks at the clock right before it
  /// writes, and writes nothing if [day] is over.
  Future<void> _write(Day day, Future<bool> Function() write) async {
    _writes++;
    if (_saveFailed && mounted) setState(() => _saveFailed = false);
    var failed = false;
    try {
      if (await write() && mounted) _noteRecord(day);
    } on Exception {
      failed = true;
    }
    _writes--;
    if (!mounted) return;
    if (failed) setState(() => _saveFailed = true);
    if (_writes == 0) await _read(keepLabels: true);
  }

  /// [value] is null for a tap on the level that is shown as chosen.
  void _setBleeding(int? value) {
    final data = _data;
    final tapped = value ?? data?.log.bleeding?.index;
    if (data == null || tapped == null) return;
    final repeated =
        tapped == _lastTapped &&
        (_bleedingBusy || (_tapTimer?.isActive ?? false));
    _lastTapped = tapped;
    _tapTimer?.cancel();
    _tapTimer = Timer(_doubleTap, () {});
    if (repeated) return;
    if (data.day != _today) return _checkDay();
    _nextBleeding = (
      diary: _diary,
      today: _dayOfClock(),
      day: data.day,
      // While another level is on its way, the shown one is no longer chosen.
      level: value == null && !_bleedingBusy ? null : Bleeding.values[tapped],
    );
    if (!_bleedingBusy) unawaited(_saveBleedingTaps());
  }

  Future<void> _saveBleedingTaps() async {
    _bleedingBusy = true;
    try {
      while (true) {
        final tap = _nextBleeding;
        if (tap == null) break;
        _nextBleeding = null;
        await _write(tap.day, () => _saveBleeding(tap));
      }
    } finally {
      _bleedingBusy = false;
    }
  }

  Future<bool> _saveBleeding(_BleedingTap tap) async {
    final (:diary, :today, :day, :level) = tap;
    // Nothing is asked for a tap that a newer one has replaced.
    bool canAsk() => mounted && _nextBleeding == null && today() == day;
    // Saving replaces the whole day, so it starts from what is stored now.
    final log = await readDayLog(diary, day);
    var save = ({required bool confirmed}) => diary.saveDayLog(
      log.copyWith(bleeding: () => level),
      confirmed: confirmed,
    );
    if (level != null &&
        level.index > Bleeding.spotting.index &&
        // Answered before. The answer goes when the bleeding does.
        !log.notPeriod &&
        !joinsPeriod(await diary.readPeriods(), day)) {
      if (!canAsk()) return false;
      switch (await _ask(() => askBleedingMeaning(context))) {
        case null:
          return false;
        case BleedingMeaning.newPeriod:
          break;
        case BleedingMeaning.inBetween:
          save = ({required confirmed}) =>
              saveBleedingInBetween(diary, log, level, confirmed: confirmed);
      }
    }
    if (today() != day) return false;
    final result = await save(confirmed: false);
    if (result is ConfirmationNeeded) {
      if (!canAsk()) return false;
      final agreed = await _ask(
        () => askPeriodChange(
          context,
          result,
          format: ref.read(regionalFormatProvider),
          today: day,
        ),
      );
      if (!agreed) return false;
      if (today() != day) return false;
      await save(confirmed: true);
    }
    if (mounted) setState(() => _data = _data?.withBleeding(level));
    return level != null;
  }

  /// [severity] is null for a label without one. Taps can come quickly, so the
  /// chip changes at once and the writes follow in order.
  void _setLabel(Label label, {required bool on, int? severity}) {
    final data = _data;
    if (data == null) return;
    if (data.day != _today) return _checkDay();
    final diary = _diary;
    final today = _dayOfClock();
    final record = on
        ? DayLabel(
            day: data.day,
            labelId: label.id,
            severity: severity,
            durationMinutes: data.recorded[label.id]?.durationMinutes,
          )
        : null;
    setState(() => _data = data.withLabel(label.id, record));
    final before = _labelWrites;
    _labelWrites = _write(data.day, () async {
      await before;
      if (today() != data.day) return false;
      await (record == null
          ? diary.removeDayLabel(data.day, label.id)
          : diary.saveDayLabel(record));
      return record != null;
    });
  }

  Future<void> _showPredictions() => _write(_today, () async {
    await _diary.writeShowPredictions(true);
    return false;
  });

  /// One screen for a double tap.
  Future<void> _open(String path) async {
    if (_opening) return;
    _opening = true;
    try {
      await context.push<void>(path);
    } finally {
      _opening = false;
    }
  }

  /// Without a PIN there is nothing to lock, so the button leads to the screen
  /// that sets one.
  void _lock() {
    if (!ref.read(lockByHandProvider).lock()) {
      unawaited(_open(AppRoute.appLock.path));
    }
  }

  @override
  Widget build(BuildContext context) => TodayView(
    day: _data?.day ?? _today,
    format: ref.watch(regionalFormatProvider),
    data: _data,
    readFailed: _readFailed,
    isSlow: _isSlow,
    saveFailed: _saveFailed,
    onReadAgain: _readAgain,
    onLock: _lock,
    onAddPeriod: () => _open(AppRoute.periodNew.path),
    onShowPredictions: _showPredictions,
    onBleeding: _setBleeding,
    onLabel: _setLabel,
    onWholeDay: () => _open(AppRoute.logOf(_today)),
  );
}
