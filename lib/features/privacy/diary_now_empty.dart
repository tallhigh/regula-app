import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/fresh_screens.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/message_bar.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

/// Whether the open diary has just been emptied and the user has not closed the
/// message about it. Belongs to one opening, like every provider of the diary.
final _nowEmptyProvider = NotifierProvider<_NowEmpty, bool>(
  _NowEmpty.new,
  dependencies: [diaryProvider],
);

class _NowEmpty extends Notifier<bool> {
  @override
  bool build() {
    ref
      ..watch(diaryProvider)
      // Restored from a backup.
      ..listen(freshScreensProvider, (_, _) => close());
    return switch (ref.read(sessionProvider)) {
      SessionOpen(:final afterErasing) => afterErasing,
      _ => false,
    };
  }

  void close() => state = false;
}

/// Says above the tabs that the diary is empty now, after "Delete all data" and
/// after starting over. A diary that opened after all says nothing.
class DiaryNowEmpty extends ConsumerWidget {
  const DiaryNowEmpty({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(_nowEmptyProvider);
    return ColoredBox(
      color: context.colors.bg,
      child: Column(
        children: [
          if (shown)
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  RegulaSpace.screen,
                  RegulaSpace.x12,
                  RegulaSpace.screen,
                  0,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: RegulaMessageBar(
                    message: AppLocalizations.of(context).diaryNowEmpty,
                    actions: const [],
                    onClose: ref.read(_nowEmptyProvider.notifier).close,
                  ),
                ),
              ),
            ),
          Expanded(
            key: const ValueKey('tabs'),
            child: MediaQuery.removePadding(
              context: context,
              removeTop: shown,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}
