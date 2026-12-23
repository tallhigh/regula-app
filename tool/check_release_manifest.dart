/// Android release birleşmiş manifestinde ağ, konum, reklam kimliği ve tam
/// zamanlı alarm izni arar. Başka uygulamalara açık parçaları da listeler.
///
/// Play Billing `play-services-location` kütüphanesini de getirir. Konum
/// izinleri bu yüzden denetlenir.
///
///     flutter build apk --release
///     dart tool/check_release_manifest.dart [manifest.xml ...]
///
/// Yol verilmezse `build/app/intermediates` altındaki release manifestleri
/// taranır. Çıkış kodu: 0 temiz, 1 yasak izin ya da açık parça, 2 manifest bulunamadı.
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
  'android.permission.USE_FULL_SCREEN_INTENT',
};

/// Android her servis türü için ayrı bir izin tanımlar.
const _bannedPrefix = 'android.permission.FOREGROUND_SERVICE';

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
      if (bannedPermissions.contains(match[1]) ||
          match[1]!.startsWith(_bannedPrefix))
        match[1]!,
  };
}

/// Açık olmasına izin verilen tek kütüphane parçası ve onu koruyan izin. Bu izin
/// yalnızca sisteme ve `adb` kabuğuna verilir, başka uygulama alamaz.
const _profileReceiver = 'androidx.profileinstaller.ProfileInstallReceiver';
const _profilePermission = 'android.permission.DUMP';

/// Başka uygulamaların çalıştırabildiği parçalar. Yalnızca başlatıcı ekran açık
/// olabilir. `android:exported` yazmayan ama niyet süzgeci olan da açık sayılır.
Set<String> findExportedComponents(String manifest) {
  final xml = manifest.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
  final component = RegExp(
    r'<(activity|activity-alias|service|receiver|provider)\b((?:"[^"]*"|'
    "'[^']*'"
    r'|[^>"'
    "'"
    r'])*?)(?:/>|>(.*?)</\1>)',
    dotAll: true,
  );
  String? attribute(String text, String name) =>
      RegExp('android:$name\\s*=\\s*["\']([^"\']*)["\']').firstMatch(text)?[1];
  return {
    for (final match in component.allMatches(xml))
      if (attribute(match[2]!, 'exported') case final exported
          when exported == null
              ? match[3]?.contains('<intent-filter') ?? false
              : exported != 'false')
        if (!(match[1] == 'activity' &&
                match[3] != null &&
                match[3]!.contains('android.intent.category.LAUNCHER')) &&
            !(attribute(match[2]!, 'name') == _profileReceiver &&
                attribute(match[2]!, 'permission') == _profilePermission))
          attribute(match[2]!, 'name') ?? match[1]!,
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
    final banned = {
      ...findBannedPermissions(content),
      for (final name in findExportedComponents(content)) 'açık parça $name',
    };
    if (banned.isEmpty) {
      stdout.writeln('Yasak izin ve açık parça yok: ${file.path}');
    } else {
      stderr.writeln('${file.path}: ${banned.join(', ')}');
      exitCode = 1;
    }
  }
}
