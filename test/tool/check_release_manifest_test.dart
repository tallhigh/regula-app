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
          ...['WAKE_LOCK', 'FOREGROUND_SERVICE', 'USE_FULL_SCREEN_INTENT'],
          'FOREGROUND_SERVICE_DATA_SYNC',
        ]),
      ),
      hasLength(7),
    );
  });

  test('finds components that are open to other apps', () {
    const profile = 'androidx.profileinstaller.ProfileInstallReceiver';
    const launcher = '''
      <intent-filter>
        <category android:name="android.intent.category.LAUNCHER" />
      </intent-filter>''';
    expect(
      findExportedComponents('''
<activity android:name="a.Main" android:exported="true">$launcher</activity>
<receiver android:name="a.Closed" android:exported="false">
  <intent-filter><action android:name="x"/></intent-filter></receiver>
<service android:name="a.Quiet" />
<!-- <service android:name="a.Comment" android:exported="true" /> -->
<activity android:name="a.Next" android:exported="false" />
<receiver android:name="$profile" android:exported="true"
    android:permission="android.permission.DUMP" />
'''),
      isEmpty,
    );
    // Without its permission it is open like any other.
    expect(
      findExportedComponents(
        '<receiver android:name="$profile" android:exported="true"/>',
      ),
      {profile},
    );
    expect(
      findExportedComponents('''
<receiver android:name="a.Receiver" android:exported="true" />
<service
    android:exported='true'
    android:name="a.Service"><meta-data android:name="x"/></service>
<provider android:name="a.Provider" android:label="a > b" android:exported="true"/>
<activity android:name="a.Other" android:exported="true"/>
<activity-alias android:name="a.Alias" android:exported="true">$launcher</activity-alias>
<receiver android:name="a.Unsaid"><intent-filter/></receiver>
<service android:name="a.Resource" android:exported="@bool/open"/>
'''),
      {
        ...{'a.Receiver', 'a.Service', 'a.Provider', 'a.Other', 'a.Alias'},
        ...{'a.Unsaid', 'a.Resource'},
      },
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
