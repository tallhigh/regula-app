# Yedek, geri yükleme ve CSV ekranları

Kod: `lib/features/backup`. Dosya geçidi: `lib/services/file_exchange.dart`. Çekirdek ve dosya biçimi: `docs/backup-format.md`. Tasarım: `Import-Error`. Öteki hallerin tasarımı yoktur, aynı kalıba uyarlar.

Ekranlar yetkiye bağlı değildir, her zaman ücretsizdir.

## Akışlar

**Yedek:** parola iki kez sorulur, dosya oluşturulur, paylaşım menüsü açılır. Menü kapatılırsa dosya bellekte kalır ve parola yeniden sorulmadan bir daha verilebilir.

**Geri yükleme:** dosya seçilir, parola sorulmadan denetlenir (`check`), parola sorulur, açılır. Günlükte kayıt yoksa sormadan yerine konur. Kayıt varsa birleştirme ya da yerine koyma sorulur. Yerine koymak kayıt siler: düğme kırmızıdır ve ikinci bir onay ister.

Yerine koymak günlüğün ayarlarını da dosyadakilerle değiştirir: tahmin anahtarı, takip konuları, etiket sırası (tam liste `docs/backup-format.md` içinde). Kayıtsız günlükte sormadan yapılan yerine koyma da böyledir. İkinci onayın metni bunu söyler. Dil, görünüm, hatırlatma ve kilit cihaza aittir, değişmez.

**CSV:** şifresiz olduğu söylenir, ayrıca sorulur. Ayırıcı `;`.

## Kurallar

- **Yeniden okuma:** geri yüklemede bütün satırlar yeni numara alır. Başarı ekranından nasıl çıkılırsa çıkılsın `freshScreensProvider` yönlendiriciyi yeniden kurar, hiçbir eski ekran kalmaz.
- **Kilit:** ekran kilitlenince parola alanları, dosya ve sonuç bırakılır, akış baştan başlar. Arka planda kilitlenince de öyledir, dönüş beklenmez. Kilitliyken bitmiş bir yedek için paylaşım menüsü açılmaz.
- **Yazarken kilit:** ya hepsi yazılır ya hiçbiri. Başarı ekranı gösterilmez, günlük açılınca doğru hal görünür.
- **Uzun iş:** çubuk gösterilir, geri dönülmez, ikinci dokunma yok sayılır.
- **Parola:** öneri, düzeltme, klavye öğrenmesi ve parola yöneticisi teklifi kapalıdır. `TextEditingController` içindeki `String` sıfırlanamaz, yalnızca bırakılır. Soruda `Vazgeç` denirse parola alanda kalır, çünkü ekran ve dosya aynıdır. Başka dosya seçilince, ekrandan çıkınca ve kilitte silinir.
- **Yanlış parola:** bekleme ya da sayaç yoktur. Dosyayı elinde tutan kişi onu uygulama dışında da deneyebilir, sayaç yalnızca sahibini bekletirdi. Yavaşlatan Argon2id'dir.
- **İki günlük:** metinler ve adımlar aynıdır, ekran yalnızca açık günlüğü bilir. "Günlüğündeki kayıtlar" denir, "telefondaki bütün kayıtlar" denmez.

## Dosya geçidi

`FileExchange` iki iş yapar. iOS ve Android'de `PlatformFileExchange` çalışır (`regula/files` kanalı, `ios/Runner/FileExchange.swift`, `FileExchange.kt`). Testte ve bilgisayarda `NoFileExchange` "yapılamıyor" der, ekran bunu parola sormadan söyler.

| Üye | Anlamı |
| --- | --- |
| `isAvailable` | Bu derlemede köprü var mı |
| `handOver(ad, bayt)` | Paylaşım menüsü. `done`, `cancelled`, `failed` |
| `pick(maxBytes)` | Dosya seçici. `PickedFile`, `PickCancelled`, `PickTooLarge`, `PickFailed` |
| `close()` | Açık menüyü kapatır, kopyaları siler, açık çağrı iptal diye yanıtlanır |

Hiçbiri hata fırlatmaz. Köprünün uyması gerekenler:

1. **Geçici kopya:** sistem menüsü dosya yolu isterse kopya uygulamanın özel geçici klasörüne, iOS'ta `NSFileProtectionComplete` ile yazılır. Menü kapanınca silinir. Her açılışta klasör boşaltılır, çünkü uygulama menü açıkken sonlandırılabilir. CSV kopyası şifresizdir.
2. **Baytlar:** köprü kendi kopyasını `handOver` çağrısı sırasında, ilk `await`ten önce alır ve çağıranın baytlarına bir daha bakmaz. Çağıran kendi kopyasını kilitte, ekrandan çıkışta ya da yanıtta, hangisi önce gelirse, sıfırlar. İki ekran da bunu `SharingScreenState` ile yapar. Tek ek: şifreli yedek `cancelled` ve `failed` yanıtından sonra yeniden verilebilsin diye kilide ya da çıkışa kadar durur. Şifresiz CSV her yanıtta silinir.
3. **`done`:** sistem dosyayı aldı demektir. Android paylaşım menüsü bunu kesin söylemez. "Farklı kaydet" (`ACTION_CREATE_DOCUMENT`) söyler, yedek için o önerilir.
4. **İptal:** menüyü kapatmak hata değildir, `cancelled` ya da `PickCancelled` döner. Her çağrı mutlaka yanıtlanır.
5. **Boy:** seçilen dosyanın boyu okumadan önce sorulur. Boy bilinmiyorsa okuma `maxBytes` aşılınca durur ve `PickTooLarge` döner.
6. **Önde değilken:** uygulama arka plandaysa ya da örtülüyse menü açılmaz, `failed` döner.
7. **Kilit:** kilitlenince köprü açık menüyü kapatır, kendi kopyasını ve geçici dosyayı siler. Bunu `lib/app/file_upkeep.dart` haber verir: açık günlük kapanınca, sonra ne gelirse gelsin, `close()` çağrılır. Kapanmış bir çağrıya sonradan gelen yerel yanıt atılır.
8. Dosya adı ve içerik loga yazılmaz. Panoya bir şey konmaz.

