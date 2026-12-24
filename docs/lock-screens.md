# Kilit ve sahte PIN ekranları

Kod: `lib/features/lock`. Ortak parçalar: `lib/ui/components/pin_pad.dart`, `regula_mark.dart`. Oturum ve kasa: `docs/session.md`, `docs/key-vault.md`. Tasarım: `Lock`, `Decoy` ve karanlık halleri.

| Dosya | Ne yapar |
| --- | --- |
| `pin_entry.dart` | Rakamlar, tek hata metni, titreşim ve kalan süre. PIN soran her ekranın temeli |
| `lock_screen.dart` | Kilit ekranı |
| `waiting_screen.dart` | Açılış, silme ve açılamayan günlük. `LostDiaryPage` ve onay sorusu iki ekranda ortaktır |
| `pin_setup.dart` | Şimdiki PIN, yeni PIN, kolay PIN uyarısı, yineleme, sonuç |
| `app_lock_screen.dart`, `other_pin_screen.dart` | Bu adımların iki kullanımı |
| `lock_by_hand.dart` | Kilitleyen düğmeden kilit ekranına tek bilgi: elle kilitlendi |
| `broken_change.dart` | PIN ekranından kilit ekranına tek bilgi: değişiklik tamamlanmadı |

Ekranlar PIN karşılaştırmaz, süre hesaplamaz, hangi günlüğün açık olduğunu bilmez.

## Kilit ekranı

- Yalnızca girilen rakam kadar daire çizilir. Boş daire PIN uzunluğunu ele verirdi.
- 4. rakamdan sonra sol alttaki yüz tuşunun yerine onay tuşu gelir. PIN kendiliğinden denenmez, bu da uzunluğu ele verirdi.
- Biyometri açıksa ekran öne gelince bir kez sorulur. Sistem penceresi uygulamayı `inactive` yapar, bu yüzden yeniden sormak için `paused` görülmesi gerekir.
- Dönüşte önce `lifecycleControlsProvider.appReturned()` beklenir. Oturum her dönüşte kilitleme kararı verir ve bu karar daha önce başlamış bir açmayı yarıda keser.
- Bugün ekranındaki düğmeyle kilitleyince kendiliğinden sorulmaz, yoksa günlük hemen geri açılırdı. Yüz tuşu çalışır. Arka plandan dönünce yine sorulur.

## Bekleme

Kalan süreyi kasa verir. Ekran saniye sayar, süre bitince ve uygulama öne gelince kasaya yeniden sorar. PIN değiştirme ve sahte PIN aynı sayacı kullanır.

Bekleme sürerken yüz tuşunun hatası geri sayımı değiştirmez, sürenin altında yazılır.

## Kayıp ya da bozuk günlük

Tasarımı yok. Oturumun kuralları: `docs/session.md`, "Baştan başlama".

- Yalnızca `damaged` için gösterilir. `newerVersion`, `storage` ve `deviceLocked` bu yolu açmaz.
- Bozuk kasa da `damaged` der. Ekran bu yüzden önce `remainingWait()` çağırır: kasa okunamazsa yol sunulmaz, çünkü PIN sınanamaz.
- Kilit ekranında: `Yeniden dene` PIN'e döner. `Boş günlükle başla` önce onay, sonra yeniden PIN ister. İlk PIN saklanmaz, yüz tuşu yoktur. Uygulamadan çıkınca onay geri alınır.
- PIN yokken (`SessionFailed`): onaydan sonra PIN'siz çağrılır. `UnlockInterrupted` gelirse PIN vardır, `retry()` kilit ekranını getirir.
- Baştan başlama `damaged` dönerse sorun kasadadır, yol yeniden sunulmaz.
- Metin öteki günlükten söz etmez ve kayıtların kurtarılamayacağını söylemez. İki PIN'de aynıdır: `test/features/privacy/two_diaries_test.dart`.
- **Kalan sınır:** açılıştaki öteki hatalarda (`storage`, `newerVersion`, `deviceLocked`) bekleme ekranı boştur, ileti ve düğme yoktur.

