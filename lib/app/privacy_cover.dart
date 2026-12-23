import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:regula/app/appearance.dart';
import 'package:regula/services/native_cover.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/theme/regula_colors.dart';

/// Hides the app whenever it is not in front and tells the session about it.
///
/// `inactive` only covers: a permission question, Face ID and the notification
/// shade cause it too. `paused` means the background and starts the lock.
///
/// On coming back the cover stays until the session has decided. The platforms
/// hide the app switcher preview on their own, see `docs/session.md`.
class PrivacyCover extends ConsumerStatefulWidget {
  const PrivacyCover({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PrivacyCover> createState() => _PrivacyCoverState();
}

class _PrivacyCoverState extends ConsumerState<PrivacyCover> {
  late final AppLifecycleListener _lifecycle;
  bool _covered = false;

  /// Counts lifecycle events. Only the newest one may take the cover away.
  int _event = 0;
  Future<void> _returning = Future.value();

  static AppLifecycleState? get _now => WidgetsBinding.instance.lifecycleState;

  LifecycleControls get _session => ref.read(lifecycleControlsProvider);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _changed);
    answerNativeCover(_mayUncover);
  }

  @override
  void dispose() {
    answerNativeCover(null);
    _lifecycle.dispose();
    super.dispose();
  }

  void _changed(AppLifecycleState state) {
    _event++;
    if (state == AppLifecycleState.resumed) {
      _returning = _returned();
      return;
    }
    setState(() => _covered = true);
    if (state == AppLifecycleState.paused) _session.appLeft();
    if (state == AppLifecycleState.detached) _session.lock();
  }

  Future<void> _returned() async {
    final event = _event;
    await _session.appReturned();
    if (mounted && event == _event) setState(() => _covered = false);
  }

  /// True once a frame without the cover is on the screen. The engine keeps at
  /// most two frames in work, so after two more the first one has been drawn.
  Future<bool> _mayUncover() async {
    final event = _event;
    await _returning;
    for (var frame = 0; frame < 3; frame++) {
      if (_covered || event != _event || _now != AppLifecycleState.resumed) {
        return false;
      }
      await SchedulerBinding.instance.endOfFrame;
    }
    return mounted && !_covered && event == _event;
  }

  /// No frame is drawn in the background. Without this one the closed screens
  /// and their unsaved text would stay in memory until the app comes back.
  void _dropScreens() {
    if (_now case AppLifecycleState.paused || AppLifecycleState.hidden) {
      scheduleMicrotask(SchedulerBinding.instance.scheduleWarmUpFrame);
    }
  }

  /// There is no theme up here.
  Color get _color => switch (ref.watch(appearanceProvider)) {
    ThemeMode.light => RegulaColors.light.bg,
    ThemeMode.dark => RegulaColors.dark.bg,
    ThemeMode.system =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark
          ? RegulaColors.dark.bg
          : RegulaColors.light.bg,
  };

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (_, _) => _dropScreens());
    final color = _color;
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.topLeft,
      textDirection: TextDirection.ltr,
      children: [
        ExcludeSemantics(excluding: _covered, child: widget.child),
        if (_covered) ColoredBox(color: color),
      ],
    );
  }
}