### iOS

- **Menü:** `UIActivityViewController`. Pano seçeneği (`copyToPasteboard`) çıkarılmıştır.
- **Kopya:** `tmp/handover-<rastgele>/` içinde, klasör ve dosya `NSFileProtectionComplete`. Yanıtla birlikte silinir. Uygulama açılırken `tmp` bütünüyle boşaltılır.
- **Seçici:** `UIDocumentPickerViewController`, kopya olarak açar. Sistem kopyayı `tmp/...-Inbox` içine koyar. Okununca, kilitte ve açılışta silinir. Sistem kopyayı boy denetiminden önce çıkarır, uygulama büyük dosyayı okumaz. `.regula` için tür bildirilmez, her dosya seçilebilir, biçimi `check` denetler.
- **Ayrı pencere:** iki sistem ekranı da kendi `UIWindow` penceresinde açılır. Flutter görünümü ekrandan kalkınca motor `paused` gönderir (`FlutterViewController.mm`, `viewDidDisappear`). Menüden açılan tam ekran bir uygulama eklentisi böylece günlüğü kilitlerdi. Ayrı pencerede Flutter görünümü yerinde kalır.
- **Kilit:** menü ya da seçici açıkken uygulama öndedir, durum `resumed` kalır ve kilit süresi başlamaz. Başka uygulamaya geçilirse ya da telefon kilitlenirse `paused` gelir ve ayardaki süre işler. Bu, kaynak kod okunarak çıkarıldı, cihazda denenmedi.
- Süre `Hemen` değilse uygulama arka planda uyutulur ve kilit dönüşte verilir. Geçici kopya o ana kadar durur, telefon kilitliyken okunamaz.

### Android

- **Farklı kaydet:** `ACTION_CREATE_DOCUMENT`. Baytlar doğrudan seçilen yere yazılır. Geçici dosya, `FileProvider` ve izin yoktur. `done`, dosya hatasız kapandı demektir. Bulut sağlayıcısı sonradan yükler, bunu uygulama bilmez.
- **Var olan dosya:** sistem ekranı var olan bir dosyayı da döndürebilir, bu yüzden dosya kısaltılarak yazılır (`wt`). Yazma hatayla ya da kilitle yarıda kalırsa yarım dosya silinir. Tam yazılmış dosya, tam o anda kilitlenilse de kalır. Yazma hiç başlamadıysa yalnızca boş dosya silinir, dolu dosya kullanıcınındır.
- **Seçici:** `ACTION_OPEN_DOCUMENT`, her tür. Kalıcı erişim alınmaz.
- **Bellek:** okuma ve yazma ayrı iş parçacığındadır. Kanal seçilen dosyayı birkaç kez kopyalar. Bellek yetmezse `PickFailed` döner, uygulama kapanmaz.

### Bilinen sınırlar

- **Silinemeyen dosya, Android:** sağlayıcı silmeyi desteklemiyorsa yarım ya da boş dosya kalabilir. Ekran hata gösterir, kilitlendiyse göstermez.
- **Üzerine yazma, Android:** var olan yedeğin üzerine yazarken hata ya da kilit olursa eski yedek de gider, çünkü dosya yazılmadan önce boşaltılır.
- **Seçicide uzun kalmak, Android:** seçicide ya da `Farklı kaydet` ekranında kilit süresinden uzun kalınırsa (örneğin 1 dakika) uygulama kilitlenir ve sistem ekranı kapanır.
- **Etkinlik yok edilirse, Android:** `Etkinlikleri saklama` açıkken sistem ekranı açılınca Flutter motoru da yok edilir. Köprü sistem ekranını kapatır, uygulama baştan açılır. Ekran açık bırakılmadı, çünkü seçilen dosyayı alacak kimse kalmaz ve kullanıcı boşuna seçerdi.
- **Bellek, Android, tahmin:** 32 MiB dosya seçilirken bellek kısa süre yaklaşık 100-160 MiB artabilir. Ölçülmedi.
- **Menüde iptal, iOS:** bir hedef iptal edilince (`completed=false`) bütün menü kapanır ve kopya silinir. Dosyayı yanıttan sonra okuyan bir hedef onu alamayabilir. Cihazda doğrulanacak.

**Açık sorun, karar ister:** Android'de dosya seçici ayrı bir ekrandır ve uygulamayı `paused` yapar. Kilitlenme süresi `Hemen` ise uygulama dosya seçilirken kilitlenir ve akış baştan başlar, yani PIN'i olan kullanıcı geri yükleyemez. Aynısı `Farklı kaydet` için de geçerlidir. Kilitlenince köprü sistem ekranını da kapatır, yani `Hemen` ayarında ekran açılır açılmaz kapanır. Öneri: oturum, köprünün açtığı sistem ekranı için kısa ve tek seferlik bir izin tanısın (örneğin en çok 2 dakika). `lib/services/session` RG-27 ve RG-75'te değiştirilmedi. iOS etkilenmez.
