import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_release_manifest.dart';

void main() {
  test('finds network permissions', () {
    const manifest = '''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission-sdk-23
        android:maxSdkVersion="33"
        android:name='android.permission.ACCESS_NETWORK_STATE' />
    <uses-permission android:name="android.permission.USE_BIOMETRIC" />
</manifest>
''';
    expect(findBannedPermissions(manifest), {
      'android.permission.INTERNET',
      'android.permission.ACCESS_NETWORK_STATE',
    });
  });

  test('finds location and advertising id permissions', () {
    const names = {
      'android.permission.ACCESS_FINE_LOCATION',
      'android.permission.ACCESS_COARSE_LOCATION',
      'android.permission.ACCESS_BACKGROUND_LOCATION',
      'com.google.android.gms.permission.AD_ID',
    };
    final manifest = [
      '<manifest>',
      for (final name in names) '<uses-permission android:name="$name"/>',
      '</manifest>',
    ].join('\n');
    expect(findBannedPermissions(manifest), names);
  });

  test('allows what the reminder needs, and no more', () {
    String manifest(Iterable<String> names) => [
      for (final name in names)
        '<uses-permission android:name="android.permission.$name"/>',
    ].join();
    expect(
      findBannedPermissions(
        manifest(['POST_NOTIFICATIONS', 'RECEIVE_BOOT_COMPLETED']),
      ),
      isEmpty,
    );
    expect(
      findBannedPermissions(
        manifest([
          ...['SCHEDULE_EXACT_ALARM', 'USE_EXACT_ALARM', 'VIBRATE'],
          ...['WAKE_LOCK', 'FOREGROUND_SERVICE'],
        ]),
      ),
      hasLength(5),
    );
  });

  test('ignores comments and other elements', () {
    const manifest = '''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <!-- <uses-permission android:name="android.permission.INTERNET" /> -->
    <permission android:name="android.permission.INTERNET" />
</manifest>
''';
    expect(findBannedPermissions(manifest), isEmpty);
  });
}
