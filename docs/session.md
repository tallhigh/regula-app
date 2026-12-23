# Günlük oturumu

Kod: `lib/services/session`, `lib/app/{app,router,session_scope,privacy_cover}.dart`. Yerel katman: `AppShell.swift`, `SceneDelegate.swift`, `AppShell.kt`, `MainActivity.kt`. Kasa: `docs/key-vault.md`.

## Durumlar

| `sessionProvider` | Anlamı | Yol listesi |
| --- | --- | --- |
| `SessionStarting` | Uygulama açılıyor | `waitingRoutesProvider` |
| `SessionLocked` | Kilitli. PIN varsa her açılış böyle başlar. | `lockedRoutesProvider` |
| `SessionOpen` | Günlük açık. `afterErasing`, silme yeni bittiyse `true`. | `diaryRoutesProvider` |
| `SessionErasing` | Onaylanan silme sürüyor. PIN ve biyometri istenmez, denense de çalışmaz. | `waitingRoutesProvider` |
| `SessionFailed` | Açılış ya da silme olmadı, nedeni `problem` | `waitingRoutesProvider` |

Kilit ekranı `lockControlsProvider` kullanır: `unlockWithPin`, `unlockWithBiometrics`, `biometricState`, `remainingWait`. `SessionFailed` ekranı aynı arayüzün `retry()` işlemini çağırır. Uygulama arka plandan dönünce de yeniden denenir. Kilit ekranı biyometriyi sormadan önce `lifecycleControlsProvider.appReturned()` sonucunu bekler: dönüşteki kilitleme kararı, ondan önce başlamış bir açmayı yarıda keser. Bu arayüzü uygulama örtüsü ve kilit ekranı dışında kimse kullanmaz.

## Bir açılıştan ötekine ne geçer

Hiçbir şey. `SessionScope`, `MaterialApp`'in üstündedir. Her açılışta ve her kilitte altındaki her şey atılır ve yeniden kurulur:

- Sağlayıcılar: her açılışın kendi `ProviderScope`'u vardır. Yalnızca oturumu izlemek yetmez: Riverpod yeniden kurulan bir `FutureProvider` için eski değeri `AsyncValue.value` içinde taşır.
- Kök `ScaffoldMessenger`: görünen ve bekleyen `SnackBar`, `MaterialBanner`. Eylemleri de çalışmaz.
- Kök `Navigator` ve `Overlay`: geri yığını, diyalog, alt sayfa, ipucu, seçim tutamaçları, yarım kalan `Hero` geçişi.
- Metin alanları, yazılmamış taslak, odak, klavye, kaydırma konumu.

`test/app/carry_over_test.dart` her birini gerçek oturumla sınar. Güvence şu koşullara bağlıdır:

- `MaterialApp`'in üstüne günlük verisi gösterebilecek bir şey konmaz. Bugün orada yalnızca örtü vardır.
- Günlük verisi genel (`static` ya da en üst düzey) değişkende ve kök sağlayıcıda tutulmaz. Tek istisna hatırlatmadır: "bugün kayıt yapıldı" bilgisi süreç belleğinde durur ve iki günlükte ortaktır (`docs/notifications.md`). Bunu test yakalayamaz, incelemede bakılır.
- Günlük yalnızca `diaryProvider` ile okunur. Onu izleyen her sağlayıcı `dependencies: [diaryProvider]` yazar. Yazmayan ilk okumada hata verir.
- `await` sonrasında çalışmaya devam eden kod eski günlüğü tutuyorsa her işlemi hata verir, çünkü veritabanı kapalıdır.

Kilitliyken günlük ekranları yol tablosunda yoktur.

## Hangi günlüğün açık olduğu

Oturum bunu söylemez. Ekranlar `lib/services/session` içinden yalnızca `session.dart` dosyasını içe aktarır. Kasa, dosyalar ve denetleyici `session_controller.dart` içinde kalır. Gizlilik ve ayar ekranları `privacyControlsProvider` kullanır, örneğin `hasOtherPin()` ikinci günlükte `false` döner ve satır `Kapalı` yazar. `hasPin()` iki günlükte de `true` döner, çünkü ikinci günlük yalnızca PIN ile açılır.

