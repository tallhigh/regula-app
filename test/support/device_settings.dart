import 'package:regula/services/device_settings.dart';

/// The settings of one phone, in memory. They outlive the app process.
class MemoryDeviceSettings implements DeviceSettings {
  MemoryDeviceSettings([Map<DeviceSetting, String> values = const {}])
    : values = {...values};

  final Map<DeviceSetting, String> values;

  /// Writes fail while set.
  bool broken = false;

  @override
  String? read(DeviceSetting setting) => values[setting];

  @override
  Future<void> write(DeviceSetting setting, String? value) async {
    if (broken) throw Exception();
    if (value == null) {
      values.remove(setting);
    } else {
      values[setting] = value;
    }
  }
}
