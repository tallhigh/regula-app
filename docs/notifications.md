# Bildirimler

Kod: `lib/services/notifications`, `lib/domain/{reminder_schedule,backup_reminder}.dart`, `lib/app/reminder_upkeep.dart`. Yerel katman: `ios/Runner/LocalNotifications.swift`, `LocalNotifications.kt`. Paket yoktur, uzak bildirim yoktur.

## Bildirimler

| Tür | Ne zaman | Türkçe metin |
| --- | --- | --- |
| Günlük hatırlatma | Varsayılan kapalı, 21.00. Bugün kayıt varsa gelmez. | `Günlüğün hazır.` |
| Deneme bitişi | Bitişten 2 gün önce, 12.00, bir kez. **Hiçbir yere bağlı değil.** | `Planınla ilgili bir hatırlatma var.` |

Yedek hatırlatması bildirim değildir. `isBackupDue` kartın gösterilip gösterilmeyeceğini söyler: son yedekten 30 gün sonra. Hiç yedek yoksa ilk kayıttan 30 gün sonra. Kayıt da yoksa kart yoktur.

`Reminders.planTrialEndReminder(bitiş)` hazırdır ve sınanmıştır. Bağlanmadı, çünkü denemenin bitiş tarihini güvenilir biçimde veren bir kaynak yoktur. İzin istemez.

## Ekranlar için

Ayar ekranı `remindersProvider` okur: `on`, `time`, `access`.

| Yöntem | Sonuç |
| --- | --- |
| `enableDailyReminder(loggedToday:)` | Gerekirse izin sorar. `done`, `denied` (yeniden denenirse yine sorulur), `deniedForGood` (yalnızca sistem ayarı), `switchedOff` (sistem ayarından kapalı), `failed` |
| `disableDailyReminder()` | `false`: olmadı, açık kaldı |
| `setReminderTime(saat, loggedToday:)` | `false`: olmadı, eski saat kaldı |
| `noteLoggedToday()` | Bugünün hatırlatmasını düşürür. Hatırlatma kapalıyken de bilgiyi süreç boyunca tutar. |

- `loggedToday`: açık günlükte bugün kayıt var mı. Ekran bunu günlükten okur, servis günlüğe erişmez.
- `on` açıkken `access` `granted` değilse hatırlatma görünmez. Ekran bunu göstermelidir. `access` açılışta ve her öne gelişte yeniden okunur.
- **RG-17:** kayıt ekranı, bugüne yapılan her kayıttan sonra `noteLoggedToday()` çağırmalıdır. Ekran açıldığında açık günlükte bugün kayıt varsa da çağırır, çünkü bilgi süreçle birlikte kaybolabilir. Bugün bu çağrı yoktur, bu yüzden "bugün kayıt varsa gönderilmez" kuralı henüz uygulamada görünmez.
- **RG-23:** sistem ayarlarını açan köprü yoktur. `deniedForGood` ve `switchedOff` için yönlendirme istenirse eklenmelidir.
- İlk açılışta izin istenmez. İzni yalnızca `enableDailyReminder` ister.
- iOS'ta ret ile ayarlardan kapatma ayırt edilemez, ikisi de `refused` olur. Apple soruyu bir kez sorar.
- Android 13 ve üstünde sistemin yeniden soracağı ancak sorulunca anlaşılır. Kullanıcı ilk soruyu yanıtlamadan kapatırsa da `deniedForGood` dönebilir, sonraki deneme yine sorabilir.
- İzin yokken iOS plan kabul etmez (simülatörde görüldü). İzin sistem ayarından geri verilirse pencere uygulamaya dönünce kurulur.

## Zamanlama

- Her gün ayrı zamanlanır, 30 gün önden. Uygulama her açılışta, öne gelişte ve dil değişince pencereyi yeniden kurar, kilitliyken de. 30 gün açılmazsa hatırlatma açılana kadar susar.
- Dart yalnızca yerel tarih ve saat verir (`2026-12-23T21:00`). Anlık zamana platform çevirir.
- Seçilen saat geçtiyse ya da bugün düştüyse pencere yarından başlar. Sayı iki durumda da 30'dur.
- Android alarmı saatinden sonra çalabilir. Çalan alarm listeden düşer. Bugünün saati geçmiş ama alarm listede duruyorsa henüz çalmamıştır: pencere bugünden başlar ve o alarma dokunulmaz. Kayıt yapılırsa o da düşer. Gece yarısından sonra açılışta önceki günün geciken alarmı düşer.
- iOS'ta böyle bir durum yoktur, saati gelen istek bekleyenlerden çıkar (simülatörde ölçüldü, `docs/device-test.md`).
- Platform 5 saniye içinde yanıt vermezse çağrı olmamış sayılır ve sıradaki çağrı çalışır. Yalnızca izin sorusu sınırsız bekler ve sırayı tutmaz.
- `settings/reminder` okunamıyorsa (UTF-8 değil, okuma hakkı yok, yerinde klasör var, içerik tanınmıyor) hatırlatma kapalı sayılır, dosya kaldırılır, bekleyenler iptal edilir. Telefon kilitli olduğu için iOS'un açmadığı dosyaya dokunulmaz, sonraki açılışta okunur.