## Yalnızca PIN sor

- Anahtar açıksa biyometri önce kapatılır, sahte PIN sonra yazılır. Kapatılamazsa PIN yazılmaz. PIN sonradan reddedilirse biyometri kapalı kalır.
- Kayıt, telefon ne derse desin silinir. Biyometri geçici olarak kullanılamıyorsa durum `unavailable` döner ama kayıt durur, sonra yeniden çalışırdı. `Kapatıldı` yalnızca silmeden hemen önce durum `enabled` ise yazılır.
- Bu yolda hangi adımda çıkılırsa çıkılsın "sahte PIN var, biyometri kaydı duruyor" hali oluşmaz. Hal yalnızca kullanıcı anahtarı kendisi kapatırsa oluşur: o zaman yüz ya da parmak asıl günlüğü açar.
- **Kalan sınır:** biyometri bu yolla kapanınca Ayarlar'dan yeniden açma henüz yok, ayrı bir görevdir.

## Yarıda kalan değişiklik

Uygulama PIN yazılmadan kilitlenirse kilit ekranı değişikliğin tamamlanmadığını söyler. Kullanıcı ret metnini zaten gördüyse söylemez. Hangi PIN olduğunu yazmaz, metin iki günlükte ve bütün PIN'lerde aynıdır. Günlük açılınca silinir. Bilgi yalnızca bellektedir: sistem uygulamayı arka planda sonlandırırsa gösterilmez.

## İki günlükte aynı olanlar

- Hata metni, titreşim, türetme ve yazma sayısı: `lock_test.dart`.
- Sahte PIN akışının bütün metinleri: aynı test iki günlükte adım adım karşılaştırır.
- Reddedilen PIN için tek metin vardır ve nedenini söylemez. Kendi PIN'i ve öteki günlüğün PIN'i aynı metni verir. PIN'in "kullanımda" olduğu yazılmaz.
- **Kalan sınır:** ikinci günlükte asıl PIN'i doğru tahmin eden kişi, başka PIN kabul edilirken onun reddedildiğini görür. Kasanın davranışıdır (`docs/key-vault.md`, Kalan sınırlar, 1). Her deneme sayaca yazılır.
- Biyometri iki günlükten de kapanır, aynı metin yazılır ve `Yalnızca PIN sor` kartı iki günlükte de kaybolur: `only_pin_test.dart`.

## Ekran okuyucu

Rakam tuşları klavye tuşu olarak işaretlidir (`keyboardKey`), ayrı bir ayar yoktur. Girilen rakam değil, rakam sayısı duyurulur. Cihazda denenmedi.

## PIN yokken

- `hasPin()` söyler. Gizlilik ekranındaki satır `Kapalı` yazar, `appLock` yolu eski PIN'i sormadan ilk PIN'i kurar. Metinler ve kurallar karşılamadakilerdir. Bugün'deki kilit düğmesi de buraya gelir.
- Sahte PIN ekranı uygulama PIN'i gerektiğini en başta söyler ve oraya götürür. İkinci günlükte PIN hep vardır, bu hal orada görünmez.

## Bilinen sınır

Sahte günlükten kurulan sahte PIN kilit ekranında hiçbir günlüğü açmaz, `PIN yanlış` yazısı çıkar. İki yuva vardır, üçüncü günlük yoktur (`docs/key-vault.md`, Kalan sınırlar, 5). Kurup deneyen biri bunu fark eder.

## Testte kilit ekranı

Kilit ekranı açılınca kasaya soru sorar. Ekran test saatinde (`pump`) çizilip PIN tek bir `runAsync` içinde beklenirse kasa kuyruğu ilerlemez ve test takılır. `runAsync` ile `idle` sırayla çağrılır, `WelcomeApp.settle` örneğindeki gibi.
