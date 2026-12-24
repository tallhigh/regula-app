# Gerçek cihaz denemeleri

Testler cihazdaki kasayı siler. Kişisel veri olan kurulumda çalıştırılmaz. `<cihaz>` için `fvm flutter devices`.

## Argon2id süresi, bu makinede

`fvm flutter test test/services/key_vault/kdf_benchmark.dart`. Adı `_test.dart` ile bitmediği için olağan test koşusuna girmez. Her türetme 64 MiB, ikisi birlikte 128 MiB kullanır. Başka ağır iş çalışırken koşma. Cihazda aynı ölçüm `key_vault_test.dart` içindedir.

## Anahtar kasası, iOS

1. `fvm flutter test integration_test/key_vault_test.dart -d <cihaz>`. Beklenen: geçer. `64 MiB, 3 tur` satırındaki "ikisi birlikte" süresini yaz, hedef yaklaşık 300 ms.
2. `fvm flutter test integration_test/key_vault_restart_test.dart -d <cihaz>` komutunu iki kez çalıştır. Beklenen: önce `ADIM 1`, sonra `ADIM 3`.
3. `fvm flutter run -d <cihaz> -t integration_test/key_vault_restart_test.dart`. Beklenen: `ADIM 1`.
4. Telefonu yeniden başlat, kilidini aç, 3. adımı yinele. Beklenen: `ADIM 2`, `Sayaç: 5`.
5. Face ID kayıtlıyken `fvm flutter run -d <cihaz> -t integration_test/key_vault_biometric_test.dart`. Beklenen: izin metni telefonun dilinde, pencerede parola düğmesi yok, `Açma: done`.
6. Aynı komutta yüzü iki kez tanıtma. Beklenen: parola sorulmaz, sonuç `cancelled`, `lockedOut` ya da `unavailable`.
7. Ayarlar'dan Face ID'yi sıfırla, yüzü yeniden kaydet, 5. adımı yinele. Beklenen: `Açma: invalidated`, `Sonraki durum: available`.
8. Face ID kayıtlıyken `fvm flutter test integration_test/key_vault_biometric_replace_test.dart -d <cihaz>`. Her `İSTE: dokun` satırında yüzü tanıt. Beklenen: sekiz pencere açılır, test geçer, Android testleri atlanır. İki kayıt testi, kayıt tarihinin pencere açılmadan okunduğunu gösterir. Apple belgesi bunu açıkça yazmaz. Simülatör pencere açmaz, orada yalnızca kayıt değişimi denenir.
9. 5. adımda pencere açılınca yüzü gösterme ve hiçbir şeye dokunma, süreyi yaz. Yinele, bu kez ana ekrana git. Beklenen: ikisinde de pencere kendiliğinden kapanır ve bir sonuç yazılır. iOS'ta üst sınır koda yazılmadı. Pencere bir dakikadan uzun kalırsa yöneticiye bildir: o sürede PIN girişi de bekler.
10. Yazma hatasında eski kaydın kalması simülatörde zorlanamadı, kod okunarak doğrulandı. Cihazda: 8. adımdaki testi Xcode'da hata ayıklayıcıyla başlat. `KeyVaultStore.swift` içinde `writeBiometric`'teki `SecItemAdd` satırına ve `deleteBiometric` işlevine kesme noktası koy. İkinci `SecItemAdd` durağında telefonu kilitle, 15 sn bekle, sürdür, kilidi aç. Beklenen: test hata verir. Sonraki `deleteBiometric` durağında `po storedBiometricItems()` yaz. Beklenen: `["bio"]`, eski kayıt duruyor.

## Anahtar kasası, Android

1. iOS 1. adımı yap. Süreyi ve modeli yaz.
2. `fvm flutter run -d <cihaz> -t integration_test/key_vault_restart_test.dart`. Beklenen: `ADIM 1`. Telefonu yeniden başlat, yinele. Beklenen: `ADIM 2`, `Sayaç: 5`.
3. Uygulamayı sil, yinele. Beklenen: `ADIM 1`.
4. Parmak kayıtlıyken `fvm flutter run -d <cihaz> -t integration_test/key_vault_biometric_test.dart`. Beklenen: `Kurma: done`, `Açma: done`, pencerede cihaz PIN'i seçeneği yok.
5. Yeni bir parmak ekle, yinele. Beklenen: `Açma: invalidated`.
6. StrongBox olan bir cihazda (örneğin Pixel) 1. adımı yinele. Beklenen: geçer.
7. Android 9-14 arası bir cihazda ekran kilidini kaldır, 2. adımı yinele. Beklenen: `ADIM 2`.
8. Parmak kayıtlıyken `fvm flutter test integration_test/key_vault_biometric_replace_test.dart -d <cihaz>`. `İSTE:` satırlarını uygula: `dokun`, `vazgeç` (İptal düğmesi), `bekle` (dokunma), `ana ekrana git`. Beklenen: geçer. `Yanıtsız pencere` satırlarındaki süreleri yaz, en çok 60 sn.
9. 8. adımı Android 7-10 arası bir cihazda da yap (biyometri için en az Android 9). Yarım dosya testi dosyayı elle kurar, sürecin yazarken ölmesini denemez.

