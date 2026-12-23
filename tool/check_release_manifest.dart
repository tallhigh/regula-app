/// Android release birleşmiş manifestinde ağ, konum, reklam kimliği ve tam
/// zamanlı alarm izni arar.
///
/// Play Billing `play-services-location` kütüphanesini de getirir. Konum
/// izinleri bu yüzden denetlenir.
///
///     flutter build apk --release
///     dart tool/check_release_manifest.dart [manifest.xml ...]
///
/// Yol verilmezse `build/app/intermediates` altındaki release manifestleri
/// taranır. Çıkış kodu: 0 temiz, 1 yasak izin, 2 manifest bulunamadı.
library;

import 'dart:io';

const bannedPermissions = <String>{
  'android.permission.INTERNET',
  'android.permission.ACCESS_NETWORK_STATE',
  'android.permission.ACCESS_FINE_LOCATION',
  'android.permission.ACCESS_COARSE_LOCATION',
  'android.permission.ACCESS_BACKGROUND_LOCATION',
  'com.google.android.gms.permission.AD_ID',
  // Hatırlatma yaklaşık alarmla çalışır, bunlara gerek yoktur.
  'android.permission.SCHEDULE_EXACT_ALARM',
  'android.permission.USE_EXACT_ALARM',
  'android.permission.VIBRATE',
  'android.permission.WAKE_LOCK',
  'android.permission.FOREGROUND_SERVICE',
};

const _intermediates = 'build/app/intermediates';
const _manifestDirs = [
  'merged_manifest',
  'merged_manifests',
  'packaged_manifests',
];

/// [manifest] içinde istenen yasak izinler.
Set<String> findBannedPermissions(String manifest) {
  final xml = manifest.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
  final permission = RegExp(
    r'<uses-permission[\w\-]*\s[^>]*?android:name\s*=\s*'
    '["\']([^"\']+)["\']',
  );
  return {
    for (final match in permission.allMatches(xml))
      if (bannedPermissions.contains(match[1])) match[1]!,
  };
}

List<File> _releaseManifests() => [
  for (final dir in _manifestDirs)
    if (Directory('$_intermediates/$dir/release').existsSync())
      ...Directory('$_intermediates/$dir/release')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.uri.pathSegments.last == 'AndroidManifest.xml'),
];

void main(List<String> args) {
  final files = args.isEmpty
      ? _releaseManifests()
      : args.map(File.new).toList();
  if (files.isEmpty || files.any((f) => !f.existsSync())) {
    stderr.writeln(
      'HATA: release birleşmiş manifest bulunamadı. '
      'Önce `flutter build apk --release` çalıştırın.',
    );
    exitCode = 2;
    return;
  }

  for (final file in files) {
    final content = file.readAsStringSync();
    if (!content.contains('<manifest')) {
      stderr.writeln('HATA: ${file.path} bir manifest değil.');
      exitCode = 2;
      return;
    }
    final banned = findBannedPermissions(content);
    if (banned.isEmpty) {
      stdout.writeln('Yasak izin yok: ${file.path}');
    } else {
      stderr.writeln('${file.path}: ${banned.join(', ')}');
      exitCode = 1;
    }
  }
}
