import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/outside.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// The plan of this device, the same in every diary. The only part of the
/// settings that knows about the entitlement.
class PlanSection extends ConsumerStatefulWidget {
  const PlanSection({required this.onPlans, super.key});

  final VoidCallback onPlans;

  @override
  ConsumerState<PlanSection> createState() => _PlanSectionState();
}

class _PlanSectionState extends ConsumerState<PlanSection> {
  /// Null until the phone has answered.
  bool? _canManage;
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_ask());
  }

  Future<void> _ask() async {
    var can = false;
    try {
      can = await ref.read(outsideAppsProvider).canManageSubscription();
    } on Exception {
      // The row stays off.
    }
    if (mounted) setState(() => _canManage = can);
  }

  Future<void> _manage() async {
    if (_busy) return;
    _busy = true;
    setState(() => _failed = false);
    var opened = false;
    try {
      opened = await ref.read(outsideAppsProvider).manageSubscription();
    } on Exception {
      // The user is told below.
    }
    _busy = false;
    if (mounted) setState(() => _failed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final plan = ref.watch(entitlementProvider);
    final (title, detail) = switch (plan) {
      Entitlement.free => (l10n.settingsPlanFree, l10n.settingsPlanFreeDetail),
      Entitlement.plus => (l10n.settingsPlanPlus, l10n.settingsPlanPlusDetail),
      Entitlement.pro => (l10n.settingsPlanPro, l10n.settingsPlanProDetail),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RegulaSpace.x8,
      children: [
        _PlanCard(title: title, detail: detail, onTap: widget.onPlans),
        if (plan != Entitlement.free)
          RegulaListGroup(
            children: [
              RegulaListRow(
                title: l10n.settingsManagePlan,
                subtitle: _canManage == false
                    ? l10n.settingsManagePlanClosed
                    : null,
                trailing: _canManage ?? false
                    ? const RegulaIcon.chevron()
                    : null,
                onTap: _canManage ?? false ? _manage : null,
              ),
            ],
          ),
        if (_failed) SettingsNote.news(l10n.settingsManagePlanFailed),
      ],
    );
  }
}

/// The dark card of `Settings.png`.
class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: colors.btn,
          borderRadius: BorderRadius.circular(RegulaRadius.card),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 76),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: RegulaSpace.card,
                  vertical: 14,
                ),
                child: Row(
                  spacing: 14,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          Text(
                            title,
                            style: RegulaText.button.copyWith(
                              color: colors.onBtn,
                            ),
                          ),
                          Text(
                            detail,
                            style: RegulaText.note.copyWith(
                              color: colors.onBtn,
                            ),
                          ),
                        ],
                      ),
                    ),
                    RegulaIcon(
                      RegulaGlyph.forward,
                      semanticLabel: null,
                      size: 18,
                      color: colors.onBtn,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
