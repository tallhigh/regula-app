import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/features/onboarding/welcome_page.dart';
import 'package:regula/features/onboarding/welcome_steps.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/ruler/cycle_ruler.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// `design/png/Onboarding-1.png`.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends WelcomeStepState<WelcomeScreen> {
  @override
  Future<void> read() async {}

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    return WelcomeLayout(
      actions: [
        if (saveFailed)
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.saveFailed,
              style: RegulaText.bodySmall.copyWith(color: colors.blood),
            ),
          ),
        RegulaButton.primary(
          label: l10n.welcomeStart,
          onPressed: () => goOn(OnboardingProgress.topics, () async => true),
        ),
        RegulaButton.lowText(
          label: l10n.screenRestore,
          onPressed: () => unawaited(
            once(() => context.push<void>(AppRoute.welcomeRestore.path)),
          ),
        ),
      ],
      children: [
        const _SampleCycles(),
        Semantics(
          header: true,
          child: _Balanced(
            l10n.welcomeHeading,
            style: Theme.of(context).textTheme.headlineLarge!,
          ),
        ),
        Text(
          l10n.welcomeBody,
          style: RegulaText.bodyLarge.copyWith(color: colors.sub),
        ),
        MergeSemantics(
          child: Row(
            spacing: RegulaSpace.x12,
            children: [
              const RegulaIcon(RegulaGlyph.lock, semanticLabel: null),
              Expanded(
                child: Text(
                  l10n.welcomePrivacy,
                  style: RegulaText.bodySmall.copyWith(
                    fontWeight: FontWeight.w500,
                    color: colors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Four cycles of different lengths that run off the screen.
class _SampleCycles extends StatelessWidget {
  const _SampleCycles();

  static const _spotting = RulerBleeding.spotting;
  static const _light = RulerBleeding.light;
  static const _medium = RulerBleeding.medium;
  static const _heavy = RulerBleeding.heavy;

  static const _cycles = [
    (-30.0, 47, [_spotting, _medium, _heavy, _medium, _light]),
    (-8.0, 29, [_medium, _heavy, _medium, _spotting]),
    (-46.0, 41, [_light, _heavy, _heavy, _medium, _light, _spotting]),
    (14.0, 34, [_light, _medium, _medium, _spotting]),
  ];

  static const double _height = 68;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: AppLocalizations.of(context).welcomeDrawing,
    child: ExcludeSemantics(
      child: SizedBox(
        height: 336,
        child: Stack(
          // Reaches over the edges of the screen. The page clips it.
          clipBehavior: Clip.none,
          children: [
            for (final (i, (start, days, bleeding)) in _cycles.indexed)
              PositionedDirectional(
                top: i * (_height + RegulaSpace.x20),
                start: start - RegulaSpace.screen,
                width: 470,
                height: _height,
                child: CycleRuler(
                  data: CycleRulerData(dayCount: days, bleeding: bleeding),
                  height: _height,
                  scaleDays: 50,
                  showDayNumbers: false,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Text whose lines are about equally long, like `text-wrap: balance`: as
/// narrow as it gets without another line.
class _Balanced extends StatelessWidget {
  const _Balanced(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout(maxWidth: constraints.maxWidth);
      final height = painter.height;
      // The longest word has to fit.
      var low = math.min(painter.minIntrinsicWidth, constraints.maxWidth);
      var high = constraints.maxWidth;
      while (high - low > 1) {
        final middle = (low + high) / 2;
        painter.layout(maxWidth: middle);
        if (painter.height > height || painter.width > middle) {
          low = middle;
        } else {
          high = middle;
        }
      }
      painter.dispose();
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox(
          width: high.ceilToDouble(),
          child: Text(text, style: style),
        ),
      );
    },
  );
}