## Simülatör ve emülatör sonuçları, 23 Aralık 2026

Gerçek cihaz denemesinin yerine geçmez. Donanım anahtarı, StrongBox, gerçek sensör ve telefon hızı burada yoktur.

| Test | iPhone 17 Pro simülatörü, iOS 26.4 | `sdk_gphone64_arm64` emülatörü, Android 16 (API 36) |
| --- | --- | --- |
| `key_vault_test` | 4/4 | 4/4, parmak kayıtlıyken. Değilken yalnızca ilk turda, 4/4 |
| Argon2id 64 MiB, 3 tur: tek, ikisi birlikte | 69-131 ms, 75-163 ms | 82-89 ms, 95-102 ms |
| `key_vault_restart_test` | `ADIM 1`, `2`, `3`. Yeniden başlatınca sayaç 5 | `ADIM 1`, `2`. Yeniden başlatınca sayaç 5 |
| `session_test` | 2/2, fark 0 ms | 2/2, fark 8 ms |
| `encrypted_database_test` | 1/1 | 1/1 |
| `key_vault_biometric_replace_test` | 3/3, pencere açılmadı, Android'e özgü 5 test atlandı | 8/8, sanal parmakla. Yanıtsız pencere 60 sn, ana ekranda 2 sn |
| `key_vault_biometric_test` | Denenmedi | 1/1, sanal parmakla |

`key_vault_test` ve `key_vault_biometric_replace_test` yerel kodun son hâliyle, ötekiler ondan önceki hâliyle koşuldu.