`role_access_test.dart` izin listesidir: `lib` altında her dosyanın içe aktarabileceği oturum dosyaları, `session.dart`'ın sunduğu bütün adlar ve her açık türün üyeleri sabittir. Oturum dosyalarını başka bir dosya dışa aktaramaz, oturum klasöründe `mixin`, `with` ve `extension` kullanılmaz, ekran klasörlerinde `dynamic` yazılmaz. Yeni bir ad ya da üye testi düşürür. Test kazara eklemeyi yakalar, bilerek dolanmayı inceleme yakalar. Bilinen yollar testin başındadır. Listeye eklemeden önce iki günlükte aynı tür yanıtı verdiğine bakılır.

## Kilitlenme

- Seçenekler: hemen (varsayılan), 1 dakika, 5 dakika. Süre arka plana geçince başlar.
- Ayar cihaz düzeyindedir (`settings/lock_timeout`), çünkü kilitliyken okunur. Günlük başına ayrı değer iki günlüğü birbirinden ayırırdı. Okunamazsa `hemen` geçerlidir.
- Süreyi platform tutar, uyku dahil ve değiştirilemeyen saatle: Android `elapsedRealtime`, iOS `CLOCK_MONOTONIC_RAW`. Süre 2 saniye içinde öğrenilemezse uygulama kilitlenir.
- Platform ilk arka plana geçişi saklar ve Dart sorunca unutur. Uygulama karar verilmeden yeniden arka plana geçse de her yanıt sırayla değerlendirilir, hiçbiri atılmaz.
- Kilitlenince kasa oturumu ve anahtar baytları hemen sıfırlanır, veritabanı ve onu çalıştıran isolate kapanır. Isolate'e giden anahtar kopyası veritabanı açılınca orada sıfırlanır. O anda süren kayıt ya bütün olarak yazılır ya da hiç yazılmaz.
- PIN yoksa kilit yoktur, örtü yine vardır.

| Olay | Flutter durumu | Sonuç |
| --- | --- | --- |
| Face ID, izin sorusu, bildirim perdesi, denetim merkezi | `inactive` | Yalnızca örtü |
| Ana ekrana ya da başka uygulamaya geçiş, ekranın kapanması | `paused` | Örtü ve kilit süresi |
| Android'de tam ekran sistem penceresi (dosya seçici, paylaşım) | `paused` | Örtü ve kilit süresi |

Son satır yedek ve CSV görevini etkiler: `hemen` seçiliyken dosya seçici açılınca günlük kilitlenir.

## Önizleme

- iOS: `sceneWillResignActive` anında düz arka plan renginde bir pencere her şeyin üstüne gelir. Arka planda klavye de kapatılır.
- Android: `FLAG_SECURE` hep açıktır. Son uygulamalarda boş görünüm verir, ekran görüntüsünü ve yansıtmayı da engeller. **Karar bekliyor:** `setRecentsScreenshotEnabled(false)` yalnızca önizlemeyi gizler ve ekran görüntüsüne izin verir, ama Android 13 (API 33) ister. Eski sürümlerde `FLAG_SECURE` yine gerekir.
- İki platformda da Flutter örtüsü, dönüşte oturum karar verene kadar kalır.
- iOS penceresi kendiliğinden kalkmaz. Flutter'a sorar (`regula/native_cover`, `mayUncover`), Flutter kararı verip o kareyi ve iki kare daha çizdikten sonra `true` der. Başka yanıtta 0,1 sn, yanıt gelmezse 2 sn sonra yeniden sorar. Bu sürede örtü kalır.
- **Yedek ve CSV görevi için, denenmedi:** iOS'ta dosya seçici ya da paylaşım sayfası Flutter'ın üstünde açıkken arka plana gidip dönülünce örtü takılabilir. Flutter o sırada `resumed` olmaz ya da kare çizmezse `mayUncover` `true` demez ve iOS penceresi kalkmaz. Kod okunarak bulundu (`privacy_cover.dart`, `_mayUncover`). Adımlar `docs/device-test.md` içindedir.
- Örtü her günlükte aynıdır ve metin taşımaz.

## Dosyalar

`diary/0.db`, `diary/1.db` ve anahtarları `diary/0.key`, `diary/1.key`. Ad, kasadaki rastgele yuva numarasıdır.

