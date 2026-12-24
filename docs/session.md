# Günlük oturumu

Kod: `lib/services/session`, `lib/app/{app,router,session_scope,privacy_cover}.dart`. Yerel katman: `AppShell.swift`, `SceneDelegate.swift`, `AppShell.kt`, `MainActivity.kt`. Kasa: `docs/key-vault.md`.

## Durumlar

| `sessionProvider` | Anlamı | Yol listesi |
| --- | --- | --- |
| `SessionStarting` | Uygulama açılıyor | `waitingRoutesProvider` |
| `SessionLocked` | Kilitli. PIN varsa her açılış böyle başlar. | `lockedRoutesProvider` |
| `SessionOpen` | Günlük açık. `afterErasing`, silme ya da baştan başlama yeni bittiyse `true`. | `diaryRoutesProvider` |
| `SessionErasing` | Onaylanan silme sürüyor. PIN ve biyometri istenmez, denense de çalışmaz. | `waitingRoutesProvider` |
| `SessionFailed` | Açılış ya da silme olmadı, nedeni `problem` | `waitingRoutesProvider` |

Kilit ekranı `lockControlsProvider` kullanır: `unlockWithPin`, `unlockWithBiometrics`, `biometricState`, `remainingWait`, `startOver`. `SessionFailed` ekranı aynı arayüzün `retry()` işlemini, `damaged` için ayrıca `startOver()` işlemini çağırır. Uygulama arka plandan dönünce de yeniden denenir. Kilit ekranı biyometriyi sormadan önce `lifecycleControlsProvider.appReturned()` sonucunu bekler: dönüşteki kilitleme kararı, ondan önce başlamış bir açmayı yarıda keser. PIN ekranları da aynı sonucu bekler, reddedilen PIN'in görülüp görülmediğini böyle anlar. Bu arayüzü uygulama örtüsü ve bu ekranlar dışında kimse kullanmaz.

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

Oturum bunu söylemez. Ekranlar `lib/services/session` içinden yalnızca `session.dart` dosyasını içe aktarır. Kasa, dosyalar ve denetleyici `session_controller.dart` içinde kalır. Gizlilik ve ayar ekranları `privacyControlsProvider` kullanır, örneğin `hasOtherPin()` ikinci günlükte `false` döner. Ayarlar bunu sormaz ve satırda durum yazmaz (`docs/settings.md`). `hasPin()` iki günlükte de `true` döner, çünkü ikinci günlük yalnızca PIN ile açılır.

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
- İşaretten sonra eksik ya da boş (0 ya da 1 bayt, SQLite ikisini de yeni veritabanı sayar) dosya kendiliğinden yeniden oluşturulmaz. O günlüğün PIN'i `damaged` hatası verir, iki günlükte de aynı biçimde. Öteki günlük açılmaya devam eder ve kayıptan söz etmez. Silme bu kurala takılmaz, `erasing` işareti önce gelir. Çıkış yolu: Baştan başlama.
- Dosyanın yokluğu klasör listelenerek anlaşılır. Klasör okunamıyorsa sonuç `storage` olur, `damaged` olmaz, ve baştan başlama çalışmaz.
- **Bilinen sınır:** `diaries_made` işareti günlük dosyalarıyla birlikte kaybolursa (işaret ve dosya, ya da `settings` ve `diary` klasörleri) hata çıkmaz, sessizce boş günlük kurulur. Bunun için iki ayrı kayıp gerekir. İşaret olmadan bu durum ilk kurulumdan ayırt edilemez.
- **Bilinen sınır, iOS:** `diary` klasörü, `diaries_made` ve kasanın kurulum işareti birlikte kaybolursa `KeyVault.prepare` kasayı önceki kurulumdan kalma sayar, siler ve yenisini kurar. Uygulama PIN'siz ve boş açılır. Kasa bunu yeniden kurulumdan ayırt edemez (`docs/key-vault.md`, iOS ilk açılış).
- `diaries_made` duruyorsa ayırt edilir: uygulama silinince o da silinir, yani kasanın yanında varlığı yeniden kurulum olmadığını gösterir. Oturum o zaman `appDataExists` değerini `true` verir. Kasa ve PIN kalır, sonra `damaged` gelir ve baştan başlanır. Kasa yokken işaret sayılmaz: başka bir telefondan gelmiş olabilir ve açılış kalıcı olarak `missing` verirdi.
- `appDataExists`: `diary` klasöründe herhangi bir şey varsa `true`. Klasör listelenerek bakılır, çünkü `existsSync` okuma hatasında da "yok" der ve iOS'ta kasa silinebilirdi. Listeleme hatası açılışı durdurur.
- İkinci günlük konu seçilmemiş varsayılan etiketlerle kurulur. Asıl günlüğün konuları kopyalanmaz, bu bilgi sızdırırdı. Karşılama da gösterilmez, PIN'den hemen sonra gelen karşılama ikinci günlüğü belli ederdi.

