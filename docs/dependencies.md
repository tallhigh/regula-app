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

## Yalnızca geliştirme

| Paket | Neden | Ağa çıkar mı |
| --- | --- | --- |
| `flutter_test` | Birim ve widget testleri. Flutter SDK ile gelir. | Hayır |
| `flutter_lints` | `analysis_options.yaml` için temel kural kümesi. | Hayır |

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