- Hepsi ilk açılışta oluşur, ikinci PIN kurulmasa da. Dosya sayısı herkeste aynıdır.
- İki dosya da oluşunca `settings/diaries_made` işareti yazılır. İşaret cihaz düzeyindedir, herkeste vardır ve ikinci PIN hakkında bir şey söylemez. Günlük klasörü kaybolsa da kalsın diye onun dışındadır.
- İşaretten sonra eksik ya da boş (0 bayt) dosya yeniden oluşturulmaz. O günlüğün PIN'i `damaged` hatası verir, iki günlükte de aynı biçimde. Öteki günlük açılmaya devam eder ve kayıptan söz etmez. Silme bu kurala takılmaz, `erasing` işareti önce gelir.
- **Bilinen sınır:** `diaries_made` işareti günlük dosyalarıyla birlikte kaybolursa (işaret ve dosya, ya da `settings` ve `diary` klasörleri) hata çıkmaz, sessizce boş günlük kurulur. Bunun için iki ayrı kayıp gerekir. İşaret olmadan bu durum ilk kurulumdan ayırt edilemez.
- **Bilinen sınır, iOS:** `diary` klasörü ve kasanın kurulum işareti birlikte kaybolursa `KeyVault.prepare` kasayı önceki kurulumdan kalma sayar, siler ve yenisini kurar. Uygulama PIN'siz ve boş açılır. Kasa bunu yeniden kurulumdan ayırt edemez, bu yüzden davranış değişmedi (`docs/key-vault.md`, iOS ilk açılış).
- **Karar bekliyor:** aynı kayıpta `settings/diaries_made` duruyorsa durum ayırt edilebilir. Uygulama silinince o da silinir, yani varlığı yeniden kurulum olmadığını gösterir. Yokluğu bir şey göstermez. Oturum, kasa varken bu işareti de `appDataExists` sayarsa kasa kalır, PIN sorulur, sonra `damaged` hatası gelir. Kasa yokken saymamalıdır: işaret başka bir telefondan gelmişse açılış kalıcı olarak `missing` verirdi. Günlük geri gelmez, bu yüzden kurtarma yolu kararıyla birlikte ele alınmalıdır.
- **Karar bekliyor:** kaybolan günlük için kurtarma yolu. Bugün yalnızca hata ve yeniden deneme vardır. "Baştan başla" seçeneği ekran görevinin işidir.
- `appDataExists`: `diary` klasöründe herhangi bir şey varsa `true`. Klasör listelenerek bakılır, çünkü `existsSync` okuma hatasında da "yok" der ve iOS'ta kasa silinebilirdi. Listeleme hatası açılışı durdurur.
- İkinci günlük konu seçilmemiş varsayılan etiketlerle kurulur. Asıl günlüğün konuları kopyalanmaz, bu bilgi sızdırırdı. Karşılama da gösterilmez, PIN'den hemen sonra gelen karşılama ikinci günlüğü belli ederdi.

## Tüm verileri sil

- `eraseData()` açık günlüğü siler, anahtarını yeniler ve boş olarak yeniden açar. İkinci günlükte başka hiçbir dosyaya ve kasaya dokunmaz.
- Asıl günlükte iki günlük de silinir. Onay ekranındaki sayılar yalnızca açık günlüğü sayar. İki günlüğün toplamı ya da ikinci günlükten söz eden bir metin gösterilmez.
- Kilit süresi ve yetki kalır. Hatırlatma iki günlükte de kapanır, bekleyen bildirim kalmaz (`docs/notifications.md`).
- Silme `erasing` dosyasına yazılınca kesinleşir. Uygulama yarıda kapanırsa sonraki açılış dosyaları siler ve bildirimleri iptal eder, ilgili günlük açılınca boş hâli kurulur.
- `erasing` içeriği tanınmıyorsa (boş dosya dahil) açılış `damaged` hatası verir. Bir silmeye karar verilmiştir ama hangisi olduğu bilinmez, silinmesi istenen günlük gösterilmemelidir. Dosya önce ikinci adla yazılıp adı değiştirildiği için bu durum beklenmez. Kurtarma yolu, kaybolan günlükle aynı karara bağlıdır.
- Önce `n.key`, sonra adı `n.db` ile başlayan her dosya (`-journal`, `-wal`, `-shm`) silinir.

## Silmede anahtar

**Karar (23 Aralık 2026):** PIN iki günlükte de kalır, silmede günlüğün anahtarı yenilenir.

Kod: `sealed_keys.dart`. Her veritabanının rastgele bir anahtarı vardır. `diary/n.key` içinde, kasadaki günlük anahtarından türetilen anahtarla mühürlü durur (73 bayt: sürüm, nonce, mühürlü anahtar. Yuva numarası ek veridir). Yalnızca libsodium çağrılır.

