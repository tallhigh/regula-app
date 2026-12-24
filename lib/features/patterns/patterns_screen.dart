import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/language.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/features/patterns/found_patterns.dart';
import 'package:regula/features/patterns/patterns_data.dart';
import 'package:regula/features/patterns/patterns_view.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';

/// `design/png/Patterns.png` and `Patterns-Empty.png`. What it does is
/// described in `docs/patterns-screen.md`.
class PatternsScreen extends ConsumerStatefulWidget {
  const PatternsScreen({super.key});

  @override
  ConsumerState<PatternsScreen> createState() => _PatternsScreenState();
}

class _PatternsScreenState extends ConsumerState<PatternsScreen> {
  /// As on Today: how often the day is compared with the clock, and when a
  /// slow phone gets to see a text.
  static const _dayCheck = Duration(minutes: 1);
  static const _slow = Duration(milliseconds: 500);

  late final AppLifecycleListener _lifecycle;
  Timer? _clock;
  Timer? _slowTimer;

  /// False while another tab or screen covers this one.
  bool _visible = false;

  /// Null until the diary has been read, or if that failed.
  PatternsData? _data;
  List<FoundPattern> _found = const [];
  bool _readFailed = false;
  bool _isSlow = false;

  /// Only the newest read counts.
  int _reads = 0;
  bool _opening = false;

  RegulaDatabase get _diary => ref.read(diaryProvider);
  Day get _today => ref.read(localNowProvider)().day;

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

  /// Another screen can change the diary, so it is read again whenever this
  /// one comes back into view.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) {
      _opening = false;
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
    final data = _data;
    if (data != null && data.today != _today) unawaited(_read());
  }

  Future<void> _read() async {
    final read = ++_reads;
    if (_data == null) {
      _slowTimer?.cancel();
      _slowTimer = Timer(_slow, () => setState(() => _isSlow = true));
    }
    final diary = _diary;
    final today = _today;
    PatternsData? next;
    try {
      next = await readPatterns(diary, today);
    } on Exception {
      // The user is told below.
    }
    if (!mounted || read != _reads) return;
    _slowTimer?.cancel();
    setState(() {
      _data = next;
      _readFailed = next == null;
      _isSlow = false;
      if (next == null) _found = const [];
    });
    if (next != null) await _find(read, diary, today);
  }

  /// The search can take long, so the rest of the screen does not wait for it.
  /// Its result belongs to the diary it was started with. After a lock this
  /// state is gone, also if the next diary shows the same screen, so an old
  /// result never gets there.
  Future<void> _find(int read, RegulaDatabase diary, Day today) async {
    var found = const <FoundPattern>[];
    try {
      found = await ref.read(findPatternsProvider)(diary, today);
    } on Exception {
      // Without a result there is no card. Everything else is still there.
    }
    if (!mounted || read != _reads) return;
    setState(() => _found = found);
  }

  void _readAgain() {
    setState(() => _readFailed = false);
    unawaited(_read());
  }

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

  @override
  Widget build(BuildContext context) => PatternsView(
    data: _data,
    found: _found,
    format: ref.watch(regionalFormatProvider),
    readFailed: _readFailed,
    isSlow: _isSlow,
    onReadAgain: _readAgain,
    onLogToday: () => _open(AppRoute.logOf(_today)),
    onAddPeriods: () => _open(AppRoute.periodNew.path),
    onOpen: _open,
  );
}
