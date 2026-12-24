import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/services/device_settings.dart';

/// The chosen first day of the week, [DateTime.monday] to [DateTime.sunday].
/// Null to follow the region. Every calendar gets it with
/// `regionalFormatProvider`.
final weekStartProvider = NotifierProvider<WeekStartNotifier, int?>(
  WeekStartNotifier.new,
);

class WeekStartNotifier extends Notifier<int?> {
  /// The days a week starts with somewhere. The region can also give Friday.
  static const choices = {
    DateTime.monday: 'monday',
    DateTime.saturday: 'saturday',
    DateTime.sunday: 'sunday',
  };

  @override
  int? build() {
    final stored = ref
        .watch(deviceSettingsProvider)
        .read(DeviceSetting.weekStart);
    return choices.entries
        .where((choice) => choice.value == stored)
        .firstOrNull
        ?.key;
  }

  /// False if the choice could not be stored. The old one then stays.
  Future<bool> select(int? day) async {
    try {
      await ref
          .read(deviceSettingsProvider)
          .write(DeviceSetting.weekStart, choices[day]);
    } on Exception {
      return false;
    }
    if (ref.mounted) state = day;
    return true;
  }
}
