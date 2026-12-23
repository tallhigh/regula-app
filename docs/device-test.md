# Gerçek cihaz denemeleri

Testler cihazdaki kasayı siler. Kişisel veri olan kurulumda çalıştırılmaz. `<cihaz>` için `fvm flutter devices`.

## Argon2id süresi, bu makinede

`fvm flutter test test/services/key_vault/kdf_benchmark.dart`. Adı `_test.dart` ile bitmediği için olağan test koşusuna girmez. Her türetme 64 MiB, ikisi birlikte 128 MiB kullanır. Başka ağır iş çalışırken koşma. Cihazda aynı ölçüm `key_vault_test.dart` içindedir.

## Anahtar kasası, iOS

1. `fvm flutter test integration_test/key_vault_test.dart -d <cihaz>`. Beklenen: geçer. `64 MiB, 3 tur` satırındaki "ikisi birlikte" süresini yaz, hedef yaklaşık 300 ms.
2. `fvm flutter test integration_test/key_vault_restart_test.dart -d <cihaz>` komutunu iki kez çalıştır. Beklenen: önce `ADIM 1`, sonra `ADIM 3`.
3. `fvm flutter run -d <cihaz> -t integration_test/key_vault_restart_test.dart`. Beklenen: `ADIM 1`.
4. Telefonu yeniden başlat, kilidini aç, 3. adımı yinele. Beklenen: `ADIM 2`.
5. Face ID kayıtlıyken `fvm flutter run -d <cihaz> -t integration_test/key_vault_biometric_test.dart`. Beklenen: izin metni telefonun dilinde, pencerede parola düğmesi yok, `Açma: done`.
6. Aynı komutta yüzü iki kez tanıtma. Beklenen: parola sorulmaz, sonuç `cancelled`, `lockedOut` ya da `unavailable`.
7. Ayarlar'dan Face ID'yi sıfırla, yüzü yeniden kaydet, 5. adımı yinele. Beklenen: `Açma: invalidated`, `Sonraki durum: available`.

## Anahtar kasası, Android

1. iOS 1. adımı yap. Süreyi ve modeli yaz.
2. `fvm flutter run -d <cihaz> -t integration_test/key_vault_restart_test.dart`. Beklenen: `ADIM 1`. Telefonu yeniden başlat, yinele. Beklenen: `ADIM 2`.
3. Uygulamayı sil, yinele. Beklenen: `ADIM 1`.
4. Parmak kayıtlıyken `fvm flutter run -d <cihaz> -t integration_test/key_vault_biometric_test.dart`. Beklenen: `Kurma: done`, `Açma: done`, pencerede cihaz PIN'i seçeneği yok.
5. Yeni bir parmak ekle, yinele. Beklenen: `Açma: invalidated`.
6. StrongBox olan bir cihazda (örneğin Pixel) 1. adımı yinele. Beklenen: geçer.
7. Android 9-14 arası bir cihazda ekran kilidini kaldır, 2. adımı yinele. Beklenen: `ADIM 2`.

## Günlük oturumu, iki platform

1. `fvm flutter test integration_test/session_test.dart -d <cihaz>`. Cihazdaki günlükleri siler. Beklenen: geçer. `Fark` satırını ve telefon modelini yaz, sınır 100 ms.

Aşağıdaki adımlar kilit ve ayar ekranları eklendikten sonra yapılır.

2. PIN kur, günlüğü aç, uygulamayı sonlandır, yeniden aç. Beklenen: kilitli başlar.
3. Süre `1 dakika` iken arka plana geç, 30 sn sonra dön. Beklenen: açık. 90 sn sonra dön. Beklenen: kilitli, günlük bir an bile görünmez.
4. 3. adımı ekranı kapatarak yap ve 10 dakika bekle. Beklenen: kilitli. Uyku süresinin sayıldığını gösterir.
5. Süre `5 dakika` iken arka plana geç, telefonun saatini bir saat geri al, 6 dakika bekle, dön. Beklenen: kilitli.
6. Süre `hemen` iken Face ID ya da parmak iziyle aç, bildirim perdesini indir, bir izin sorusu aç. Beklenen: örtü görünür, uygulama kilitlenmez.
7. Bir nota yazı yaz, kaydetmeden arka plana geç, dön ve aç. Beklenen: taslak ve klavye yok.
8. İki PIN'le sırayla on kez aç. Beklenen: gözle fark edilen bir süre ya da görünüm farkı yok.
9. Süre `1 dakika` iken 2 dakika arka planda kal, dönünce hemen bildirim perdesini indirip kaldır. Beklenen: günlük görünmeden kilit ekranı gelir.
10. İki günlükte de `Tüm verileri sil` çalıştır. Beklenen: aynı ekranlar, aynı süre, ikincisinde asıl günlük olduğu gibi durur.

## Önizleme, iOS

1. Dolu bir ekran ve açık klavyeyle uygulama değiştiriciyi aç. Beklenen: düz renk, klavye önerileri görünmez.
2. Süre `1 dakika` iken arka plana geç, telefonu kilitle, 30 sn sonra aç ve dön. Beklenen: günlük okunur ve kaydedilir. `NSFileProtectionComplete` simülatörde yoktur.
3. Süre `1 dakika` iken dolu bir ekranda arka plana geç, 2 dakika bekle, dön ve ekranı 240 fps kaydeden ikinci bir telefonla izle. Beklenen: örtüden doğrudan kilit ekranına geçilir, arada günlük karesi yok. Süre dolmadan da yap: örtü kısa sürede kalkar, takılı kalmaz.
4. Denetim merkezini on kez hızla açıp kapat, uygulama değiştiriciye yarım girip çık. Beklenen: örtü her seferinde gelir ve kalkar.
5. Bir satın alma penceresini açıp kapat. Beklenen: örtü kalkar.
6. Yedek ve CSV ekranları gelince: süre `1 dakika` iken dosya seçiciyi aç, ana ekrana git, 5 sn sonra dön. Beklenen: örtü kalkar, seçici görünür ve kapatılabilir. Aynısını paylaşım sayfasıyla ve 2 dakika bekleyerek yap. 2 dakika sonunda beklenen: seçici kapanınca kilit ekranı. Örtü takılı kalırsa o görevde düzeltilir.