- Yeni veritabanı her zaman yeni anahtarla kurulur. Silme dışında hiçbir işlem anahtarı değiştirmez.
- Kasa kaydı, biyometri kaydı ve sayaç silmede hiç yazılmaz. Biyometri penceresi açılmaz, PIN türetmesi yapılmaz.
- Asıl günlük ötekinin kasadaki anahtarını bildiği için onun `n.key` dosyasını da açar ve yeniler. İkinci günlükten silme öteki dosyalara dokunmaz.
- Kayıp, bozuk ya da öteki yuvaya ait `n.key` `damaged` verir ve yenisi üretilmez. Bu dosya kaybolursa günlük de kaybolur, tıpkı `n.db` gibi.

### Sıra ve yarıda kalma

Silme: işaret yazılır, veritabanı kapanır, bildirimler iptal edilir, `n.key` silinir, `n.db*` silinir, yeni `n.key` yazılır (`n.key.new`, sonra ad değişimi), yeni `n.db` kurulur, işaret kalkar.

| Durduğu yer | Sonraki açılış |
| --- | --- |
| İşaret adını almadan önce | Silmeye karar verilmemiştir, günlük eski anahtarıyla açılır |
| İşaretten sonra, yeni günlük hazır olana kadar her yer | Kalan her şey silinir, günlük yeni bir anahtarla boş kurulur |
| Günlüklerden biri hazır, öteki değil | Hazır olan kalır, öteki silinir ve kurulur |
| Yalnızca `r` kaldı | Günlük hazırdır, bildirimler iptal edilir |

İşaret, yeni anahtar ve yeni günlük hazır olmadan kalkmaz. Bu yüzden yeni günlük eski anahtarla kurulmaz ve eski günlük yeni anahtarla açılmaya çalışılmaz.

### Silmeden sonra kim neyi açabilir

| Elindeki | Sonuç |
| --- | --- |
| Eski `n.db` kopyası, telefon ve kasayı açan yol | Açılmaz |
| Eski `n.db` kopyası, bugünkü `n.key` ve kasadaki anahtar | Açılmaz |
| Eski `n.db` **ve** eski `n.key` kopyası, telefon ve kasayı açan yol | **Açılır.** Kasadaki anahtar değişmedi. Bu kişi silmeden önce de açabilirdi. |
| Yukarıdaki iki kopya, telefon (kasa) yok | Açılmaz, PIN bilinse de |
| Yukarıdaki iki kopya ve telefon, PIN kurulu ama kasayı açan yol yok | Uygulamadan açılmaz. Ele geçirilmiş cihazda kısa PIN denemeyle bulunabilir (`docs/key-vault.md`, Korunmayanlar). |

Kasayı açan yol:

- **PIN kurulu değilse yalnızca telefon yeter.** Kasa bir şey sormadan açılır.
- PIN kuruluysa o günlüğün PIN'i.
- Biyometri açıksa asıl günlük için biyometri de yeter. Silme biyometri kaydını ve kasadaki anahtarı değiştirmez.
- Asıl günlüğün kasa içeriği iki günlüğün de anahtarını taşır. Onu açan, ikinci günlüğün eski iki kopyasını da çözebilir.

**Bilinen sınır:** dosya silmek flash bellekteki eski sayfaları hemen yok etmez. Eskiden kalan her veritabanı sayfası kasadaki anahtarla çözülebilirdi. Şimdi önce eski `n.key` dosyasının da bulunması gerekir. Bu dosya tek bloktur ve ilk silinendir. Dosyanın üstüne yazılmaz: flash bellek yeni veriyi başka yere koyar, bu yüzden güvence vermezdi. Bu bir iyileşmedir, donanımın garanti ettiği bir silme değildir. Ekran metni "kurtarılamaz" gibi kesin söz vermemelidir.

### Reddedilen yollar

| Yol | Neden olmadı |
| --- | --- |
| Kasadaki anahtarı yenilemek | Asıl yuva iki anahtarı da taşır. İkinci günlük asıl yuvayı açamaz, oradaki kopya eskir ve asıl günlükten ikinci PIN kurmak ya da silmek bozulur. Asıl günlük de ikinci PIN'i bilmediği için o yuvayı yeniden saramaz. Biyometri kaydı eskir, yenilemek pencere açar. |
| Asıl yuvadan öteki günlüğün anahtarını çıkarmak | Kayıt biçimi değişir. Asıl günlük ötekini silemez, ikinci PIN'i sonradan kuramaz ve değiştiremez. |
| Yeni anahtarı asıl günlüğe açık anahtarla şifreleyip bırakmak | Kayıt biçimi büyür, iki yuva birbirinden ayrılır, biyometri kaydı yine eskir. |
| Mühürlü anahtarı Keychain ve Keystore'da tutmak | Bugünkü yerel kodla kasa kaydıyla aynı anahtara bağlı olurdu, silme güvencesi artmazdı. iOS'ta uygulama silinince de kalırdı. |
| Günlük başına ayrı Keystore anahtarı | Donanım anahtarı silinebildiği için daha güçlü olabilir. İki platformda yerel kod ister, ayrı görevdir. |

