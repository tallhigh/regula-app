import 'package:flutter_riverpod/flutter_riverpod.dart';

final freshScreensProvider = NotifierProvider<FreshScreens, int>(
  FreshScreens.new,
);

/// Throws every open screen away and starts at the first one.
///
/// After a restore each row has a new id, and every tab still shows what it read
/// before. The router watches this, so nothing old is left to forget.
class FreshScreens extends Notifier<int> {
  @override
  int build() => 0;

  void start() => state++;
}
