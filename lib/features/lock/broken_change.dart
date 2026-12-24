import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the lock took the screen away before a PIN was stored. The lock
/// screen says so, because nobody else could.
///
/// Only that, neither which PIN nor which diary, and only in memory.
class BrokenChange extends Notifier<bool> {
  @override
  bool build() => false;

  void happened() => state = true;
  void told() => state = false;
}

final brokenChangeProvider = NotifierProvider<BrokenChange, bool>(
  BrokenChange.new,
);
