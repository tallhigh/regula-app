import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Says what just happened, with one action. The screen decides how long.
///
/// Screens keep it below themselves and do not use the `ScaffoldMessenger` of
/// the app: that one lies above the lock and would still show it there.
class RegulaMessageBar extends StatelessWidget {
  const RegulaMessageBar({
    required this.message,
    required this.actionLabel,
    required this.onAction,
    super.key,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RegulaRadius.button),
        side: BorderSide(color: colors.tick, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: RegulaSpace.x16,
          vertical: RegulaSpace.x4,
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: RegulaSpace.x12,
          children: [
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                message,
                style: RegulaText.bodySmall.copyWith(color: colors.ink),
              ),
            ),
            RegulaButton.link(label: actionLabel, onPressed: onAction),
          ],
        ),
      ),
    );
  }
}
