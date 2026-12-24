import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/services/session/session.dart';

/// Remembers from the button to the lock screen that the user has locked the
/// diary. Face or finger would open it again at once.
class LockByHand {
  LockByHand._(this._controls, this._isOpen);

  final LockControls _controls;
  final bool Function() _isOpen;
  bool _justNow = false;

  /// False if there is no PIN and the diary is still open.
  bool lock() {
    _justNow = true;
    _controls.lock();
    if (_isOpen()) _justNow = false;
    return !_isOpen();
  }

  /// True only for the first question after [lock].
  bool take() {
    final justNow = _justNow;
    _justNow = false;
    return justNow;
  }
}

final lockByHandProvider = Provider<LockByHand>(
  (ref) => LockByHand._(
    ref.watch(lockControlsProvider),
    () => ref.read(sessionProvider) is SessionOpen,
  ),
);
