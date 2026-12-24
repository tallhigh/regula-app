# Bağımlılıklar

Eklenen her paket buraya nedeniyle yazılır. Reklam, atıf, analitik, uzaktan hata izleme ve abonelik aracısı SDK'ları eklenmez. `google_fonts` da eklenmez, çünkü yazı tipini çalışma anında indirir.

Yasak adların tek listesi `tool/banned_packages.dart` dosyasıdır. Denetimler `docs/ci.md` dosyasında anlatılır.

"Ağa çıkar mı" sütunu, kilitli sürümün `lib` klasöründe `dart:io`, `HttpClient`, `Socket` ve `package:http` aranarak dolduruldu.

## Uygulama

| Paket | Neden | Ağa çıkar mı |
| --- | --- | --- |
| `flutter_localizations` | Flutter widget'larının çevirileri, tarih adları ve sağdan sola düzen. Flutter SDK ile gelir. | Hayır |
| `flutter_riverpod` | Durum yönetimi ve bağımlılık verme. | Hayır |
| `go_router` | Ekranlar arası gezinme. | Hayır |
| `intl` | Tarih, sayı ve çoğul biçimleri. `gen_l10n` çıktısı kullanır. | Hayır |
| `material_ui` | `ThemeData` ve `ThemeExtension` ile açık ve karanlık tema. Flutter ekibinin paketi, Flutter 3.50 ile SDK'dan ayrıldı. | Hayır |
| `sodium` | Anahtar kasası: Argon2id, HKDF-SHA256, XChaCha20-Poly1305 ve güvenli rastgele bayt (libsodium). Yedek dosyası da aynı işlevleri ve bozulma denetimi için BLAKE2b'yi kullanır (`docs/backup-format.md`). | Uygulamada hayır. `InternetAddress` kullanmadığımız IP şifreleme işlevinin türüdür. `HttpClient` yalnızca `lib/src/js/update_web/js_library_loader.dart` içinde geçer. Bu, web için elle çalıştırılan güncelleme aracıdır (`bin/update_web.dart` çağırır), uygulama kodu onu içe aktarmaz. |
| `drift` | Tablolar, sorgular ve şema geçişi. | Hayır. `Socket` yalnızca bir belge yorumunda geçer. |
| `in_app_purchase` | Abonelik: StoreKit 2 ve Google Play Billing. Flutter ekibinin paketi. | Hayır. Satın almayı mağaza uygulaması yapar, aşağıya bak. |
| `in_app_purchase_android` | Play'de etkin abonelik listesi ve Plus'tan Pro'ya geçerken eski aboneliğin yerine geçme. Ortak arayüzde yoktur. `in_app_purchase` zaten getirir. | Hayır |
| `in_app_purchase_storekit` | StoreKit 2'de etkin abonelik listesi ve geri yükleme eşitlemesi. Ortak arayüzde yoktur. `in_app_purchase` zaten getirir. | Hayır |
| `sqlite3` | Şifreli SQLite (SQLite3 Multiple Ciphers). | Çalışırken hayır. Derlerken evet, aşağıya bak. |

## Yalnızca geliştirme

| Paket | Neden | Ağa çıkar mı |
| --- | --- | --- |
| `flutter_test` | Birim ve widget testleri. Flutter SDK ile gelir. | Hayır |
| `flutter_lints` | `analysis_options.yaml` için temel kural kümesi. | Hayır |
| `integration_test` | Anahtar kasasını gerçek Keychain ve Keystore ile, şifreli veritabanını simülatör ve cihazda dener. Flutter SDK ile gelir. | Hayır |
| `drift_dev` | Drift kodunu, şema dökümünü ve geçiş testi yardımcılarını üretir. | Hayır |
| `build_runner` | `drift_dev` üreticisini çalıştırır. | Yalnızca geliştirme makinesinde yerel sunucu açabilir |

## `in_app_purchase` ile gelenler

- Beş paketin (`in_app_purchase`, iki mağaza paketi, `in_app_purchase_platform_interface`, `plugin_platform_interface`) `lib` klasöründe ve yerel kodunda ağ API'si aranıp bulunmadı.
- iOS tarafı başka kütüphane getirmez.
- Android tarafı Play Billing 9.1.0 getirir. Onunla gelen Google parçaları aşağıdadır. Uygulama kodu hiçbirini kullanmaz.
- `INTERNET` ve `ACCESS_NETWORK_STATE` izinlerini `datatransport` ister. İkisi de manifestte çıkarılır, kütüphane ağa çıkamaz.
- `datatransport` ile `com.google.firebase:firebase-encoders`, `firebase-encoders-json` ve `firebase-encoders-proto` gelir. Yalnızca veri kodlarlar. `tool/banned_packages.dart` bu üçüne tam adıyla izin verir, `com.google.firebase` grubunun kalanı yasaktır.

