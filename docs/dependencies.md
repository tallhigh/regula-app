# Bağımlılıklar

Eklenen her paket buraya nedeniyle yazılır. Reklam, atıf, analitik, uzaktan hata izleme ve abonelik aracısı SDK'ları eklenmez. `google_fonts` da eklenmez, çünkü yazı tipini çalışma anında indirir.

Yasak adların tek listesi `tool/banned_packages.dart` dosyasıdır. Denetimler `docs/ci.md` dosyasında anlatılır.

"Ağa çıkar mı" sütunu, kilitli sürümün `lib` klasöründe `dart:io`, `HttpClient`, `Socket` ve `package:http` aranarak dolduruldu.

## Uygulama

| Paket | Neden | Ağa çıkar mı |
| --- | --- | --- |
| `flutter_riverpod` | Durum yönetimi ve bağımlılık verme. | Hayır |
| `go_router` | Ekranlar arası gezinme. | Hayır |

## Yalnızca geliştirme

| Paket | Neden | Ağa çıkar mı |
| --- | --- | --- |
| `flutter_test` | Birim ve widget testleri. Flutter SDK ile gelir. | Hayır |
| `flutter_lints` | `analysis_options.yaml` için temel kural kümesi. | Hayır |

## Dolaylı gelenler

`flutter_riverpod` ve `go_router`, Flutter 3.50 ile SDK'dan ayrılan `material_ui` ve `cupertino_ui` paketlerini kendileri getirir. Uygulama kodu bunları doğrudan kullanmaz. Kullanacak görev paketi `pubspec.yaml` dosyasına ve bu listeye ekler. Tam liste `pubspec.lock` dosyasındadır.

## Platform sürümleri

| Ayar | Değer | Not |
| --- | --- | --- |
| Flutter | 3.50.4 | `.fvmrc` |
| Android `targetSdk` | 36 | |
| Android `compileSdk` | 37 | Flutter varsayılanı 36. Kurulu platform 37 olduğu için sabitlendi. Çalışma davranışını `targetSdk` belirler. |
| iOS alt sürümü | 16.0 | Daha yükseğini isteyen paket yok. |
