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
    expect(findBannedPermissions(manifest), bannedPermissions);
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