| | iOS | Android |
| --- | --- | --- |
| Araç | `UNCalendarNotificationTrigger`, tekrarsız | `AlarmManager.setAndAllowWhileIdle`, `RTC_WAKEUP` |
| Kesinlik | Sistem tam saatinde gösterir | Yaklaşık. Android 12 ve üstünde bir saat içinde, pil tasarrufu ve Doze'da daha geç (Google belgesi) |
| Yeniden başlatma | Sistem saklar | Alarmlar silinir, `ReminderReceiver` yeniden kurar |
| Telefon kapalıyken geçen saat | Belgede yazmaz | 3 saate kadar gecikmiş bildirim gösterilir, daha eskisi atılır |
| Uygulama ekrandayken | Gösterilmez (Apple varsayılanı) | Gösterilir |
| Zorla durdurma | - | Alarmlar uygulama açılana kadar çalışmaz |

### Saat dilimi

- **iOS:** `DateComponents` içine `timeZone` ve `calendar` yazılmaz. Başvuru belgesi saat dilimini anlatmaz. Apple mühendisinin yanıtı (Developer Forums 811265, Ocak 2026): dilim verilmezse bildirim, bileşenler yerel saatle eşleşince gelir. Aynı başlıkta bir geliştirici tersini yazar. Bu yüzden cihaz denemesi gerekir. Uygulama açılınca pencere zaten yeniden kurulur.
- **iOS takvimi:** `calendar` verilirse tetikleyici o anki saat dilimine çivilenir (`nextTriggerDate` ile ölçüldü: New York 21.00, Tokyo'da ertesi gün 11.00). Verilmezse yıl, kullanıcının takviminde okunur: Budist takvimde 2026 hiç gelmez, bildirim de gelmez. Bu yüzden gün kullanıcının takvimine çevrilir. Gregoryen, Budist, Japon, İslami, İbrani, İran ve Çin takvimlerinde 400'er gün, iki saat diliminde macOS'ta denendi. Astronomik İslami takvim (`islamic`) kendi günlerinin bir kısmını bulamaz ya da başka güne düşürür. O günler Gregoryen takvimle kurulur: bildirim gelir, ama saat dilimi değişirse uygulama açılana kadar eski dilimde kalır. 13 takvimde 1800'er gün ölçüldü: yanlış gün 0, bu yola düşen gün yalnızca `islamic` takvimde, 575. Budist takvimde bildirim simülatörde gerçekten geldi. Takvim ayarı değişirse düzelme uygulama açılınca olur.
- Doğuya gidince bugünün saati bir anda geçmiş olabilir. Android o zaman 3 saate kadar hemen gösterir. Aynı gün ikinci kez göstermez.
- **Android:** alıcı `TIMEZONE_CHANGED` ve `TIME_SET` gelince alarmları yeni yerel saate göre kurar.

### Yaz saati

| Yerel saat | iOS (`nextTriggerDate`, macOS'ta ölçüldü) | Android (`GregorianCalendar`, JVM'de ölçüldü) |
| --- | --- | --- |
| Var olmayan (02.30) | 03.30 | 03.30 |
| İki kez yaşanan (01.30) | İlki | İkincisi |
| 21.00 | 21.00 | 21.00 |

İki belge de bu durumu açıkça yazmaz.

## Cihazda ne durur

| Dosya | İçerik | Yedek |
| --- | --- | --- |
| `settings/reminder`, iki platform | `on 21:00` ya da `off 21:00` | iOS'ta hariç, `NSFileProtectionComplete`. Android'de yedek kapalı. |
| `noBackupFilesDir/reminders`, Android | Başlık, kanal adı, iki metin, gelecek yerel saatlerin listesi | Sistem bu klasörü yedeklemez |
| iOS bildirim merkezi | Aynı metinler, kimlik `daily.2026-12-23T21:00` | Sistemin verisi |

Android'de alıcı veritabanını açamaz, anahtar yoktur. Bu yüzden gereken her şey bu dosyadadır. Dosya cihazın ilk kilidi açılınca okunabilir, `BOOT_COMPLETED` da o zaman gelir.

"Bugün kayıt yapıldı" bilgisi için ayrı alan ya da tarih yoktur. Bugün yalnızca listede bulunmaz ve liste bir gün daha ileri uzanır.

**Kalan iz:** listeyi okuyan biri iki şeyden kaydı tahmin edebilir: 21.00'den önce bugünün olmamasından, sonra da son günün bir gün ileride olmasından. İkincisi uygulama yeniden açılıp pencere kurulana kadar sürer, ertesi gün kendiliğinden kaybolmaz. 21.00'den sonra yapılan bir açılış da aynı listeyi bırakır, bu yüzden iz kesin değildir. Android'de dosyayı okumak kök yetkisi ister, iOS'ta listeyi yalnızca uygulama okuyabilir.

Aynı bilgi süreç belleğinde de durur (`Reminders`). Saat değişince, hatırlatma kapatılıp açılınca ya da plan kaybolunca bugünün hatırlatması geri gelmez. **Bilinen sınır:** süreç yeniden başlarsa ve plan o gün için bir şey söylemiyorsa (saat geçmişti, hatırlatma kapalıydı, plan kayıptı) bilgi kaybolur ve o gün bir hatırlatma gelebilir. Diske yazmak yeni bir iz olurdu, yazılmadı.

## Metin

- Metinler sabittir, değişken taşımaz. Hepsi `notification` önekli iletidir. `lock_screen_words_test.dart` bütün ARB dosyalarını ve 33 dilde platforma verilen metni yasak kelimelerle tarar.
- Yasak listesi İngilizce ve Türkçe için doludur, İngilizce liste her dilde aranır. Bir dil bildirim metnini çevirince testteki listeye o dilin kelimeleri de eklenmelidir, yoksa test düşer.
- Kanal adı, kimlikler ve alarm niyeti sağlık bilgisi taşımaz. Alarm niyeti boştur. Yerel kod log yazmaz.
- Android'de kanal adı ve metin, uygulama açılana kadar eski dilde kalır.

## İki günlük

- Hatırlatma cihazındır, günlüğün değil. Ayar, metin ve davranış iki günlükte aynıdır. İkinci PIN kuruluyken de bildirim gelir.
- Kayıt hangi günlüğe yapılırsa yapılsın bugünün hatırlatması düşer. **Kalan fark:** bir günlükte kayıt yapılıp ötekine bakılırsa, orada kayıt yokken hatırlatma gelmez.
- `Tüm verileri sil` iki günlükte de bekleyenleri iptal eder, gösterilenleri kaldırır, hatırlatmayı kapatır ve saati varsayılana döndürür.
- Silme kesinleşince `erasing` dosyasına hatırlatma için `r` harfi de yazılır, iptal bitince kalkar. İptal olmazsa sonraki her hatırlatma işlemi önce onu tamamlar, tamamlanana kadar hiçbir şey planlanmaz. Uygulama yarıda kapanırsa sonraki açılış, PIN sorulmadan önce, tamamlar. Harf yuvalardan ayrıdır: bir günlük çok sonra açılırsa yeni kurulan hatırlatma ikinci kez silinmez.

## Dokunma ve derin bağlantı

Bildirime dokunmak uygulama simgesine dokunmak gibidir, yol ve veri taşımaz. Kilitliyse kilit, açıksa kaldığı yer gelir.

Flutter'ın derin bağlantısı iki platformda da kapalıdır (`flutter_deeplinking_enabled`, `FlutterDeepLinkingEnabled`). Aynı telefondaki başka bir uygulama açık günlüğü bir ekrana götüremez.

## Android izinleri

| İzin | Neden | Kullanıcıya sorulur mu |
| --- | --- | --- |
| `POST_NOTIFICATIONS` | Android 13 ve üstünde bildirim göstermek için | Evet, hatırlatma açılırken |
| `RECEIVE_BOOT_COMPLETED` | Yeniden başlatmada silinen alarmları kurmak için | Hayır |

Tam zamanlı alarm izni yoktur. iOS'ta `aps-environment` ve arka plan modu yoktur.

## Kabul edilen sınırlar, karar bekliyor

- Android bildirimi bir saate kadar, pil tasarrufunda daha geç gelebilir. Tam saat ek izin ister.
- Uygulama ekrandayken Android bildirimi gösterir, iOS göstermez.
- Deneme bitişi hatırlatması 12.00'dedir.

## Belgeler, Aralık 2026'da okundu

- Apple: `UNCalendarNotificationTrigger`, `requestAuthorization(options:completionHandler:)`, `UNUserNotificationCenter` başlık dosyası. 64 sınırı güncel belgede sayı olarak yazmaz ("limited by the system"), 31 bildirim altında kalır.
- Google: "Schedule alarms", "Implicit broadcast exceptions", "Notification runtime permission". `BOOT_COMPLETED`, `TIMEZONE_CHANGED` ve `TIME_SET` manifestte dinlenebilir. `MY_PACKAGE_REPLACED` yalnızca uygulamanın kendisine gönderilir.
- Flutter: "Deep links flag change" ve 3.50.4 motor kaynağı.
