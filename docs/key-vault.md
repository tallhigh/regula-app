# Anahtar kasası

Kod: `lib/services/key_vault`. Yerel katman: `ios/Runner/KeyVaultStore.swift`, `KeyVaultStore.kt`. Erişim sınıfları: `docs/security.md`. Cihaz denemeleri: `docs/device-test.md`.

## Kayıtlar

| Ad | İçerik | Boy |
| --- | --- | --- |
| `vault` | PIN var mı, 32 baytlık cihaz sırrı, iki yuva | Sabit |
| `attempts` | Yanlış deneme sayısı ve son denemenin zamanı | Sabit |
| `bio` ya da `bio2` | Yalnızca biyometri açıksa: asıl yuvanın içeriği | Sabit |

Biyometri kaydı yenilenirken yeni kayıt boş olan ada yazılır, eskisi ancak yazma bitince silinir. Vazgeçme ya da hata eskisini bozmaz. Android'de her adın kendi Keystore anahtarı vardır.

İki kayıt şu durumlarda kalır: eskisi silinemezse, ya da yeni kayıt yazıldıktan sonra eskisi silinmeden süreç ölürse. İkisi de aynı kasayı açar. En yenisi okunur. Sonraki yazma eski olanın yerine geçer ve ötekini siler. Silme iki adı da dener, hatayı sonra bildirir.

Android'de yeni kayıt yazılırken süreç ölürse yarım dosya kalabilir. Android 7-10 (API 24-29) `AtomicFile`, önceki hâli olmayan dosyayı doğrudan asıl adına yazar. Android 11'den (API 30) başlayarak önce `.new` dosyasına yazar, sonra adını değiştirir (AOSP kaynağından okundu, bu sürümlerde cihazda denenmedi). Bu yüzden yalnızca boyu tam olan kayıt seçilir, yarım kalan bir sonraki okumada ya da yazmada silinir. Boyu tam ama içeriği bozuk olan, açılamadığı anda silinir. Varsa öteki kayıt sonraki denemede okunur.

Yuva: sürüm, Argon2id alanları (sürüm, paralellik, tur, bellek), tuz, nonce, sarılı içerik, not. İçerik: rol, günlük anahtarı (32 bayt) ve 32 bayt daha. Bu son alan asıl günlükte öteki günlüğün anahtarı, ötekinde rastgele bayttır. Not, yuvanın kendi günlük anahtarıyla mühürlüdür: ikinci PIN durumu, oturum damgası, tuz ve doğrulayıcı. Ayrıntılı düzen `vault_record.dart` içindedir.

## Sarma

- PIN varken: `HKDF-SHA256(tuz = cihaz sırrı, Argon2id(PIN, yuva tuzu))`.
- PIN yokken: `HKDF-SHA256(cihaz sırrı)`.
- Kullanılmayan yuva: saklanmayan rastgele anahtar.
- Şifre: XChaCha20-Poly1305. Yuva sırası, ayarlar ve tuz ek veridir.

PIN kurma, değiştirme ve kaldırma aynı içeriği yeniden sarar. İçerikteki günlük anahtarları kasanın ömrü boyunca değişmez.

Günlük anahtarı veritabanını doğrudan açmaz. Veritabanının anahtarı günlük dosyasının yanında, bu anahtarla mühürlü durur (`diary/n.key`). `Tüm verileri sil` yalnızca onu yeniler, kasaya yazmaz. Tasarım ve sınırlar: `docs/session.md`, Silmede anahtar.

## İki günlük

