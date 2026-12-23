# Anahtar kasası

Kod: `lib/services/key_vault`. Yerel katman: `ios/Runner/KeyVaultStore.swift`, `KeyVaultStore.kt`. Erişim sınıfları: `docs/security.md`. Cihaz denemeleri: `docs/device-test.md`.

## Kayıtlar

| Ad | İçerik | Boy |
| --- | --- | --- |
| `vault` | PIN var mı, 32 baytlık cihaz sırrı, iki yuva | Sabit |
| `attempts` | Yanlış deneme sayısı ve son denemenin zamanı | Sabit |
| `bio` | Yalnızca biyometri açıksa: asıl yuvanın içeriği | Sabit |

Yuva: sürüm, Argon2id alanları (sürüm, paralellik, tur, bellek), tuz, nonce, sarılı içerik, not. İçerik: rol, günlük anahtarı (32 bayt) ve 32 bayt daha. Bu son alan asıl günlükte öteki günlüğün anahtarı, ötekinde rastgele bayttır. Not, yuvanın kendi günlük anahtarıyla mühürlüdür: ikinci PIN durumu, oturum damgası, tuz ve doğrulayıcı. Ayrıntılı düzen `vault_record.dart` içindedir.

## Sarma

- PIN varken: `HKDF-SHA256(tuz = cihaz sırrı, Argon2id(PIN, yuva tuzu))`.
- PIN yokken: `HKDF-SHA256(cihaz sırrı)`.
- Kullanılmayan yuva: saklanmayan rastgele anahtar.
- Şifre: XChaCha20-Poly1305. Yuva sırası, ayarlar ve tuz ek veridir.

PIN kurma, değiştirme ve kaldırma aynı içeriği yeniden sarar. Veritabanı anahtarı değişmez.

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

PIN değiştirirken sınanan her yeni PIN sayılır, değişiklik başarılı olsa da. Yalnızca reddedilen sayılsaydı, ikinci günlüğün PIN'ini bilen biri başarılı değişikliklerle beklemeden arama yapardı. Sayacı yalnızca kilit ekranındaki doğru PIN sıfırlar. Bu yüzden arada kilit açmadan art arda beş PIN değişikliği 30 saniye bekletir.

Sayaç kaydı bozuksa ya da kasa varken yoksa en uzun bekleme (15 dk) şimdi başlamış sayılır ve kayıt yeniden yazılır. Sıfır saymak beklemeyi atlatırdı, hata vermek günlüğü kalıcı kilitlerdi.

Süreçte tek `KeyVault` vardır (`KeyVault.open()`), işlemler sıraya girer.

## Argon2id ayarı

64 MiB, 3 tur, paralellik 1 (libsodium paralelliği 1'de tutar). OWASP alt sınırı 19 MiB ve 2 turdur. İki türetme birlikte çalışır, tepe bellek 128 MiB olur.

Kayıttan yalnızca `KdfParams.known` içindeki ayarlar kabul edilir. Başka değer `damaged` verir ve türetmeye ulaşmaz.

Bir kasa kurulduğu ayarı korur. Tek yuvayı yükseltmek iki kaydı birbirinden ayırırdı. Yükseltecek görev iki yuvayı birlikte yükseltmelidir.

## iOS ilk açılış

Keychain, uygulama silinince kalabilir. Kasa kaydı yalnızca şu üçü birlikteyken silinir: kayıt okunabildi (cihaz kilitli değil), kurulum işareti kesin olarak yok, `appDataExists` `false`. İşaret kasadan önce yazılır ve dosya koruması yoktur. Okunamayan işaret hata verir, "yok" sayılmaz.

## Korunmayanlar

- Kilidi açık ve ele geçirilmiş (root, jailbreak) cihazda kayıtlar okunabilir. O zaman kısa PIN deneme yanılmayla bulunur. Argon2id bunu yavaşlatır, engellemez.
- Bu saldırgan ikinci günlüğün PIN'ini bilirse, o yuvanın asıl olmadığını içerikten anlar.
- Biyometri kaydının varlığı görünür. İkinci PIN hakkında bir şey söylemez.
- Anahtarlar libsodium belleğinde sıfırlanır. Dart çöp toplayıcısının taşıdığı kopyalara, yöntem kanalının ve Swift/Kotlin'in ara kopyalarına ulaşılamaz.
- Veritabanı dosyalarının boyu ve tarihi bu kasanın dışındadır.

## Kalan sınırlar: ikinci günlük

İkinci günlükte uygulama kodu ile tek günlüklü kullanıcı arasında şu farklar kalır. `bilinen farklar: karar bekleyen davranışlar` testi ilk dördünü listeler.

1. `setPin`: asıl günlüğün PIN'i kabul edilmez. Kabul edilseydi aynı PIN iki yuvayı açardı. Yanıt, öteki PIN'i doğru tahmin edene ipucu verir. Tahmin sayısını bekleme sınırlar.
2. `removePin`: `ChangeNotAccepted` döner. Kaldırılsaydı uygulama hep ikinci günlüğü açar, asıl günlüğe ulaşılamazdı.
3. `enableBiometrics`: `unavailable` döner. Biyometri asıl günlüğü açmalıdır, tek biyometri kaydı vardır.
4. `disableBiometrics`: sessizce bir şey yapmaz. Kapatsaydı asıl günlüğün ayarını değiştirirdi. `biometricState` iki günlükte de cihazın gerçek durumunu verir.
5. İkinci günlükten kurulan "ikinci PIN" kilit ekranında hiçbir günlüğü açmaz. Tasarımda iki yuva vardır, üçüncü günlük yoktur. PIN'i kurup kilit ekranında deneyen biri bunu fark eder.
6. İkinci günlüğün PIN'ini bilen biri kilit ekranında onunla sayacı sıfırlar ve asıl PIN'i denemeyi sürdürebilir. Yuva başına sayaç ikinci günlüğü belli ederdi.

Karar için seçenekler:

- `removePin`: ikinci günlükte ekranı normal gösterip genel bir hata vermek, ya da PIN kaldırmayı iki günlükte de yalnızca "günlüğü sil ve baştan başla" yoluna bağlamak.
- Biyometri: iki günlükte de aynı genel "şu an kullanılamıyor" metnini kullanmak, ya da ikinci günlükte açılmış gibi gösterip hiçbir şey yazmamak. İkincisi kilit ekranında fark edilir.
- Üçüncü yuva: ikinci günlükten kurulan PIN boş bir günlük açar. 5. madde kapanır, kayıt boyu, dosya sayısı ve her denemenin süresi artar.
- Sayaç: doğru PIN'den sonra da yakın geçmişteki yanlış denemeleri saymak. 6. maddeyi zorlaştırır, sık yanılan kullanıcıyı da bekletir.
