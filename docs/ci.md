# CI denetimleri

İş akışı `.github/workflows/ci.yml` dosyasındadır. `main` dalına gönderimde ve her PR'da çalışır. Flutter sürümü `.fvmrc` dosyasından okunur.

| İş | Yaptığı |
| --- | --- |
| `checks` (macOS 27) | Biçim, `flutter analyze`, `flutter test`, ağ kullanımı, yasak paket ve sabit metin denetimi. Son üçü test düşse de koşar. |
| `android` (Linux) | Release APK, birleşmiş manifest denetimi (izinler ve başka uygulamalara açık parçalar), Gradle bağımlılık ağacında yasak paket. |
| `ios` (macOS) | İmzasız release derlemesi, `Podfile.lock` ve `Package.resolved` içinde yasak paket. |

## Eylemler

Her eylem commit SHA ile sabitlenir.

| Eylem | Sürüm | Ne için |
| --- | --- | --- |
| `actions/checkout` | v7.0.1 | Depoyu almak. |
| `subosito/flutter-action` | v2.24.0 | Flutter kurmak. |
| `actions/setup-java` | v6.3.0 | Android derlemesi. |
| `actions/upload-artifact` | v7.0.2 | Düşen altın görüntüleri saklamak. |

## Yerelde

```bash
fvm flutter analyze && fvm flutter test
fvm dart tool/check_no_network.dart
fvm dart tool/check_hardcoded_strings.dart
fvm flutter build apk --release
fvm dart tool/check_release_manifest.dart
(cd android && ./gradlew :app:dependencies --configuration releaseRuntimeClasspath > ../build/gradle-deps.txt)
fvm dart tool/check_banned_packages.dart --gradle build/gradle-deps.txt
```

Yasak adlar `tool/banned_packages.dart` dosyasındadır.

## Denetimlerin görmediği

- `check_no_network.dart` yalnızca `lib/` kaynağını okur. Bir paketin içinden ya da Swift ve Kotlin kodundan ağa çıkılmasını yakalamaz. Android'de bunu manifest denetimi engeller, iOS'ta eşdeğer bir engel yoktur.
- Yasak paket denetimi adla çalışır. Listede olmayan bir SDK geçer.
- `check_hardcoded_strings.dart` metnin doğrudan widget'a verildiği yeri görür. `const baslik = 'Merhaba'; Text(baslik)` gibi değişken, getter veya varsayılan değer üzerinden gelen metni görmez.

## Altın görüntüler

`test/support/golden.dart` cihazı 390x844, 2x yapar ve `pubspec.yaml` içindeki yazı tiplerini yükler. Görüntüler macOS'ta üretilir ve denetlenir.

```dart
await loadAppFonts();
useGoldenDevice(tester, brightness: Brightness.dark);
await tester.pumpWidget(screen);
await expectLater(captureScreen(tester), matchesGoldenFile('goldens/x.png'));
```

Yeni görüntü: `fvm flutter test --update-goldens <dosya>`.

### macOS sürümü

Karşılaştırma piksel pikseldir, tolerans yoktur. Testler yazıyı macOS'un CoreText kütüphanesiyle çizer. Görüntüler macOS 27'de üretildi. `macos-26` koşucusunda 60 görüntünün hepsi %0,00 ile %0,15 arasında farklı çıktı. Bu yüzden `checks` işi `xcode-27` etiketinde (macOS 27 imajı) koşar.

- Görüntüleri macOS 27'de üretin. macOS ana sürümünü yükseltirken koşucuyu ve görüntüleri birlikte değiştirin.
- Yüzde toleransı eklemeyin. Kart köşesinde 1 px, bir harf değişikliği gibi gerçek farklar %0,15'in altında kalır.
- CI'da görüntü testi düşerse `golden-failures` dosyasını iş akışı sayfasından indirin. İçinde beklenen görüntü, yeni görüntü ve fark vardır. Veriler uydurmadır.
