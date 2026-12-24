import 'package:flutter/foundation.dart';
import 'package:regula/features/settings/app_version.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// The text of a problem report, from nothing but its arguments.
///
/// It has no way to a diary, the lock or the plan, and none may be added. So it
/// is the same in every diary. [trace] comes from `ErrorTrace`, which keeps no
/// message of an error.
String problemReport(
  AppLocalizations l10n, {
  required TargetPlatform platform,
  required String? model,
  required List<String> trace,
}) => [
  l10n.reportVersion(appVersion),
  l10n.reportBuild(appBuild),
  l10n.reportPlatform(switch (platform) {
    TargetPlatform.iOS => 'iOS',
    TargetPlatform.android => 'Android',
    _ => platform.name,
  }),
  model == null ? l10n.reportModelUnknown : l10n.reportModel(model),
  if (trace.isEmpty) l10n.reportTraceNone else ...[l10n.reportTrace, ...trace],
].join('\n');