- İki yuva ilk açılışta kurulur. Hangisinin asıl olduğu rastgeledir ve yalnızca sarılı içerikte yazar.
- Her PIN denemesi iki türetme yapar, ilk açılanda durmaz. Sayaç tektir.
- Asıl günlük öteki günlüğün anahtarını bilir. Böylece ikinci PIN sonradan kurulur, anahtar değişmez.
- PIN'i değiştiren ya da kaldıran işlem açık günlüğün şimdiki PIN'ini de ister. İkinci PIN ilk kez kurulurken istenmez.
- Yeni PIN öteki yuvayı açıyorsa kabul edilmez. Sonuç `ChangeNotAccepted` olur, neden bildirilmez. Kendi PIN'ini yeniden vermek de aynı sonucu ve aynı sayacı verir.
- İkinci günlükten "ikinci PIN" kurmak, değiştirmek ve kaldırmak asıl günlüktekiyle aynı sonucu, türetme sayısını ve yazmayı verir. Durum o yuvanın notunda durur, asıl yuvaya dokunulmaz.
- PIN kaldırılınca ikinci PIN ve biyometri de kalkar. Önce kasa yazılır, sonra biyometri silinir. Silinemezse kayıt PIN yokken açmaz ve ilk PIN kurulurken silinir.
- Her oturum yuva notundaki damgayı taşır. Asıl günlük PIN'i kaldırınca ya da ikinci PIN'i değiştirince damga yenilenir, eski ikinci oturum `staleSession` alır ve kasayı değiştiremez.

## Bekleme

5. yanlıştan sonra 30 sn, sonra 1, 5 ve 15 dk. Kilit ekranı ve PIN değiştirme işlemleri aynı sayacı kullanır. Sayaç, PIN sınanmadan önce yazılır. Süre duvar saatiyle değil, cihaz açılışından beri geçen süreyle ölçülür, saati değiştirmek etkisizdir. Cihaz yeniden başladıysa yalnızca açılıştan beri geçen süre sayılır, yani bekleme kısalmaz ama uzayabilir. Uygulama uzun süre sonra, uptime eski değere yeniden ulaştığı anda açılırsa bitmiş bir bekleme bir kez daha görünebilir.

PIN değiştirirken sınanan her yeni PIN sayılır: değişiklik başarılı olsa da, kasa yazılamasa da, işlem sürerken oturum kapansa da. Yalnızca reddedilen sayılsaydı, ikinci günlüğün PIN'ini bilen biri başarılı değişikliklerle beklemeden arama yapardı. Yarıda kalan işlem de tahminin doğru olup olmadığını belli eder. Yalnızca PIN'in hiç sınanamadığı hata (türetme çalışmadı) sayılmaz.

Sayacı yalnızca kilit ekranındaki doğru PIN sıfırlar. **Biyometriyle açmak sıfırlamaz**, sayaca bakmaz da: bekleme sürerken de açar. Zaman geçmesi de sıfırlamaz. Bu yüzden hep biyometriyle açan kullanıcıda PIN değişiklikleri birikir: arada aylar olsa da 5. değişiklikten sonra 30 saniye, sonra 1, 5 ve 15 dakika bekler. Bekleme yalnızca sonraki PIN işlemini etkiler. Bir kez PIN ile açmak sayacı sıfırlar.

**Karar bekliyor:** bu birikimi azaltmak.

Çizelge: sıfırdan başlayan 5 deneme beklemesizdir, 6. deneme 30 sn, 7. 1,5 dk, 8. 6,5 dk, 9. 21,5 dk sonra yapılır. Birikmiş sayaçta (8 ve üstü) her denemeden sonra 15 dakika beklenir. Aşağıda iki saldırgan ayrılır: telefon hep elinde olan ve günde bir kez, 15 dakikadan kısa süre erişen. Süreler 10.000 olasılıklı 4 haneli PIN'i bulmanın ortalamasıdır.

