# Kilit ve sahte PIN ekranları

Kod: `lib/features/lock`. Ortak parçalar: `lib/ui/components/pin_pad.dart`, `regula_mark.dart`. Oturum ve kasa: `docs/session.md`, `docs/key-vault.md`. Tasarım: `Lock`, `Decoy` ve karanlık halleri.

| Dosya | Ne yapar |
| --- | --- |
| `pin_entry.dart` | Rakamlar, tek hata metni, titreşim ve kalan süre. PIN soran her ekranın temeli |
| `lock_screen.dart` | Kilit ekranı |
| `pin_setup.dart` | Şimdiki PIN, yeni PIN, kolay PIN uyarısı, yineleme, sonuç |
| `change_pin_screen.dart`, `set_other_pin_screen.dart` | Bu adımların iki kullanımı |

Ekranlar PIN karşılaştırmaz, süre hesaplamaz, hangi günlüğün açık olduğunu bilmez.

## Kilit ekranı

- Yalnızca girilen rakam kadar daire çizilir. Boş daire PIN uzunluğunu ele verirdi.
- 4. rakamdan sonra sol alttaki yüz tuşunun yerine onay tuşu gelir. PIN kendiliğinden denenmez, bu da uzunluğu ele verirdi.
- Biyometri açıksa ekran öne gelince bir kez sorulur. Sistem penceresi uygulamayı `inactive` yapar, bu yüzden yeniden sormak için `paused` görülmesi gerekir.
- Dönüşte önce `lifecycleControlsProvider.appReturned()` beklenir. Oturum her dönüşte kilitleme kararı verir ve bu karar daha önce başlamış bir açmayı yarıda keser.
- Bugün ekranındaki kilit düğmesinden sonra da sorulur. Ekran kilidin nedenini bilmez.

## Bekleme

Kalan süreyi kasa verir. Ekran saniye sayar, süre bitince ve uygulama öne gelince kasaya yeniden sorar. PIN değiştirme ve sahte PIN aynı sayacı kullanır.

## İki günlükte aynı olanlar

- Hata metni, titreşim, türetme ve yazma sayısı: `lock_test.dart`.
- Sahte PIN akışının bütün metinleri: aynı test iki günlükte adım adım karşılaştırır.
- Reddedilen PIN için tek metin vardır ve nedenini söylemez. Kendi PIN'i, öteki günlüğün PIN'i ve kurulu PIN olmaması aynı metni verir. PIN'in "kullanımda" olduğu yazılmaz.
- **Kalan sınır:** ikinci günlükte asıl PIN'i doğru tahmin eden kişi, başka PIN kabul edilirken onun reddedildiğini görür. Kasanın davranışıdır (`docs/key-vault.md`, Kalan sınırlar, 1). Her deneme sayaca yazılır.
- Biyometri kapatılınca `kapatıldı` yazılmaz, çünkü ikinci günlükte kapanmaz.

## Ekran okuyucu

Rakam tuşları klavye tuşu olarak işaretlidir (`keyboardKey`), ayrı bir ayar yoktur. Girilen rakam değil, rakam sayısı duyurulur. Cihazda denenmedi.

## Eksikler

- `PrivacyControls`, PIN kurulu mu sorusunu yanıtlamaz. Bu yüzden Ayarlar'daki `PIN değiştir` satırı PIN yokken de görünür, sahte PIN akışı da PIN gerektiğini ancak sonunda söyler.
- `AppRoute.appLock` ve `AppRoute.otherPin` hâlâ `lib/features/privacy` içindeki yer tutucuları açar. Ayarlar yeni ekranları doğrudan açar.

## Testte kilit ekranı

Kilit ekranı açılınca kasaya soru sorar. Ekran test saatinde (`pump`) çizilip PIN tek bir `runAsync` içinde beklenirse kasa kuyruğu ilerlemez ve test takılır. `runAsync` ile `idle` sırayla çağrılır, `WelcomeApp.settle` örneğindeki gibi.
