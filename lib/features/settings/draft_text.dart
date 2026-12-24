import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/features/settings/settings_page.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/notice_card.dart';

/// Whether this is the build that users get. The only place that asks.
final isReleaseProvider = Provider<bool>((ref) => kReleaseMode);

/// Whether texts without an approval are shown. Never in a release, rule 11 of
/// CLAUDE.md.
final showDraftsProvider = Provider<bool>(
  (ref) => !ref.watch(isReleaseProvider),
);

/// Holds the place of a text that a physician or a lawyer has not approved yet.
class DraftText extends ConsumerWidget {
  const DraftText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ref.watch(showDraftsProvider)
        ? NoticeCard(title: l10n.draftTitle, body: text)
        : SettingsNote(l10n.textNotReady);
  }
}