## Önizleme, Android

1. Son uygulamaları aç. Beklenen: boş önizleme. Hareketle ve üç düğmeyle gezinmede dene, bir Samsung ve bir Pixel cihazda.
2. Ekran görüntüsü al. Beklenen: sistem engeller.

## Abonelik, mağaza hazırlığı

Kişisel hesap gerektirir, geliştirici makinesinde yapılamaz. Kurallar `docs/entitlement.md` dosyasındadır.

1. App Store Connect ve Play Console'da `regula_plus_yearly`, `regula_pro_yearly`, `regula_pro_monthly` aboneliklerini aç. App Store'da üçü tek grupta, iki Pro ürünü 1. düzeyde, Plus 2. düzeyde.
2. İki mağazada da ek süreyi aç. Play'de hesap bekletme açık kalsın.
3. Play Console'da lisans test hesabı ekle, App Store Connect'te Sandbox hesabı aç.
4. Android için imzalı yayın paketini iç test kanalına yükle ve uygulamayı Play Store'dan kur. İzin denetimi yalnızca bu paketle anlamlıdır, çünkü debug derlemesinde `INTERNET` vardır.

Aşağıdaki adımlar ödeme ekranı eklendikten sonra yapılır.

## Abonelik, Android

1. `adb shell dumpsys package com.softxware.regula | grep -E "INTERNET|ACCESS_NETWORK_STATE"`. Beklenen: çıktı yok.
2. Lisans test hesabıyla Plus al. Beklenen: ödeme sayfası açılır, yetki Plus olur, uygulama kapanmaz. Olmuyorsa izni geri koyma, durumu RG-08 görevine yaz ve `Engellendi` yap.
3. `adb logcat | grep -E "SecurityException|datatransport"` açıkken 2. adımı izle. Beklenen: uygulamayı kapatan hata yok. Bunu Android 13 ya da altı bir cihazda da yap: satın almadan sonra en az 10 dakika izle. Uygulama kapanmamalı, ağ trafiği olmamalı (Ayarlar'da uygulamanın veri kullanımı 0).
4. Plus'tan Pro'ya geç. Beklenen: Play aboneliklerinde yalnızca Pro kalır.
5. Uygulamayı silip yeniden kur, geri yükle. Beklenen: Pro gelir.
6. Aboneliği iptal et. Beklenen: süre sonuna kadar Pro, sonra ücretsiz.
7. Test kartını "her zaman reddeder" yap ve yenilemeyi bekle. Beklenen: ek sürede Pro, hesap bekletmede ücretsiz, kart düzelince Pro.
8. "Yavaş test kartı" ile al. Beklenen: onaylanana kadar ücretsiz.
9. Yetki varken uygulamayı kapat, uçak modunda aç. Beklenen: yetki korunur. Bu, son bilinen yetki dosyasının yazıldığını da gösterir.
10. Her düşüşten sonra geçmişe ve 3'ten fazla özel etikete bak. Beklenen: hepsi okunur, yeni etiket eklenemez.
11. Yetki yokken uçak modunda aç, bağlantıyı geri ver, uygulamayı kapatmadan geri yükle. Beklenen: Play'e yeniden bağlanır, abonelik gelir.
12. 11. adımı Play Store devre dışıyken aç, sonra etkinleştir diye yinele. Beklenen: aynı.
13. Play Store'da aboneliği duraklat. Beklenen: dönem sonunda ücretsiz, sürdürünce yeniden yetki.
14. Play Console'dan siparişi iade et ve erişimi geri al. Beklenen: ücretsiz.
15. İptal edilen aboneliğin süresinin dolmasını bekle. Beklenen: ücretsiz.
16. Pro'dan Plus'a in. Bugünkü davranış: Pro hemen biter, kalan süre mahsup edilir. Sonucu yaz, karar bekliyor.

## Abonelik, iOS

1. Xcode'da `Runner` şemasını simülatörde `Run` ile başlat. Beklenen: üç ürün `Regula.storekit` dosyasından gelir. `fvm flutter run` bu dosyayı kullanmaz.
2. Xcode'da Debug > StoreKit > Manage Transactions ile al, iptal et, süresini doldur, iade et. Editor menüsünden ek süreyi ve ödeme sorununu aç. Beklenen: `docs/entitlement.md` tablosu.
3. Sandbox hesabıyla cihazda Android 4-7, 9 ve 10. adımları yinele. Özellikle bak: ek süre bitip ödeme yeniden denenirken yetki ücretsize düşüyor mu. Belge bunu açıkça yazmaz.
4. Çevrimdışıyken bir aylık Sandbox aboneliğinin süresi dolsun, uygulamayı aç. Beklenen: yetki sürer. Bağlantıyı aç. Beklenen: mağazanın durumu gelir.
5. İade iste, aile paylaşımını kapat (açıksa) ve onay bekleyen satın almayı (Ask to Buy) dene. Beklenen: `docs/entitlement.md` tablosu.
6. Pro'dan Plus'a in. Beklenen: sonuç `unconfirmed`, Pro yenileme gününe kadar sürer.
