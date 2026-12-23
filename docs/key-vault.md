# Anahtar kasası

Kod: `lib/services/key_vault`. Yerel katman: `ios/Runner/KeyVaultStore.swift`, `KeyVaultStore.kt`. Erişim sınıfları: `docs/security.md`. Cihaz denemeleri: `docs/device-test.md`.

## Kayıtlar

| Ad | İçerik | Boy |
| --- | --- | --- |
| `vault` | PIN var mı, 32 baytlık cihaz sırrı, iki yuva | Sabit |
| `attempts` | Yanlış deneme sayısı ve son denemenin zamanı | Sabit |
| `bio` | Yalnızca biyometri açıksa: asıl yuvanın içeriği | Sabit |

Yuva: sürüm, Argon2id alanları (sürüm, paralellik, tur, bellek), tuz, nonce, sarılı içerik, not. İçerik: rol, günlük anahtarı (32 bayt) ve 32 bayt daha. Bu son alan asıl günlükte öteki günlüğün anahtarı, ötekinde rastgele bayttır. Ayrıntılı düzen `vault_record.dart` içindedir.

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
- Yeni PIN öteki yuvayı açıyorsa kabul edilmez. Sonuç `notAccepted` olur, neden bildirilmez. Kendi PIN'ini yeniden vermek de aynı sonucu verir.
- PIN kaldırılınca ikinci PIN ve biyometri de kalkar.

## Bekleme

5. yanlıştan sonra 30 sn, sonra 1, 5 ve 15 dk. Sayaç, PIN sınanmadan önce yazılır. Süre duvar saatiyle değil, cihaz açılışından beri geçen süreyle ölçülür, saati değiştirmek etkisizdir. Cihaz yeniden başladıysa yalnızca açılıştan beri geçen süre sayılır, yani bekleme kısalmaz ama uzayabilir. Uygulama uzun süre sonra, uptime eski değere yeniden ulaştığı anda açılırsa bitmiş bir bekleme bir kez daha görünebilir.

## Argon2id ayarı

64 MiB, 3 tur, paralellik 1 (libsodium paralelliği 1'de tutar). OWASP alt sınırı 19 MiB ve 2 turdur. İki türetme birlikte çalışır, tepe bellek 128 MiB olur.

Bir kasa kurulduğu ayarı korur. Tek yuvayı yükseltmek iki kaydı birbirinden ayırırdı. Yükseltecek görev iki yuvayı birlikte yükseltmelidir.

## iOS ilk açılış

Keychain, uygulama silinince kalabilir. Kasa kaydı yalnızca şu üçü birlikteyken silinir: kayıt okunabildi (cihaz kilitli değil), kurulum işareti kesin olarak yok, `appDataExists` `false`. İşaret kasadan önce yazılır ve dosya koruması yoktur. Okunamayan işaret hata verir, "yok" sayılmaz.

## Korunmayanlar

- Kilidi açık ve ele geçirilmiş (root, jailbreak) cihazda kayıtlar okunabilir. O zaman kısa PIN deneme yanılmayla bulunur. Argon2id bunu yavaşlatır, engellemez.
- Bu saldırgan ikinci PIN'i bilirse, o yuvanın asıl olmadığını içerikten anlar.
- Biyometri kaydının varlığı görünür. İkinci PIN hakkında bir şey söylemez.
- İkinci PIN'i bilen biri sayacı onunla sıfırlayıp asıl PIN'i denemeyi sürdürebilir. PIN değiştirme ekranında kabul edilmeyen PIN de ipucu verir. Yuva başına sayaç ya da farklı davranış ikinci günlüğü belli ederdi.
- Anahtarlar libsodium belleğinde sıfırlanır. Dart çöp toplayıcısının taşıdığı kopyalara, yöntem kanalının ve Swift/Kotlin'in ara kopyalarına ulaşılamaz.
- Veritabanı dosyalarının boyu ve tarihi bu kasanın dışındadır.