## Tüm verileri sil

- `eraseData()` açık günlüğü siler, anahtarını yeniler ve boş olarak yeniden açar. İkinci günlükte başka hiçbir dosyaya ve kasaya dokunmaz.
- Asıl günlükte iki günlük de silinir. Onay ekranındaki sayılar yalnızca açık günlüğü sayar. İki günlüğün toplamı ya da ikinci günlükten söz eden bir metin gösterilmez.
- Kilit süresi ve yetki kalır. Hatırlatma iki günlükte de kapanır, bekleyen bildirim kalmaz (`docs/notifications.md`).
- Silme `erasing` dosyasına yazılınca kesinleşir. Uygulama yarıda kapanırsa sonraki açılış dosyaları siler ve bildirimleri iptal eder, ilgili günlük açılınca boş hâli kurulur.
- `erasing` içeriği tanınmıyorsa (`v` ile başlayan dışında, boş dosya ve metin olmayan baytlar dahil) uygulama kilitli başlar ve her PIN `damaged` verir. PIN yoksa açılış `SessionFailed(damaged)` olur. Bir silmeye karar verilmiştir ama hangisi olduğu bilinmez, silinmesi istenen günlük gösterilmemelidir. Dosya önce ikinci adla yazılıp adı değiştirildiği için bu durum beklenmez. Çıkış yolu: Baştan başlama.
- Önce `n.key`, sonra adı `n.db` ile başlayan her dosya (`-journal`, `-wal`, `-shm`) silinir.

## Baştan başlama

**Karar (23 Aralık 2026):** kaybolan ya da bozulan günlüğün yerine, kullanıcı onaylayınca boş günlük kurulur.

`LockControls.startOver([pin])`. PIN kilit ekranındaki gibi sınanır ve aynı sayaca yazılır. PIN kurulu değilse `pin` verilmez. PIN kuruluyken verilmezse hiçbir şey olmaz. Biyometri yetmez. Ekran bu yolu yalnızca `damaged` için gösterir ve önce onay ister.

| Durum | Sonuç | Sonraki durum |
| --- | --- | --- |
| Kilitli, günlük bozuk ya da kayıp, PIN doğru | `UnlockDone` | `SessionOpen`, `afterErasing: true` |
| `SessionFailed(damaged)`, PIN yok | `UnlockDone` | `SessionOpen`, `afterErasing: true` |
| `SessionFailed(damaged)`, PIN kurulu, `startOver()` | `UnlockInterrupted` | Değişmez, `retry()` kilit ekranına götürür |
| Günlük açılıyor (sağlam ya da arada geri gelmiş) | `UnlockDone`, dosyaya dokunulmaz | `SessionOpen`, `afterErasing: false` |
| PIN yanlış, bekleme sürüyor | `UnlockWrongPin`, `UnlockMustWait` | Değişmez |
| `newerVersion`, `storage`, `deviceLocked` | `UnlockFailed`, dosyaya dokunulmaz | Aynı, `SessionFailed` ise yeni nedenle |
| Kasanın kendisi bozuk | `UnlockFailed(damaged)`, dosyaya dokunulmaz | Değişmez |
| Günlük zaten açık, silme sürüyor, arada kilitlendi | `UnlockInterrupted` | Değişmez |

Hangi kayıpta ne olur:

| `diaries_made` | `n.db` | `n.key` | PIN'in yanıtı |
| --- | --- | --- | --- |
| Var | Yok ya da boş | Herhangi | `damaged` |
| Herhangi | Var | Yok ya da bozuk | `damaged` |
| Herhangi | Var | Yeni sürümün | `newerVersion` |
| Herhangi | Bozuk | Sağlam | `damaged` |
| Yok | Yok ya da boş | Herhangi | Sessizce boş günlük, yukarıdaki bilinen sınır |