| Seçenek | Hep biyometri kullanan kişi | Telefon hep elinde | Günde bir kısa erişim |
| --- | --- | --- | --- |
| Bugünkü davranış | 5. değişiklikten sonra bekler | Günde 96 deneme, yaklaşık 52 gün | Günde 1 deneme, yaklaşık 5000 gün |
| 24 saat denemesiz geçince sıfırlanır | Seyrek değişiklikte beklemez | Değişmez, 24 saat beklemek 8 deneme için 96 denemeden vazgeçmektir | Beklemesiz 5 denemeyle yaklaşık 1000 gün, 6,5 dakikada 8 denemeyle yaklaşık 625 gün |
| 7 gün denemesiz geçince sıfırlanır | Ayda bir değişiklikte beklemez, haftada birden sık değişiklikte birikir | Değişmez | Her gün deneyen sıfırlanma görmez, yaklaşık 5000 gün. Haftada bir 8 deneme yapan yaklaşık 4375 gün, 5 deneme yapan yaklaşık 7000 gün |
| Biyometriyle açmak sıfırlar | Beklemez | Yalnızca parmağı ya da yüzü kayıtlı biri veya zorlanan kullanıcı üzerinden: her açışta beklemesiz 5 deneme. Günlüğü zaten görür, PIN'i öğrenirse biyometri kapatılınca da girer | Aynı |
| Başarılı PIN değişikliği sıfırlar | Beklemez | İkinci günlüğün PIN'ini bilen biri asıl PIN'i beklemesiz arar | Aynı |

- Süreyle sıfırlamanın bedeli kısa erişimde çıkar: 24 saatte arama 5 ile 8 kat, 7 günde en çok 1,14 kat hızlanır.
- Bu bedel yalnızca hep biyometriyle açan kullanıcıda doğar. PIN ile açan kullanıcı sayacı her açışta zaten sıfırlar, kısa erişen kişi onda bugün de 5-8 deneme yapabilir.
- Süreyle sıfırlama kayıt biçimini değiştirmez, son denemenin zamanı yazılıdır. Süre uptime ile ölçülür: cihaz yeniden başlayınca sıfırlanma gecikir, erkene gelmez.

Sayaç kaydı bozuksa ya da kasa varken yoksa en uzun bekleme (15 dk) şimdi başlamış sayılır ve kayıt yeniden yazılır. Sıfır saymak beklemeyi atlatırdı, hata vermek günlüğü kalıcı kilitlerdi.

Süreçte tek `KeyVault` vardır (`KeyVault.open()`), işlemler sıraya girer.

## Argon2id ayarı

