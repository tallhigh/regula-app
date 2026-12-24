import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/services/file_exchange.dart';
import 'package:regula/services/session/session.dart';

/// Closes an open share menu or file picker together with the diary it belongs
/// to. Called once, in `start.dart`.
///
/// Looks at the diary that was open and not at the lock: whatever comes next,
/// the other diary too, gets nothing of it.
void closeFilesWithDiary(ProviderContainer container) =>
    container.listen(sessionProvider, (before, _) {
      if (before is SessionOpen) container.read(fileExchangeProvider).close();
    });
