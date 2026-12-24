import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/language.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/pin_rules.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/pin_pad.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// The name of the biometrics. Which kind the phone has is not known yet, so
/// it only depends on the platform, as in the introduction.
String biometricsName(AppLocalizations l10n) =>
    defaultTargetPlatform == TargetPlatform.iOS ? l10n.faceId : l10n.biometrics;

/// What every screen with a PIN pad has in common: the digits, one message and
/// the waiting time after wrong PINs. How long to wait is decided by the vault.
abstract class PinEntryState<T extends ConsumerStatefulWidget>
    extends ConsumerState<T> {
  /// Bytes, so that they can be wiped.
  final _digits = Uint8List(maxPinLength);
  int entered = 0;

  /// No key works meanwhile.
  bool busy = false;
  String? error;

  Duration wait = Duration.zero;
  Timer? _countdown;
  late final AppLifecycleListener _lifecycle;

  bool get isWaiting => wait > Duration.zero;

  /// A view of the digits, not a copy.
  Uint8List get pin => Uint8List.sublistView(_digits, 0, entered);

  bool get canConfirm => !busy && !isWaiting && isValidPin(pin);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: lifecycleChanged);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _countdown?.cancel();
    wipe();
    super.dispose();
  }

  static bool get appInFront =>
      switch (WidgetsBinding.instance.lifecycleState) {
        null || AppLifecycleState.resumed => true,
        _ => false,
      };

  /// The countdown stands still in the background.
  void lifecycleChanged(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(readWait());
  }

  void wipe() {
    _digits.fillRange(0, maxPinLength, 0);
    entered = 0;
  }

  void _add(int digit) {
    if (busy || isWaiting || entered == maxPinLength) return;
    setState(() {
      _digits[entered++] = 0x30 + digit;
      error = null;
    });
  }

  void _delete() {
    if (busy || entered == 0) return;
    setState(() => _digits[--entered] = 0);
  }

  /// The same message and the same vibration for everything that went wrong.
  /// Without [wait] a running countdown goes on. With one it stands for the
  /// message.
  void fail(String message, [Duration? wait]) {
    unawaited(HapticFeedback.errorNotification());
    setState(() {
      wipe();
      busy = false;
      error = (wait ?? Duration.zero) > Duration.zero ? null : message;
    });
    if (wait != null) waitFor(wait);
  }

  /// Shows what is left. The vault is asked again at the end.
  void waitFor(Duration left) {
    _countdown?.cancel();
    setState(() {
      wait = left;
      if (isWaiting) wipe();
    });
    if (!isWaiting) return;
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (wait > const Duration(seconds: 1)) {
        setState(() => wait -= const Duration(seconds: 1));
      } else {
        timer.cancel();
        unawaited(readWait());
      }
    });
  }

  Future<void> readWait() async {
    var left = Duration.zero;
    try {
      left = await ref.read(lockControlsProvider).remainingWait();
    } on Exception {
      // The vault refuses the next PIN if there is something left.
    }
    if (!mounted || left == Duration.zero && !isWaiting) return;
    if (left == Duration.zero) error = null;
    waitFor(left);
  }

  /// The pad and what stands above it.
  Widget buildEntry(
    BuildContext context, {
    required Widget top,
    required String heading,
    required PinCorner? corner,
    String? detail,
    String? note,
    double headingRoom = 0,
  }) {
    final format = ref.watch(regionalFormatProvider);
    return PinEntryLayout(
      top: top,
      headingRoom: headingRoom,
      pad: PinPad(
        onDigit: busy || isWaiting ? null : _add,
        onDelete: busy || entered == 0 ? null : _delete,
        corner: corner,
        formatDigit: format.number,
      ),
      children: [
        if (isWaiting)
          ..._waitingParts(context, format)
        else ...[
          _Heading(heading),
          PinDots(entered: entered, atLeast: 0),
        ],
        if (error case final text?)
          PinNote(text, isError: true)
        else if (!isWaiting && detail != null)
          PinNote(detail),
        if (note != null) PinNote(note, isNews: true),
      ],
    );
  }

  List<Widget> _waitingParts(BuildContext context, RegionalFormat format) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    // Rounded up: at 0:00 a PIN can be entered.
    final seconds = (wait.inMilliseconds / 1000).ceil();
    final (minutes, rest) = (seconds ~/ 60, seconds % 60);
    return [
      Semantics(liveRegion: true, child: _Heading(l10n.pinWaitTitle)),
      Text(
        l10n.pinWaitBody,
        textAlign: TextAlign.center,
        style: RegulaText.bodySmall.copyWith(color: colors.sub),
      ),
      Text(
        '${format.number(minutes)}:'
        '${format.number(rest ~/ 10)}${format.number(rest % 10)}',
        semanticsLabel: l10n.pinWaitSpoken(minutes, rest),
        style: RegulaText.value.copyWith(
          color: colors.ink,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ];
  }
}

/// A line below the heading. News and errors are read out by themselves.
class PinNote extends StatelessWidget {
  const PinNote(
    this.text, {
    this.isError = false,
    this.isNews = false,
    this.align = TextAlign.center,
    super.key,
  });

  final String text;
  final bool isError;
  final bool isNews;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: isError || isNews,
    child: Text(
      text,
      textAlign: align,
      style: RegulaText.bodySmall.copyWith(
        color: isError ? context.colors.blood : context.colors.sub,
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: RegulaText.value.copyWith(color: context.colors.ink),
    ),
  );
}

/// The pad at the bottom, the rest above it. Closer together on a low screen,
/// and everything scrolls when it still does not fit.
class PinEntryLayout extends StatelessWidget {
  const PinEntryLayout({
    required this.top,
    required this.children,
    required this.pad,
    this.headingRoom = 0,
    super.key,
  });

  final Widget top;
  final List<Widget> children;
  final Widget pad;

  /// Room above [top] on a screen as high as the design.
  final double headingRoom;

  static const double _lowScreen = 700;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final low = constraints.maxHeight < _lowScreen;
            final bottom = low
                ? math.max(RegulaSpace.x16, inset)
                // 34 in the design, which holds the home indicator of iOS.
                : math.max(34, inset) + 26.0;
            const above = RegulaSpace.x12;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                RegulaSpace.screen,
                above,
                RegulaSpace.screen,
                bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(
                    0,
                    constraints.maxHeight - above - bottom,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        top: low ? 0 : headingRoom,
                        bottom: RegulaSpace.x16,
                      ),
                      child: Column(
                        spacing: low ? RegulaSpace.x12 : 26,
                        children: [top, ...children],
                      ),
                    ),
                    pad,
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