### Eski kurulumlar

Yayınlanmış sürüm yoktur, geçiş yazılmadı. Bu düzenden önce kurulmuş bir geliştirme cihazında `n.key` yoktur ve günlük `damaged` hatası verir. Uygulama silinip yeniden kurulmalıdır.

## Ayar ekranı için kurallar

- `biometricState()` cihazın gerçek durumunu verir. Biyometri asıl günlükte açıksa ikinci günlükte de `enabled` döner. Ekran değeri olduğu gibi gösterir, "bu günlükte açık değil" gibi bir metin yazmaz.
- İkinci günlükte biyometri kapatılınca hiçbir şey değişmez ve durum `enabled` kalır. Açma `unavailable`, PIN kaldırma `ChangeNotAccepted` döner. Ekran iki günlükte de aynı genel metni kullanır (`docs/key-vault.md`).

## Klavye

`RegulaTextField` öğrenmeyi kapatır (`enableIMEPersonalizedLearning: false`). Bu yalnızca Android'de çalışır ve klavye uygulamasının isteğe uymasına bağlıdır. iOS'ta böyle bir ayar yoktur. Orada yalnızca öneri ve düzeltmeyi kapatmak mümkündür, bu da not yazmayı zorlaştırır. **Bilinen sınır:** iOS klavyesi not alanında yazılan kelimeleri öğrenebilir. Öğrendiği kelimeler iki günlükte de önerilir.

## Pano

Uygulama panoya bir şey yazmaz. Kullanıcının metin alanından kendi kopyaladığı metin kilitlenince silinmez.

## Bildirim ve widget için kural

Bildirim: `docs/notifications.md`. Widget henüz yok, eklendiğinde bu kurallar onun için de geçerlidir.

- Veritabanını, anahtarı ve oturumu okumazlar. Bildirim metni sabittir ve günlük bilgisi taşımaz.
- Widget'a bilgiyi yalnızca açık asıl günlük yazabilir. İkinci günlük açıkken widget değişmez, silinmez ve yenilenmez, çünkü her fark iki günlüğü bağlar.
- İkinci PIN kuruluysa widget döngü bilgisi göstermez. Yoksa ikinci günlük boşken widget gerçek bilgiyi gösterirdi.
- Kilitliyken içerik göstermezler.
- Dokununca uygulama açılır ve kilit geçerlidir.

## Kalan farklar

- Dosya boyu ve değişme tarihi: dolu günlük büyüktür. Dosyalara erişebilen biri görür.
- İkinci PIN kaldırılıp yeniden kurulursa ikinci günlük eski içeriğiyle açılır.
- Silme süresi: asıl günlükten silme yaklaşık %45 uzun sürer (ortanca 15,5 ms ve 10,7 ms, bu makinede, zayıf Argon2id ayarıyla. Silmede türetme yoktur), çünkü iki günlüğü yeniden kurar. Anahtar yenilemeden önce de aynıydı. Telefonda ölçülmedi. Giderilmesi ayrı görevdir.
- Kilit süresi, hatırlatma ve yetki ortaktır, ikinci günlükten değiştirilen süre asıl günlükte de geçerlidir.
- Uygulama güncellemesinden sonraki ilk açılışta yeni etiketler yazılır, o açılış biraz uzun sürer. İki günlükte aynıdır.
- Kaybolan dosya: dosyalara erişebilen biri birini silerse o PIN'in hatası, PIN'in bir günlüğe ait olduğunu gösterir. PIN'i zaten bilmesi gerekir.

## Bellekte kalanlar

- Anahtar `PRAGMA key` için onaltılık metne çevrilir. Dart metni sıfırlanamaz, veritabanı isolate'inin belleğinde kalır. Isolate veritabanı kapanınca biter (VM servisiyle bakıldı: açıkken 1, kapanınca 0 isolate).
- SQLite şifreleme katmanı günlük açıkken anahtarı kendi belleğinde tutar.
- Çöp toplayıcının taşıdığı kopyalara ulaşılamaz.
