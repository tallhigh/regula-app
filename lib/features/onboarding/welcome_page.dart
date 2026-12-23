import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/features/onboarding/welcome_steps.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/step_progress.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Content at the top and buttons at the bottom. Everything scrolls together
/// when it does not fit, so large text never hides a button.
class WelcomeLayout extends StatelessWidget {
  const WelcomeLayout({
    required this.children,
    required this.actions,
    this.gap = RegulaSpace.x16,
    super.key,
  });

  final List<Widget> children;
  final List<Widget> actions;
  final double gap;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            RegulaSpace.screen,
            RegulaSpace.x12,
            RegulaSpace.screen,
            _bottom(context),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(
                0,
                constraints.maxHeight - RegulaSpace.x12 - _bottom(context),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: gap,
                  children: children,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: RegulaSpace.x12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: RegulaSpace.x8,
                    children: actions,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// 34 in the design, which holds the home indicator of iOS.
  static double _bottom(BuildContext context) =>
      math.max(34, MediaQuery.viewPaddingOf(context).bottom);
}

/// Steps 2 to 4: back button, progress and heading above the content.
class WelcomePage extends ConsumerStatefulWidget {
  const WelcomePage({
    required this.step,
    required this.heading,
    required this.children,
    required this.actions,
    this.gap = RegulaSpace.x16,
    this.onBack,
    this.canGoBack = true,
    this.error,
    super.key,
  });

  final OnboardingProgress step;
  final String heading;
  final List<Widget> children;
  final List<Widget> actions;
  final double gap;

  /// Goes back inside the step. Null leaves the step.
  final VoidCallback? onBack;

  final bool canGoBack;

  /// Shown above the buttons.
  final String? error;

  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  /// Whether the step before lies below this one. It does not when the app
  /// started here: the path then only has the first screen below.
  late final bool _pushed =
      GoRouter.maybeOf(context)
              ?.routerDelegate
              .currentConfiguration
              .matches
              .lastOrNull
          is ImperativeRouteMatch;

  OnboardingProgress get _before =>
      OnboardingProgress.values[widget.step.index - 1];

  void _saveBefore() =>
      unawaited(ref.read(onboardingProvider.notifier).moveTo(_before));

  void _goBack() {
    if (!widget.canGoBack) return;
    if (widget.onBack case final onBack?) return onBack();
    _saveBefore();
    context.go(welcomeRouteOf(_before).path);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final below = _pushed || _before == OnboardingProgress.intro;
    final error = widget.error;
    final total = OnboardingProgress.lock.index;
    return PopScope(
      canPop: below && widget.canGoBack && widget.onBack == null,
      onPopInvokedWithResult: (didPop, _) => didPop ? _saveBefore() : _goBack(),
      child: WelcomeLayout(
        gap: widget.gap,
        actions: [
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: RegulaText.bodySmall.copyWith(
                  color: context.colors.blood,
                ),
              ),
            ),
          ...widget.actions,
        ],
        children: [
          Row(
            spacing: RegulaSpace.x16,
            children: [
              RegulaIconButton(
                glyph: RegulaGlyph.back,
                semanticLabel: l10n.back,
                onPressed: widget.canGoBack
                    ? () => Navigator.maybePop(context)
                    : null,
              ),
              Expanded(
                child: StepProgress(
                  // The first screen has no bar.
                  total: total - OnboardingProgress.intro.index,
                  done: widget.step.index - OnboardingProgress.intro.index,
                  semanticLabel: l10n.welcomeStep(
                    widget.step.index - OnboardingProgress.intro.index + 1,
                    total - OnboardingProgress.intro.index + 1,
                  ),
                ),
              ),
              SizedBox.square(dimension: RegulaSpace.touchTarget),
            ],
          ),
          Semantics(
            header: true,
            child: Text(
              widget.heading,
              style: Theme.of(context).textTheme.displaySmall,
            ),
          ),
          ...widget.children,
        ],
      ),
    );
  }
}

/// In place of the content when the diary could not be read.
class WelcomeLoadError extends StatelessWidget {
  const WelcomeLoadError({required this.onTryAgain, super.key});

  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RegulaSpace.x16,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.loadFailed,
            style: RegulaText.bodyLarge.copyWith(color: context.colors.ink),
          ),
        ),
        RegulaButton.secondary(label: l10n.tryAgain, onPressed: onTryAgain),
      ],
    );
  }
}
