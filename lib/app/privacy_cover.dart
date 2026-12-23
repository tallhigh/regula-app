import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  static AppLifecycleState? get _now => WidgetsBinding.instance.lifecycleState;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _changed);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _changed(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_returned());
      return;
    }
    setState(() => _covered = true);
    final session = ref.read(sessionProvider.notifier);
    if (state == AppLifecycleState.paused) session.appLeft();
    if (state == AppLifecycleState.detached) session.lock();
  }

  Future<void> _returned() async {
    await ref.read(sessionProvider.notifier).appReturned();
    if (mounted && _now == AppLifecycleState.resumed) {
      setState(() => _covered = false);
    }
  }

  /// No frame is drawn in the background. Without this one the closed screens
  /// and their unsaved text would stay in memory until the app comes back.
  void _dropScreens() {
    if (_now case AppLifecycleState.paused || AppLifecycleState.hidden) {
      scheduleMicrotask(SchedulerBinding.instance.scheduleWarmUpFrame);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (_, _) => _dropScreens());
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(excluding: _covered, child: widget.child),
        if (_covered) ColoredBox(color: context.colors.bg),
      ],
    );
  }
}