64 MiB, 3 tur, paralellik 1 (libsodium paralelliği 1'de tutar). OWASP alt sınırı 19 MiB ve 2 turdur. İki türetme birlikte çalışır, tepe bellek 128 MiB olur.

Kayıttan yalnızca `KdfParams.known` içindeki ayarlar kabul edilir. Başka değer `damaged` verir ve türetmeye ulaşmaz.

Bir kasa kurulduğu ayarı korur. Tek yuvayı yükseltmek iki kaydı birbirinden ayırırdı. Yükseltecek görev iki yuvayı birlikte yükseltmelidir.

## iOS ilk açılış

Keychain, uygulama silinince kalabilir. Kasa kaydı yalnızca şu üçü birlikteyken silinir: kayıt okunabildi (cihaz kilitli değil), kurulum işareti kesin olarak yok, `appDataExists` `false`. İşaret kasadan önce yazılır ve dosya koruması yoktur. Okunamayan işaret hata verir, "yok" sayılmaz.

Oturum `appDataExists` değerini iki durumda `true` verir: `diary` klasöründe bir şey varsa, ya da kasa kaydı ve `settings/diaries_made` işareti birlikte duruyorsa. İkincisi uygulamayla birlikte silindiği için yeniden kurulum olmadığını gösterir. Kasa ve PIN o zaman kalır, kurulum işareti yeniden yazılır, günlük `damaged` verir ve baştan başlanır (`docs/session.md`).

**Bilinen sınır:** kurulum işareti, `diaries_made` ve bütün günlük dosyaları birlikte kaybolursa kasa için durum yeniden kurulumla aynıdır. Kasa silinir, uygulama PIN'siz ve boş açılır. Silmeseydi, uygulamayı silip yeniden kuran kullanıcıdan eski PIN'i istenirdi ve unuttuysa uygulama bir daha açılmazdı. Kaybolan günlükler o anda zaten yoktur. `önceki kurulumdan kalan kasa, sayaç ve biyometri silinir` testi bu davranışı sabitler.

## Korunmayanlar

- Kilidi açık ve ele geçirilmiş (root, jailbreak) cihazda kayıtlar okunabilir. O zaman kısa PIN deneme yanılmayla bulunur. Argon2id bunu yavaşlatır, engellemez.
- Bu saldırgan ikinci günlüğün PIN'ini bilirse, o yuvanın asıl olmadığını içerikten anlar.
- Biyometri kaydının varlığı görünür. İkinci PIN hakkında bir şey söylemez.
- Anahtarlar libsodium belleğinde sıfırlanır. Android'de Kotlin'in düz bayt dizileri de sıfırlanır: yazarken iş bitince, okurken Flutter'a gönderilince. Şunlara ulaşılamaz: Dart çöp toplayıcısının taşıdığı kopyalar, yöntem kanalının kendi arabelleği, Android `Cipher` içindeki kopyalar ve iOS'ta Keychain'in verdiği değişmez `Data`.
- Veritabanı ve mühürlü anahtar dosyalarının boyu ve tarihi bu kasanın dışındadır.

## Kalan sınırlar: ikinci günlük

İkinci günlükte uygulama kodu ile tek günlüklü kullanıcı arasında şu farklar kalır. `bilinen farklar: karar bekleyen davranışlar` testi ilk üçünü listeler.

1. `setPin` ve `setOtherPin`: asıl günlüğün PIN'i kabul edilmez. `setOtherPin` ilk kurmada şimdiki PIN'i istemeden de reddeder. Sonuç `ChangeNotAccepted` olur ve sayılır. Kabul edilseydi aynı PIN iki yuvayı açardı. Yanıt, öteki PIN'i doğru tahmin edene ipucu verir. Tahmin sayısını bekleme sınırlar.
2. `removePin`: `ChangeNotAccepted` döner. Kaldırılsaydı uygulama hep ikinci günlüğü açar, asıl günlüğe ulaşılamazdı.
3. `enableBiometrics`: `unavailable` döner. Biyometri asıl günlüğü açmalıdır, tek biyometri kaydı vardır.
4. `disableBiometrics`: karar verildi, fark kalmadı. Her oturumda cihazın biyometri kaydını siler. Önceden ikinci günlükte sessizce bir şey yapmıyordu: kapatılan ayar açık görünüyor ve arka plandan dönüşte yüz asıl günlüğü açıyordu. Bedeli asıl günlükte biyometrinin de kapanmasıdır. Veri kaybolmaz, asıl günlük PIN'iyle açılır. `biyometri iki günlükten de kapanır` testi sabitler.
5. İkinci günlükten kurulan "ikinci PIN" kilit ekranında hiçbir günlüğü açmaz. Tasarımda iki yuva vardır, üçüncü günlük yoktur. PIN'i kurup kilit ekranında deneyen biri bunu fark eder.
6. İkinci günlüğün PIN'ini bilen biri kilit ekranında onunla sayacı sıfırlar ve asıl PIN'i denemeyi sürdürebilir. Yuva başına sayaç ikinci günlüğü belli ederdi.

Karar için seçenekler:

- `removePin`: ikinci günlükte ekranı normal gösterip genel bir hata vermek, ya da PIN kaldırmayı iki günlükte de yalnızca "günlüğü sil ve baştan başla" yoluna bağlamak.
- Biyometriyi açma: iki günlükte de aynı genel "şu an kullanılamıyor" metnini kullanmak, ya da ikinci günlükte açılmış gibi gösterip hiçbir şey yazmamak. İkincisi kilit ekranında fark edilir.
- Üçüncü yuva: ikinci günlükten kurulan PIN boş bir günlük açar. 5. madde kapanır, kayıt boyu, dosya sayısı ve her denemenin süresi artar.
- Sayaç: doğru PIN'den sonra da yakın geçmişteki yanlış denemeleri saymak. 6. maddeyi zorlaştırır, sık yanılan kullanıcıyı da bekletir.
