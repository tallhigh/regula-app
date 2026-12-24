# Erişim sınıfları

| Kayıt | iOS Keychain | Android Keystore |
| --- | --- | --- |
| `vault`, `attempts` | `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, eşitleme kapalı | AES-256-GCM anahtarı, varsa StrongBox, yoksa TEE. Şifreli dosya `noBackupFilesDir/kv` içinde. Android 15 ve üstünde `setUnlockedDeviceRequired(true)`. |
| `bio`, `bio2` | `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` ve `.biometryCurrentSet` | Ayrı anahtar: `setUserAuthenticationRequired(true)`, her kullanımda yalnızca `AUTH_BIOMETRIC_STRONG`, `setInvalidatedByBiometricEnrollment(true)`. |

- `setUnlockedDeviceRequired` Android 12-14'te kullanılmaz. Google belgesi bu sürümlerde ekran kilidi kaldırılınca anahtarın silindiğini yazar. Bu, günlüğün kaybı demektir.
- Android'de dosya yazımı geri okunarak doğrulanır, çünkü `AtomicFile.finishWrite` hatayı bildirmez.
- Biyometri kaydı yenilenirken ikinci bir ad ve Android'de ikinci bir anahtar kullanılır (`bio2`, `regula.vault.bio2`). Erişim sınıfı aynıdır. Öteki kayıt, yenisi yazılıp doğrulanınca silinir. Dosyası silinemeyen Android kaydının anahtarı yine silinir.
- Android biyometri penceresi en çok 60 saniye açık kalır, sonra `cancelled` döner. Kasa bu sürede başka işlem yapmaz, PIN de denemez.
- Kotlin'deki düz baytlar kullanılınca sıfırlanır. Yöntem kanalının arabelleği ve iOS `Data` kopyaları sıfırlanamaz (`docs/key-vault.md`, Korunmayanlar).
- Cihaz parolasına düşme yoktur.
- Android 8.1 ve öncesinde biyometri yoktur, PIN kullanılır.
- Keychain erişim grubu yoktur. Widget ve bildirim uzantısı hiçbir kaydı okuyamaz.
- Android yedeği ve cihaz aktarımı kapalıdır (`allowBackup=false`, `data_extraction_rules.xml`).
- Eklenen izinler: `USE_BIOMETRIC` ve `RECEIVE_BOOT_COMPLETED` (normal izin, sorulmaz), `POST_NOTIFICATIONS` (hatırlatma açılırken sorulur).

## Dosyalar

| Dosya | iOS | Android |
| --- | --- | --- |
| `diary/*.db`, `diary/*.key` | `NSFileProtectionComplete`, yedekten hariç | `filesDir`, yedek kapalı |
| `settings/lock_timeout`, `settings/diaries_made`, `settings/reminder` | Aynı | Aynı |
| `settings/language`, `settings/appearance`, `settings/week_start` | Aynı | Aynı |
| Paylaşılan yedek ya da CSV, yalnızca menü açıkken | `tmp/handover-*`, `NSFileProtectionComplete`, sistem yedeklemez | Yok, doğrudan seçilen yere yazılır |
| Seçilen dosyanın kopyası, okunana kadar | `tmp/...-Inbox`, sistem oluşturur, sınıfını uygulama belirlemez | Yok |
| `reminders` | Yok, planı sistem tutar | `noBackupFilesDir`, sistem yedeklemez |

- Kilit süresi, hatırlatma saati, dil, görünüm ve haftanın ilk günü sağlık verisi değildir, şifresiz durur. Hatırlatma planının ne söylediği: `docs/notifications.md`.
- Bildirim alıcısı (`ReminderReceiver`) Flutter'ı başlatmaz, Keystore'a ve veritabanına erişmez, dışa açık değildir.
- Android penceresi `FLAG_SECURE` taşır, iOS'ta örtü penceresi vardır. Ayrıntı: `docs/session.md`.
- Günlük anahtarı kilitlenince sıfırlanır. Veritabanı açılırken oluşan onaltılık metin sıfırlanamaz, isolate ile birlikte gider. İkisi de `docs/session.md` içindedir.
- `diary/n.key`, `n.db` dosyasının anahtarıdır. Kasadaki günlük anahtarından HKDF-SHA256 ile türetilen anahtarla XChaCha20-Poly1305 kullanılarak mühürlenir. Kasa açılmadan işe yaramaz. `Tüm verileri sil` bu dosyayı siler ve yeni anahtar üretir. Neyi engellediği ve engellemediği: `docs/session.md`, Silmede anahtar.