İki platformda da sistem günlüğünde PIN, tuz ve anahtar arandı, bulunmadı. Yeniden başlatma 30 saniyeden uzun sürdüğü için süren bir beklemenin kalan süresi görülmedi, sayacın değeri görüldü.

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
10. İki günlükte de `Tüm verileri sil` çalıştır. Beklenen: aynı ekranlar, aynı süre, ikincisinde asıl günlük olduğu gibi durur. Biyometri açıkken de yap. Beklenen: silme sırasında yüz ya da parmak sorulmaz, sonra biyometriyle açılır ve günlük boştur.
11. RG-62 öncesinden kalan geliştirme kurulumunu önce sil, sonra yeniden kur. Silmeden açılırsa beklenen: `damaged` hatası, çünkü `diary/n.key` yoktur.
12. RG-62 yalnızca birim testinde denendi. 1. adımı gerçek cihazda yinele ve ortancayı RG-13 ölçümüyle (iPhone'da 108 ms) karşılaştır. Beklenen: belirgin fark yok.
13. iOS'ta Xcode ile uygulama verisini indir (Devices > Download Container). Beklenen: `diary` içinde iki `.db` ve iki `.key`, `.key` dosyaları 73 bayt. Hata ayıklayıcıda `FileManager.default.attributesOfItem(atPath:)` ile bir `.key` dosyasına bak. Beklenen: `NSFileProtectionComplete`. Simülatörde dosya koruması yoktur.
14. `Tüm verileri sil` sürerken uygulamayı uygulama değiştiriciden kapat, on kez yinele. Beklenen: her açılışta PIN çalışır, günlük boştur, hata yoktur.

Aşağıdaki adımlarda baştan başlama ekranı kullanılır: `Yeniden dene` ve `Boş günlükle başla`, onay, sonra PIN. Dosya değiştirmek için iOS'ta Xcode ile uygulama verisini indir, değiştir ve geri yükle, Android'de debug derlemesinde `adb shell run-as com.softxware.regula` kullan. Dosyalar `diary` klasöründedir.

15. İki PIN kur, iki günlüğe kayıt yaz, uygulamayı kapat. `0.db` dosyasını sil, aç, iki PIN'i dene. Beklenen: biri açılır, öteki hata verir. Hata veren PIN ile baştan başla. Beklenen: boş günlük, karşılama yok, öteki günlük olduğu gibi. Aynısını `1.db`, `0.key` ve `1.key` ile, sonra dosyayı kısaltarak yap. Ekranlar ve süre iki PIN'de aynı olmalı.
16. 15. adımda onaydan hemen sonra uygulamayı uygulama değiştiriciden kapat, on kez yinele. Beklenen: her açılışta ya aynı hata ya boş günlük.
17. `diary/erasing` dosyasını `xyz` içeriğiyle oluştur, aç. Beklenen: PIN sorulur, iki PIN de aynı hatayı verir. Baştan başla. Beklenen: iki günlük de boş, hatırlatma kapalı.
18. iOS'ta sağlam günlükle baştan başlama onayını ver ve hemen telefonu kilitle, on kez yinele. Beklenen: kayıtlar hep durur. Dosya koruması simülatörde yoktur, kilitliyken okunamayan dosyanın kayıp sayılmadığını yalnızca cihaz gösterir. Ekran bu yolu sağlam günlükte sunmuyorsa Xcode'da `startOver` çağrısını elle yap.

## Gizlilik ve silme ekranı, iki platform

Bunların hiçbiri henüz denenmedi.

1. İki PIN kur. Her günlükte `Gizlilik ve veriler`, `Kilitlenme süresi` ve `Tüm verileri sil` ekranlarını VoiceOver ve TalkBack ile baştan sona dinle. Beklenen: üç sıfır `0 hesap`, `0 reklam`, `0 izleyici kod` diye tek öğe okunur, iki günlükte tek fark sayılardır.
2. Onay alanına dokun. Beklenen: klavye büyük harfle açılır, öneri ve düzeltme çubuğu boştur. Türkçe klavyede `sil`, İngilizce klavyede büyük harfle `SIL` yaz. Beklenen: ikisinde de düğme açılır. Sonra başka bir uygulamada `sil` yaz: klavye kelimeyi buradan öğrenmemiş olmalı.
3. Kelimeyi yaz, telefonu kilitle, aç, PIN'i gir. Beklenen: silme ekranı kapalı, yeniden açınca alan boş. Öteki PIN ile de bak.
4. Çok kayıtlı günlükte `Kalıcı olarak sil` düğmesine arka arkaya hızla dokun. Beklenen: boş ekran kısa sürer, sonra boş Bugün ve `Boş bir günlükle başladın.` gelir. Boş ekran 1 saniyeden uzun sürüyorsa süreyi yaz.
5. Silmeden sonra PIN ve Face ID ile aç. Beklenen: ikisi de çalışır, ileti yinelenmez, hatırlatma kapalıdır, bildirim gelmez.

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

## Bildirimler, iki platform

1. `fvm flutter test integration_test/notifications_test.dart -d <cihaz>`. Cihazdaki günlüğü siler, PIN kurulu olmamalı. `ADIM: izin ver` satırında izin sorusunu onayla. Beklenen: geçer.
2. `fvm flutter run -d <cihaz> -t integration_test/notifications_test.dart --dart-define=LEAVE=true`, izni ver, test bitince uygulamayı kapat ve telefonu kilitle. Beklenen: `Beklenen:` satırındaki saatte kilit ekranında `Regula` ve `Günlüğün hazır.`, başka hiçbir şey. Android'de bir saate kadar gecikebilir. Gecikmeyi yaz.
3. Bildirime kilitliyken ve uygulama açıkken dokun. Beklenen: kilitliyse kilit ekranı, açıksa kaldığı yer.

### Simülatör ve emülatör sonuçları, 23 Aralık 2026

Simülatör derlemesinde `--no-codesign` kullanma: anahtar zinciri çalışmaz ve günlük açılmaz.

| Deneme | iOS 26.4 simülatörü | Android 16 emülatörü |
| --- | --- | --- |
| `notifications_test` | 2/2: 30 bekleyen, kayıttan sonra yarından başlar, silmeden sonra 0 | 2/2, aynı |
| Uygulama kapalıyken gelen bildirim | Tam dakikasında, `Regula` ve `Günlüğün hazır.` | 1 dakika içinde, kilit ekranında aynı metin |
| İzin | Soru göründü, dokunulamadı. İzin ve ret simülatörün ayar dosyasıyla verildi: `granted`, `refused` | Soru: ver, reddet (`denied`), ikinci ret sonrası `deniedForGood` ve soru yok |
| Budist takvim | Geldi | - |
| Saat dilimi, uygulama kapalı | Denenmedi, simülatör bilgisayarın dilimini kullanır | New York'ta alarmlar yeni yerel 21.00'e kuruldu |
| Yeniden başlatma, uygulama açılmadan | Denenmedi | Kilit açılınca alarmların hepsi geri geldi |
| Dokunma | Denenmedi | Takvim sekmesi olduğu gibi durdu |
| Başka uygulamadan bağlantı | Denenmedi, kayıtlı adres yok | Bağlantı açıkken Ayarlar'a gitti, kapalıyken Bugün'de kaldı |
| Saati geçmiş, henüz gelmemiş bildirim | Böyle bir durum yok: istek saatinden en çok 7 ms sonra bekleyenlerden çıktı | 17.41'e kurulan alarm çalmadan uygulama öne geldi, alarm yerinde kaldı. Bildirim 17.42'de geldi, sonraki açılış onu geri getirmedi |
| İzin sorusu açıkken ekranın yeniden kurulması | - | `denied` yanıtı geldi, uygulama kapanmadı |
| Astronomik İslami takvim | `notifications_test` geçti, uygulama kapalıyken bildirim tam dakikasında geldi | - |

Aşağıdaki adımlar hatırlatma ekranı eklendikten sonra yapılır.

4. Uygulamayı ilk kez kur ve aç. Beklenen: izin sorusu yok. Hatırlatmayı aç. Beklenen: soru gelir.
5. Reddet. iOS'ta yeniden aç. Beklenen: soru gelmez, ayarlara yönlendirme. Android'de yeniden aç. Beklenen: soru bir kez daha gelir, ikinci retten sonra yönlendirme.
6. İzni ver, sonra sistem ayarından kapat ve uygulamaya dön. Beklenen: ekran iznin kapalı olduğunu gösterir. Geri aç ve dön. Beklenen: düzelir. Android'de yalnızca `Hatırlatmalar` kanalını kapatarak da yap.
7. Saat 21.00'i uygulama kapalı ve telefon kilitliyken bekle. Beklenen: bildirim gelir.
8. Saatten önce telefonu yeniden başlat, kilidini aç, uygulamayı açma. Beklenen: bildirim gelir.
9. Saat dilimini elle iki saat ileri al, uygulamayı açma. Beklenen: bildirim yeni yerel saatte gelir. **iOS'ta özellikle bak**, Apple belgesi bunu açıkça yazmaz.
10. iOS'ta bölge takvimini Budist yap, uygulamayı bir kez aç, saati bekle. Beklenen: bildirim gelir.
11. İki günlükte de `Tüm verileri sil`. Beklenen: hatırlatma kapalı, o akşam ve ertesi akşam bildirim gelmez, bildirim merkezindeki eski bildirim kalkar.
12. Android'de bir Samsung ya da Xiaomi cihazda 7. adımı üç gün uygulamayı açmadan yap. Beklenen: üç bildirim. Üretici pil ayarları alarmı engelleyebilir, sonucu yaz.
13. Android'de saat geçince, bildirim gelmeden uygulamayı aç ve kapat. Beklenen: bildirim yine gelir, bir kez.
14. iOS'ta saat geçtikten hemen sonra uygulamayı aç. Beklenen: bildirim merkezindeki bildirim durur, ikincisi gelmez.
15. iOS'ta hatırlatma açıkken telefonu yeniden başlat, kilidini açmadan 5 dakika bekle, aç ve uygulamaya gir. Beklenen: hatırlatma hâlâ açık. Kilitliyken okunamayan ayar dosyasının silinmediğini gösterir, simülatörde dosya koruması yoktur.

Kayıt ekranı (RG-17) eklendikten sonra yapılır.

16. Bugüne kayıt yap, saati bekle. Beklenen: bugün gelmez, ertesi gün gelir. İki günlükte de yap.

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

## Plus ve Pro ekranı, iki platform

Bunların hiçbiri henüz denenmedi. Önce yukarıdaki mağaza hazırlığı yapılır.

1. Ayarlar'dan plan kartına dokun. Beklenen: kapatma düğmesi fiyatlardan önce görünür, fiyatlar mağazadaki para birimiyle gelir.
2. Pro yıllık al. Ödeme sayfası açıkken düğmeye yeniden dokunmayı dene. Beklenen: tek ödeme sayfası, sonra `Pro planın açık`.
3. Ödeme sayfasını kapat. Beklenen: hata iletisi yok, seçim aynı, düğme yeniden açık. Android'de geri tuşuyla da dene.
4. Uygulamayı silip yeniden kur, `Geri yükle` bağlantısına dokun. Beklenen: `Aboneliğin bulundu.` Aboneliği olmayan hesapla: `Mağaza hesabında etkin bir abonelik bulunmadı.`
5. Aboneliği mağaza hesabından iptal et. Beklenen: ekrandaki iptal yolu doğru yeri söyler, plan ödenen sürenin sonuna kadar açık kalır.
6. Plus al, sonra Pro'ya geç. Beklenen: mağazada tek abonelik kalır, `Kullanmadığın süreyi mağaza hesaba katar.` cümlesi doğrudur.
7. iOS'ta Ask to Buy, Android'de yavaş test kartı ile al. Beklenen: `Ödeme onay bekliyor`, plan ücretsiz. Onaydan sonra plan kendiliğinden açılır.
8. Uçak modunda aç. Beklenen: fiyat yok, `Abone ol` kapalı. Bağlantıyı aç, `Yeniden dene`. Beklenen: fiyatlar gelir.
9. Ödeme sayfası açıkken ekranı kapat, uygulamayı kilitle, sonra ödemeyi bitir. Beklenen: PIN'den sonra Ayarlar'da yeni plan yazar.
10. Mağazada deneme teklifi tanımlıyken aç. Bugünkü davranış: ekran denemeyi göstermez, çünkü servis bilgiyi vermez (`docs/paywall.md`). **Mağazada deneme teklifi bu eksik giderilmeden açılmamalıdır.**
11. VoiceOver ve TalkBack ile dinle. Beklenen: sekme ve plan seçili halini söyler, düğme tutarı da okur.

## Dosya paylaşma ve seçme, iki platform

Kurallar `docs/backup-screens.md` dosyasındadır. Hiçbiri simülatörde ya da emülatörde denenmedi. Aksi yazmıyorsa PIN kurulu, süre `1 dakika`.

1. Birkaç kayıt gir, `Yedekle`. iOS'ta Dosyalar'a kaydet, Android'de bir klasör seç. Beklenen: başarı ekranı, dosya `regula-<tarih>.regula` adıyla orada, eklenmiş başka uzantı yok.
2. O dosyayı geri yüklemede seç, parolayı yaz. Beklenen: ad ve boy doğru, kayıtlar gelir.
3. CSV ver. Beklenen: dosya açılır, adı `regula-<tarih>.csv`.
4. Menüyü ve seçiciyi açıp vazgeç. iOS'ta hem düğmeyle hem aşağı çekerek, iPad'de dışına dokunarak. Beklenen: hata yok, ekran yeniden kullanılabilir. Yedek parola sormadan yeniden verilebilir.
5. 32 MB'tan büyük bir dosya seç, birini de bulut sürücüsünden. Beklenen: çok büyük uyarısı, uygulama kapanmaz. Sonra 25-32 MB arası bir dosya seç. Beklenen: yedek değil uyarısı ya da okunamadı, uygulama kapanmaz. Eski, az bellekli bir telefonda da yap.
6. Bulutta duran ve telefona inmemiş bir yedeği seç, bir de uçak modunda. Beklenen: açılır ya da okunamadı der, ekran takılmaz.
7. Menü ya da seçici açıkken ana ekrana git, 2 dakika bekle, dön. Beklenen: menü yok, kilit ekranı var. Öteki PIN ile gir, geri yüklemeyi ve CSV'yi aç. Beklenen: ilk durum, önceki dosyadan iz yok.
8. Aynısını 5 sn sonra dönerek yap. Beklenen: menü durur ve çalışır.

### iOS

9. Süre `Hemen` iken 1 ve 2. adımları yap. Beklenen: menü ve seçici açıkken kilitlenmez.
10. Süre `Hemen` iken menüden Mail, Mesajlar, AirDrop ve bir başka uygulamanın eklentisini dene. Beklenen: dosya bozulmadan ulaşır, eklenti ekranı kapanana kadar kilit gelmez. Menüde `Kopyala` yok.
11. Geçici kopya: Xcode > Devices > Regula > Download Container. `tmp` klasörüne bak. Menü açıkken: bir `handover-*`. Kayıttan, vazgeçmeden ve 7. adımdan sonra: `handover-*` ve `-Inbox` yok ya da boş.
12. Menü açıkken uygulamayı Xcode'dan durdur, yeniden aç, `tmp` klasörüne bak. Beklenen: boş.
13. Menü açıkken bildirim merkezini indir ve kaldır. Beklenen: örtü gelir ve kalkar, menü yerinde. Önizleme, iOS 6. adımını da yap.
14. Menü kapandıktan sonra bir parola alanına dokun. Beklenen: klavye gelir.

### Android

15. Süre `Hemen` iken yedek ver ve dosya seç. Bugünkü davranış: sistem ekranı hemen kapanır, kilit ekranı gelir. Karar bekliyor. PIN yokken beklenen: ikisi de çalışır.
16. `Farklı kaydet` ekranında var olan, daha büyük bir yedeği seçip üzerine yaz, sonra onu geri yükle. Beklenen: açılır, sonunda eski dosyadan kalan yok.
17. 15. adımdan sonra klasöre bak. Beklenen: boş ya da yarım dosya yok.
18. Geliştirici seçeneklerinde `Etkinlikleri saklama` açıkken `Farklı kaydet` ile yer seç. Beklenen: sistem ekranı hemen kapanır ve uygulama baştan açılır (bilinen sınır). Ekran kapanmaz da yer seçilirse klasörde boş dosya kalmaz, var olan dolu dosyalar durur. Sonra seçeneği kapat.
19. `adb shell dumpsys package com.softxware.regula | grep -E "INTERNET|STORAGE"`. Beklenen: çıktı yok.
20. `adb logcat` açıkken 1-4. adımları yap ve dosya adını ara. Beklenen: `com.softxware.regula` sürecinin satırlarında ad yok.
21. Google Drive'a kaydet, aynı dosyanın üzerine yaz, sonra oradan seçip geri yükle. Üçünü uçak modunda da yap. Beklenen: başarı denen dosya açılır. Olmayan adımda hata yazar, ekran takılmaz. Drive'da boş ya da yarım dosya kaldıysa yaz.
22. Seçicide 70 sn kal, aynısını `Farklı kaydet` ile yap. Beklenen: sistem ekranı kapanır, kilit ekranı gelir, klasörde boş dosya yok.
23. Süre `1 dakika` iken `Farklı kaydet` ekranında yaklaşık 60 sn bekleyip kaydet, zamanı değiştirerek on kez yinele. Küçük dosyada yazma çok kısa sürer, kilidin tam yazma bitince gelmesi şansa bağlıdır. Beklenen: klasörde ya sağlam bir yedek var ya da hiç dosya yok. Kalan her dosya geri yüklenir. Bir kez de var olan yedeğin üzerine yazarak yap.

### Kilit ve başka uygulamalar, iki platform

24. Menü açıkken telefonu yan tuşla kilitle, 10 sn sonra aç. Beklenen: menü durur ve çalışır. Yinele, 70 sn bekle. Beklenen: menü yok, kilit ekranı var. İkisini seçiciyle de yap.
25. Menü ve seçici açıkken uygulama değiştiriciyi aç. iOS'ta beklenen: düz renk, menü ve dosya adı görünmez. Android'de sistem ekranı başka uygulamanındır: ne göründüğünü yaz, dosya adında yalnızca tarih olmalı.

### iOS, ek

26. iPad'de menü açıkken döndür, Split View'a al ve genişliği değiştir. Beklenen: menü ekranda kalır, kapatılabilir, uygulama kapanmaz.
27. Menüden Mail'i seç, taslağı iptal et. Beklenen: hata yok, yedek yeniden verilebilir. Bütün menü kapanıyor mu, yaz.
28. Süre `Hemen` iken menüden dosyayı başka bir uygulamaya aç ya da kopyala, uygulama değişsin. Beklenen: dosya orada açılır, dönünce kilit ekranı var. Dosya açılmıyorsa hedefi yaz, kopya erken silinmiş olabilir.
29. AirDrop ile büyük bir yedek (en az 20 MB) gönder ve karşı cihazda aç. Beklenen: boy aynı, geri yüklenir.
30. Mac'te Konsol açıkken 1-4. adımları yap, dosya adını ara. Beklenen: `Runner` sürecinin satırlarında ad yok. Sistem süreçlerinde çıkarsa yaz.