- Silme kararı önceki hatadan değil, o anda yeniden yapılan açma denemesinin `damaged` sonucundan doğar. Açılan günlük bu yoldan silinmez. Tek istisna tanınmayan `erasing` işaretidir (aşağıda): orada silmeye önceden karar verilmiştir ve sağlam günlükler de boşaltılır.
- Bozuk sayılanlar: SQLite'ın veritabanı saymadığı (`SQLITE_NOTADB`) ya da bozuk bulduğu (`SQLITE_CORRUPT`, örneğin kesilmiş) dosya, 16 bayttan kısa dosya ve açılmayan `n.key`. 2-15 baytlık dosya `diaries_made` olmasa da `damaged` verir, sessizce yeniden kurulmaz.
- Sıra silmeyle aynıdır: `erasing` işareti yalnızca bu yuvayla yazılır, `n.key`, sonra `n.db*` silinir, yenileri kurulur, işaret kalkar. İşaretten önce duran uygulama eski `damaged` hâline, sonra duran boş günlüğe döner.
- Öteki günlüğün dosyalarına, kasadaki anahtarlara, hatırlatmaya ve kilit süresine dokunulmaz. Dosyalar ikisi için de kaybolduysa her PIN kendi günlüğünü kurar.
- Bozuk dosya kenarda saklanmaz, orada sağlık verisi kalırdı.
- Karşılama açılmaz. İkinci günlükte PIN'den hemen sonra gelen karşılama onu belli ederdi, iki günlük aynı davranmalıdır.
- **Tanınmayan `erasing`:** karar verilmiş silme tamamlanır. Hangi PIN ile başlanırsa başlansın iki günlük de boşaltılır ve hatırlatma kapanır. İkinci günlükten yalnızca o günlük silinmek istenmişse asıl günlük de gider. İşaretten bunu öğrenmek mümkün değildir.
- Silmeden önce yeni sürüm izi aranır: iki `n.key` dosyasının sürüm baytı ve PIN'in anahtarını bildiği günlüklerin `user_version` değeri. Biri yeniyse `newerVersion`, biri şu an okunamıyorsa `storage` döner ve hiçbir şey silinmez.
- **Bilinen sınır:** ikinci günlük asıl günlüğün `user_version` değerini okuyamaz, anahtarı yoktur. Asıl günlüğün veritabanı yeni sürümden, iki `n.key` ve işaret eski biçimdeyse ikinci günlükten baştan başlamak onu siler. Bu yüzden veritabanı sürümünü yükselten her sürüm, yazdığı işaretin başına da `v` koymalıdır.
- **Bilinen fark:** tanınmayan işarette asıl günlük iki `.db` ve iki `.key` kurar. İkinci günlük yalnızca kendi çiftini kurar, asılınki onun ilk açılışında kurulur ve `erasing` o zamana kadar kalır. Asıl günlükte işlem bu yüzden daha uzun sürer, `Tüm verileri sil` gibi. Dosyalara erişen ya da süreyi ölçen biri görür, ekran göstermez.
- **Bilinen sınır:** ilk sayfası sağlam, sonraki sayfaları bozuk dosya açılır ve okurken hata verir. Baştan başlama buna dokunmaz, `Tüm verileri sil` çalışır.
- **Bilinen sınır:** kasa bozuk ya da kayıpsa (`damaged`, `keyMissing`) çıkış yolu yoktur. PIN sınanamaz.
- **Bilinen sınır:** ikinci PIN kurulu değilken öteki günlüğün dosyası kaybolursa kimse fark etmez. Sonra kurulan ikinci PIN ilk açılışta `damaged` verir ve onunla baştan başlanır.
- `SessionFailed(damaged)` sırasında PIN kurulu olabilir: `eraseData` başarısız olmuşsa. `startOver()` o zaman `UnlockInterrupted` döner ve hiçbir şey yapmaz. Ekran `retry()` çağırır, kilit ekranı gelir.

### Yeni sürümün dosyaları

Eski uygulama, yeni sürümün yazdığını bozuk sayıp silmemelidir. Yanıt `newerVersion` olur.

| Dosya | Yeni sürüm sayılan | Bozuk sayılan |
| --- | --- | --- |
| `n.key` | İlk bayt 1'den büyük, boy ne olursa olsun | İlk bayt 0, boş, yanlış boy, açılmayan |
| `n.db` | `user_version` daha büyük | Yukarıdaki liste |
| `erasing` | `v` ile başlayan | Aşağıdaki biçime uymayan her şey, boş dosya dahil |

Bugünkü işaret: `0`, `1`, `01`, `10`, `00`, `11`, isteğe bağlı `r`, ya da yalnızca `r`. Bugünkü sürüm `v` yazmaz. Sonraki her biçim `v` ile başlamalıdır.

**Bilinen sınır:** ilk baytı rastgele 1'den büyük bir değere bozulan `n.key` de yeni sürüm sayılır, o günlükte baştan başlanamaz. Sağlam günlüğü silmemek için böyle seçildi.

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
- Biyometri iki günlükten de kapanır ve durum `available` olur. İkinci günlükte açma `unavailable`, PIN kaldırma `ChangeNotAccepted` döner. Ekran iki günlükte de aynı genel metni kullanır (`docs/key-vault.md`).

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
