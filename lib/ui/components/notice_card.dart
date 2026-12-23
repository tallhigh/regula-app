import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Something to know before going on. Read as one item.
class NoticeCard extends StatelessWidget {
  const NoticeCard({required this.title, required this.body, super.key});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.ochreSoft,
          borderRadius: BorderRadius.circular(RegulaRadius.card),
        ),
        child: Padding(
          padding: const EdgeInsets.all(RegulaSpace.card),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: RegulaSpace.x8,
            children: [
              Row(
                spacing: RegulaSpace.x12,
                children: [
                  RegulaIcon(
                    RegulaGlyph.warning,
                    semanticLabel: AppLocalizations.of(context).notice,
                    color: colors.ochre,
                  ),
                  Expanded(
                    child: Text(
                      title,
                      style: RegulaText.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                body,
                style: RegulaText.bodySmall.copyWith(color: colors.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
