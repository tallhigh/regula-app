import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/features/lock/lock_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/question_sheet.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// While the app starts, erases or has failed to start. `sessionProvider` tells
/// which. Nothing here asks for a PIN.
///
/// Empty but for a diary that is lost or damaged, see `docs/lock-screens.md`.
class WaitingScreen extends ConsumerStatefulWidget {
  const WaitingScreen({super.key});

  @override
  ConsumerState<WaitingScreen> createState() => _WaitingScreenState();
}

class _WaitingScreenState extends ConsumerState<WaitingScreen> {
  /// Null until the vault was looked at. Without it nothing can be offered.
  bool? _mayStartOver;

  /// Another problem can follow an attempt. The user is not left alone then.
  bool _tried = false;
  bool _busy = false;

  LockControls get _controls => ref.read(lockControlsProvider);

  @override
  void initState() {
    super.initState();
    ref.listenManual(sessionProvider, (_, session) {
      if (session case SessionFailed(problem: SessionProblem.damaged)) {
        unawaited(_look());
      }
    }, fireImmediately: true);
  }

  Future<void> _look() async {
    final sound = await canReadVault(_controls);
    if (mounted) setState(() => _mayStartOver = sound);
  }

  Future<void> _startOver() async {
    if (_busy || !await askToStartOver(context)) return;
    if (!mounted || _busy) return;
    setState(() => _busy = _tried = true);
    UnlockAttempt attempt;
    try {
      attempt = await _controls.startOver();
    } on Exception catch (problem) {
      attempt = UnlockFailed(SessionProblem.of(problem));
    }
    if (!mounted) return;
    // A PIN is set, so the lock screen has to ask for it.
    if (attempt is UnlockInterrupted) await _controls.retry();
    if (!mounted) return;
    setState(() {
      _busy = false;
      // The diary itself is replaced, so this is about the vault.
      if (attempt is UnlockFailed) _mayStartOver = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final damaged =
        session is SessionFailed && session.problem == SessionProblem.damaged;
    if (session is! SessionFailed ||
        !(_tried || damaged && _mayStartOver != null)) {
      return ColoredBox(
        color: context.colors.bg,
        child: const SizedBox.expand(),
      );
    }
    return LostDiaryPage(
      onRetry: _busy ? null : _controls.retry,
      offersStartOver: damaged && _mayStartOver!,
      onStartOver: _busy ? null : _startOver,
    );
  }
}

/// False if the vault itself is broken. Then no PIN can be checked and nothing
/// can be started over.
Future<bool> canReadVault(LockControls controls) async {
  try {
    await controls.remainingWait();
    return true;
  } on Exception {
    return false;
  }
}

/// The first of the two confirmations. The PIN is the second one.
Future<bool> askToStartOver(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  return await askQuestion<bool>(
        context,
        title: l10n.startOverQuestion,
        body: l10n.startOverQuestionBody,
        answers: const [],
        delete: (l10n.startOverConfirm, true),
      ) ??
      false;
}

/// The diary could not be opened. There is no design for it, it looks like
/// `Decoy` without a bar: there is nothing to go back to.
class LostDiaryPage extends StatelessWidget {
  const LostDiaryPage({
    required this.onRetry,
    required this.onStartOver,
    this.offersStartOver = true,
    super.key,
  });

  final VoidCallback? onRetry;
  final VoidCallback? onStartOver;

  /// Only for a diary that is lost or damaged in a vault that can be read.
  final bool offersStartOver;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottom = math.max(34.0, MediaQuery.viewPaddingOf(context).bottom);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              RegulaSpace.screen,
              RegulaSpace.x24,
              RegulaSpace.screen,
              bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(
                  0,
                  constraints.maxHeight - RegulaSpace.x24 - bottom,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: RegulaSpace.x24,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: RegulaSpace.x16,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: LockHeading(l10n.startOverTitle),
                      ),
                      if (offersStartOver)
                        Text(
                          l10n.startOverBody,
                          style: RegulaText.bodyLarge.copyWith(
                            color: context.colors.sub,
                          ),
                        ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: RegulaSpace.x8,
                    children: [
                      RegulaButton.primary(
                        label: l10n.tryAgain,
                        onPressed: onRetry,
                      ),
                      if (offersStartOver)
                        RegulaButton.deleteText(
                          label: l10n.startOver,
                          onPressed: onStartOver,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
