import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/calendar/calendar_data.dart';
import 'package:regula/features/calendar/calendar_menu.dart';
import 'package:regula/features/calendar/calendar_view.dart';
import 'package:regula/features/period/period_changes.dart';
import 'package:regula/features/period/period_sheets.dart';
import 'package:regula/features/period/period_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/message_bar.dart';

/// `design/png/Calendar.png`. What it does is described in `docs/calendar.md`.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

/// [undo] is what one of the actions would undo.
typedef _Message = ({
  String text,
  List<(String, VoidCallback)> actions,
  PeriodUndo? undo,
});

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  /// As on Today: how often the day is compared with the clock, and when a
  /// slow phone gets to see a text.
  static const _dayCheck = Duration(minutes: 1);
  static const _slow = Duration(milliseconds: 500);

  /// How long the bar with "undo" stays.
  static const _messageTime = Duration(seconds: 5);

  late final AppLifecycleListener _lifecycle;
  late final CalendarMonths _months;
  Timer? _clock;
  Timer? _slowTimer;
  Timer? _messageTimer;

  /// False while another tab or screen covers this one.
  bool _visible = false;

  CalendarOverview? _overview;
  bool _readFailed = false;
  bool _isSlow = false;
  _Message? _message;

  /// The last day with a record, and the day on which it was looked for.
  Day? _lastRecord;
  Day? _lookedOn;

  /// Only the newest read counts.
  int _reads = 0;

  /// While something is opened or written. A second tap does nothing then.
  bool _busy = false;

  RegulaDatabase get _diary => ref.read(diaryProvider);
  Day get _today => ref.read(localNowProvider)().day;

  @override
  void initState() {
    super.initState();
    _months = CalendarMonths(
      _diary,
      onFailed: () => setState(() => _readFailed = true),
    );
    _lifecycle = AppLifecycleListener(
      onHide: _stopClock,
      onResume: () {
        if (!_visible) return;
        _checkDay();
        _startClock();
      },
    );
  }

  /// Another screen can change the diary, so it is read again whenever this
  /// one comes back into view.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) {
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
    _messageTimer?.cancel();
    _months.dispose();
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

  void _checkDay() {
    final overview = _overview;
    if (overview != null && overview.today != _today) unawaited(_read());
  }

  Future<void> _read() async {
    final read = ++_reads;
    if (_overview == null) {
      _slowTimer?.cancel();
      _slowTimer = Timer(_slow, () => setState(() => _isSlow = true));
    }
    final today = _today;
    final undo = _message?.undo;
    var isOutdated = false;
    CalendarOverview? next;
    try {
      isOutdated = undo != null && await undo.isOutdated(_diary);
      next = await readOverview(_diary, today);
    } on Exception {
      // The user is told below.
    }
    if (!mounted || read != _reads) return;
    _slowTimer?.cancel();
    if (next != null) _months.refresh(next.triggers);
    setState(() {
      _overview = next?.withLastRecord(_lastRecord);
      _readFailed = next == null;
      _isSlow = false;
    });
    if (isOutdated && _message?.undo == undo) _hideMessage();
    if (next != null) unawaited(_findLastRecord(today));
  }

  /// Nobody can record a day after today. Such days are there only if the clock
  /// was set back, so once is enough while it goes forward.
  Future<void> _findLastRecord(Day today) async {
    final lookedOn = _lookedOn;
    if (lookedOn != null && today >= lookedOn) return;
    _lookedOn = today;
    // The months on the screen are read first.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    try {
      _lastRecord = await readLastRecord(_diary);
    } on Exception {
      // The calendar works without it. The next visit tries again.
      _lookedOn = lookedOn;
      return;
    }
    if (!mounted) return;
    setState(() => _overview = _overview?.withLastRecord(_lastRecord));
  }

  void _readAgain() {
    setState(() {
      _readFailed = false;
      _overview = null;
    });
    unawaited(_read());
  }

  /// The time goes on behind other screens. A new message takes the place of the
  /// old one, so only the last change can be undone.
  ///
  /// With a screen reader the bar stays, five seconds are too short to find it.
  void _show(
    String text,
    List<(String, VoidCallback)> actions, {
    PeriodUndo? undo,
  }) {
    _messageTimer?.cancel();
    setState(() => _message = (text: text, actions: actions, undo: undo));
    if (MediaQuery.accessibleNavigationOf(context)) return;
    _messageTimer = Timer(_messageTime, _hideMessage);
  }

  void _hideMessage() {
    _messageTimer?.cancel();
    if (_message != null) setState(() => _message = null);
  }

  Future<void> _alone(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  Future<void> _openMenu() async {
    final path = await showCalendarMenu(
      context,
      format: ref.read(regionalFormatProvider),
      today: _today,
      periods: _overview?.periods ?? const [],
    );
    if (path != null && mounted) await _openPeriod(path);
  }

  Future<void> _openDay(Day day) async {
    if (day > _today) return;
    await _open<void>(AppRoute.logOf(day));
  }

  Future<void> _openPeriod(String path) => _open<PeriodUndo>(
    path,
    onResult: (deleted) =>
        _offerUndo(AppLocalizations.of(context).periodDeleted, deleted),
  );

  /// Ends when the screen is there and takes the taps, not when it is left: a
  /// screen that `go` removes never gives a result.
  Future<void> _open<T>(String path, {ValueChanged<T>? onResult}) async {
    unawaited(
      context.push<T>(path).then((result) {
        if (result != null && mounted) onResult?.call(result);
      }),
    );
    await WidgetsBinding.instance.endOfFrame;
  }

  void _offerUndo(String text, PeriodUndo undo, {Day? editAt}) {
    final l10n = AppLocalizations.of(context);
    _show(text, [
      if (editAt != null) (l10n.edit, () => _alone(() => _editAt(editAt))),
      (l10n.undo, () => _alone(() => _undo(undo))),
    ], undo: undo);
  }

  Future<void> _undo(PeriodUndo undo) async {
    _hideMessage();
    try {
      await undo.restore(_diary);
    } on Exception {
      if (mounted) _offerUndo(AppLocalizations.of(context).saveFailed, undo);
      return;
    }
    if (mounted) await _read();
  }

  /// On a day of a period this opens the period, there is nothing to add.
  Future<void> _addStart(Day day) async {
    final today = _today;
    if (day > today) return;
    final l10n = AppLocalizations.of(context);
    final format = ref.read(regionalFormatProvider);
    try {
      final periods = await _diary.readPeriods();
      if (!mounted) return;
      final range = DayRange(day, day);
      if (periodsIn(periods, range).firstOrNull case final period?) {
        return await _openPeriod(AppRoute.periodOf(period.id));
      }
      final undo = await savePeriodAsking(
        context,
        _diary,
        format: format,
        today: today,
        id: null,
        others: periods,
        range: range,
      );
      if (undo == null || !mounted) return;
      if (day == today) {
        unawaited(ref.read(remindersProvider.notifier).noteLoggedToday());
      }
      await _read();
      if (!mounted) return;
      final saved = _periodAt(day)?.range ?? range;
      _offerUndo(
        saved.start == saved.end
            ? l10n.calendarStartAdded(dateText(format, day, today))
            : l10n.calendarStartJoined(datesText(l10n, format, saved, today)),
        undo,
        editAt: day,
      );
    } on Exception {
      if (!mounted) return;
      _show(l10n.saveFailed, [
        (l10n.tryAgain, () => _alone(() => _addStart(day))),
      ]);
    }
  }

  Period? _periodAt(Day day) =>
      periodsIn(_overview?.periods ?? const [], DayRange(day, day)).firstOrNull;

  Future<void> _editAt(Day day) async {
    final period = _periodAt(day);
    if (period != null) await _openPeriod(AppRoute.periodOf(period.id));
  }

  @override
  Widget build(BuildContext context) => CalendarView(
    overview: _overview,
    months: _months,
    format: ref.watch(regionalFormatProvider),
    readFailed: _readFailed,
    isSlow: _isSlow,
    bar: switch (_message) {
      (:final text, :final actions, undo: _) => RegulaMessageBar(
        message: text,
        actions: actions,
        onClose: MediaQuery.accessibleNavigationOf(context)
            ? _hideMessage
            : null,
      ),
      null => null,
    },
    onReadAgain: _readAgain,
    onMenu: () => _alone(_openMenu),
    onDay: (day) => _alone(() => _openDay(day)),
    onLongPress: (day) => _alone(() => _addStart(day)),
  );
}
