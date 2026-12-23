import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the introduction is done. Until then no other screen can be opened.
///
/// This is the single connection point for storage, which RG-15 adds. It must
/// be kept once for the whole device and never in a diary: an introduction
/// right after a PIN would give the second diary away. Until it is stored the
/// answer is true, because the placeholder steps have no way to finish.
///
/// "Delete all data" does not reset it. The app then shows an empty Today.
final onboardingDoneProvider = Provider<bool>((ref) => true);