| Parça | Ne | Tutan önlem |
| --- | --- | --- |
| `datatransport:transport-api`, `transport-runtime`, `transport-backend-cct` | Google'ın günlük kütüphanesi | `INTERNET` ve `ACCESS_NETWORK_STATE` manifestte çıkarılır, `check_release_manifest.dart` denetler |
| `play-services-base`, `play-services-basement`, `play-services-tasks` | Play hizmetlerinin ortak parçaları | Aynı izinler, ayrıca reklam kimliği izni (`AD_ID`) denetlenir |
| `play-services-location`, `play-services-places-placereport` | Konum. Billing'in paket tanımı ister. | Uygulamada konum izni yoktur, `check_release_manifest.dart` üç konum iznini denetler |

## Bildirim için paket yok

`flutter_local_notifications` 23.2.0 dolaylı olarak `http` (`timezone` üzerinden) ve `dbus` getirir. `timezone` da bu yüzden eklenmedi. Yerine `LocalNotifications.swift` ve `LocalNotifications.kt` sistem API'lerini doğrudan kullanır.

## `sodium` derleme kancası

- Ne derlenir: paketin içindeki `3rdparty/libsodium-1.0.22-stable.tar.gz` kaynağı, hedef platform için makinede derlenir. Hazır ikili yoktur.
- İndirme: derleme kancası indirme yapmaz. Kaynak, paketle birlikte pub.dev'den gelir.
- Doğrulama: derleme kancası arşivin imzasına ya da özetine bakmaz. Sürümü ve içeriği `pubspec.lock` içindeki SHA-256 özeti sabitler, CI `pub get --enforce-lockfile` kullanır.
- Elle denetim: 4.1.5+3 içindeki arşivin minisign imzası libsodium'un yayımlanan anahtarıyla elle doğrulandı. Paket sürümü yükselince yeniden bakılır.
- Gereken araçlar: `make`, macOS'ta Xcode, Android için NDK. İlk derleme yaklaşık 25 saniye uzar.
- Boyut: Android arm64 yayın derlemesinde 341 KB (`libsodium.so`), iOS arm64 yayın derlemesinde 517 KB (`sodium.framework`). İkisi de sıkıştırılmamış.
- Lisans: paket BSD-3-Clause, libsodium ISC.
- Keychain, Keystore ve biyometri için paket yoktur. `KeyVaultStore.swift` ve `KeyVaultStore.kt` sistem API'lerini doğrudan kullanır.

## `sqlite3` derleme kancası

`pubspec.yaml` içindeki `source: sqlite3mc` ayarı hazır derlenmiş SQLite3 Multiple Ciphers kütüphanesini seçer.

- Ne iner: hedef platform ve mimari için tek kütüphane dosyası, örneğin `libsqlite3mc.arm64.ios_sim.dylib`.
- Nereden: `https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-<sürüm>/`. Sürüm, `pubspec.lock` içindeki `sqlite3` sürümüdür.
- Doğrulama: beklenen SHA-256 özetleri paketin içindedir (`lib/src/hook/asset_hashes.dart`). Özet tutmazsa derleme durur. Paketin kendi özeti `pubspec.lock` dosyasındadır.
- Ne zaman: yalnızca derlerken ve testten önce. Dosya `.dart_tool` altında saklanır. Uygulama çalışırken indirme yapmaz.
- `sqlcipher_flutter_libs` gerekmez ve kullanılmaz.

## Dolaylı gelenler

Flutter 3.50 ile SDK'dan ayrılan `cupertino_ui` paketi dolaylı gelir. Uygulama kodu onu doğrudan kullanmaz. Kullanacak görev paketi `pubspec.yaml` dosyasına ve bu listeye ekler. Tam liste `pubspec.lock` dosyasındadır.

## Gömülü yazı tipleri

`assets/fonts` klasöründe durur, çalışma anında indirme yoktur. Kaynak: github.com/IBM/plex sürümleri. Lisans: SIL OFL 1.1, `assets/fonts/OFL.txt`. Ağırlıklar 400, 500 ve 600. Çince, Japonca ve Korece sistem yazı tipini kullanır.

| Aile | Sürüm |
| --- | --- |
| IBM Plex Sans | `@ibm/plex-sans@1.3.6` |
| IBM Plex Sans Arabic, Hebrew, Thai, Devanagari | `1.1.0` |

## Platform sürümleri

| Ayar | Değer | Not |
| --- | --- | --- |
| Flutter | 3.50.4 | `.fvmrc` |
| Android `targetSdk` | 36 | |
| Android `compileSdk` | 37 | Flutter varsayılanı 36. Kurulu platform 37 olduğu için sabitlendi. Çalışma davranışını `targetSdk` belirler. |
| iOS alt sürümü | 16.0 | Daha yükseğini isteyen paket yok. |
