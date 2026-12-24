# Gezinme

Kod: `lib/app/{routes,router,main_shell,onboarding,system_navigation}.dart`. Oturum ve kilit: `docs/session.md`.

## Yol listesi

`AppRoute` (`lib/app/routes.dart`) tek kaynaktır. Yönlendirici tablosunu bu listeden kurar, `router.dart` içindeki `switch` her yola bir ekran ister. Test, tablodaki yollarla listeyi karşılaştırır.

| Yer (`RoutePlace`) | Davranış | Açma |
| --- | --- | --- |
| `tab` | Beş sekmenin ilk ekranı | `context.go` |
| `covering` | Sekme çubuğunu örter. Kapanınca gelinen sekme ve sayfa durur. | `context.push` |
| `welcome` | Karşılama. Bitince tabloda yoktur. | `context.go` |

- Yol yalnızca gün (`2026-12-23`), satır numarası ya da rehber dosyasının adını taşır. Örüntünün adı yola yazılmaz. Parametreli yollar `AppRoute.logOf(day)` gibi işlevlerle kurulur.
- Bilinmeyen yol, okunamayan parametre, bozuk `%` kodlaması ve `a-z 0-9 -` dışında harf taşıyan rehber adı Bugün'e gider, kilitliyken kilit ekranında kalır. `push` ve `replace` de `go` gibi davranır: açık ekranlar kapanır, altta bir şey kalmaz. Hiçbiri hata fırlatmaz.
- `debugLogDiagnostics` kapalı kalır, çünkü yollar gün taşır.

## Sekme çubuğu olan ekranlar

Karar: tasarımda çubuğu olmayan ekran çubuğu örter. Karanlık haller aynıdır.

| Çubuk | Tasarım |
| --- | --- |
| Var | `Main` (`Dark-Home`), `First-Use`, `Predictions-Off`, `Calendar`, `Patterns`, `Patterns-Empty`, `Guides`, `Settings` |
| Yok | `Log`, `Period-Edit`, `Paywall`, `Labels`, `Report`, `Pattern-Detail`, `Article`, `Privacy`, `Decoy`, `Delete-All`, `Import-Error`, `Lock`, `Onboarding-1` ile `Onboarding-4` arası |
| Ekran değil | `Report-PDF` (belge), `Widget`, `System` |

Ayarlar ve Gizlilik altındaki tasarımsız sayfalar ile rapor önizlemesi `Privacy` örneğine uyar, çubuk yoktur. Yani çubuk yalnızca beş sekmenin ilk ekranında görünür.

## Hangi tablo

| Durum | Tablo |
| --- | --- |
| Açılıyor, siliniyor, hata | Yalnızca bekleme ekranı |
| Kilitli | Yalnızca kilit ekranı |
| Açık, karşılama bitmedi | Yalnızca karşılama adımları |
| Açık | Diğer bütün ekranlar |

Kilitliyken öteki ekranlar tabloda yoktur, bu yüzden yönlendirme kuralı atlanamaz. Kilit karşılamadan önce gelir. Kilit ekranının ayrı bir yolu yoktur.

Her açılışta, kilitte ve geri yüklemeden sonra (`lib/app/fresh_screens.dart`) yönlendirici, kök gezgin ve sekmeler yeni `GlobalKey` ile kurulur. Eski anahtar kullanılırsa Flutter eski ekranları yeni ağaca taşıyabilir. Yolları tutan sağlayıcılar bu yüzden `_rootKeyProvider`'ı izler.

## Karşılama

`onboardingDoneProvider` (`lib/app/onboarding.dart`) cihaz düzeyindedir. Günlük başına olsaydı ikinci günlük PIN'den hemen sonra karşılama gösterir ve kendini belli ederdi. Adım `lib/services/onboarding/onboarding_store.dart` içinde saklanır, ayrıntısı `docs/onboarding.md` dosyasındadır.

Değer üç hallidir. `true`: günlük tablosu. `false`: karşılama tablosu, açılış saklanan adımdadır. `null`: henüz bilinmiyor, bekleme ekranı durur. Depo hiç yüklenmediyse `true` döner. Adımlar birbirini `context.push` ile açar. Yarım kalan karşılama bir adımda açılınca altında önceki adım yoktur, geri düğmesi o zaman `context.go` kullanır.

Karar: "Tüm verileri sil" bu değeri sıfırlamaz. Silme bitince karşılama değil boş Bugün açılır. `Delete-All` tasarımındaki karşılama bağlantısı geçerli değildir.

## Bildirim ve widget bağlantısı

- Derin bağlantı iki platformda da kapalıdır (`docs/notifications.md`). Dışarıdan hiçbir uygulama açık günlüğü bir ekrana götüremez.
- Bildirime dokunmak uygulamayı yalnızca açar, yol taşımaz. Kilitliyse kilit ekranı, açıksa kaldığı yer gelir. Widget da aynı kurala uyar.
- Uygulama her zaman Bugün ile açılır.
- Yönlendirici yine de sistemden gelen bir yola dayanıklıdır, testler bunu sınar: kilitliyken kilit ekranında kalır ve unutulur, günlük açıkken hedefe gider.
- Sistemden gelebilecek yolu ve geri tuşunu `takeSystemNavigation` alır, `lib/app/start.dart` içinde bir kez çağrılır. Flutter yolu bütün gözlemcilere dağıtır ve bozuk kodlamada çoğu hata fırlatır. Geri tuşu Flutter'ın kendi işlevine geçer. Flutter sürümü yükselince `flutter/navigation` kanalının yöntemlerine yeniden bakılır.

## Geri

- Android: açık ekranlar sırayla, sekmenin ilk ekranı, Bugün, uygulamadan çıkış.
- iOS: kenardan kaydırma üstte açılan ekranı kapatır. Sekmenin ilk ekranında ve kilit ekranında bir şey yapmaz.
- Kilit ekranının altında ekran yoktur. Android geri tuşu uygulamadan çıkar.
- Sağdan sola dilde sekme sırası, geri oku ve kaydırma kenarı aynalanır.

## Sekme çubuğu

`RegulaTabBar`. Seçili sekme kalın çizgi ve kalın yazıyla da ayrılır. Uzun ad önce ötekilerin boş yerini kullanır, yetmezse sekmeler alt satıra geçer. Ekran okuyucu adı, seçili durumu ve sırayı okur, sıranın metni Flutter'ın çevirisinden gelir.

**Bilinen sınır:** yüzde 310 yazıda çubuk 320x568 ekranın 393 noktasını kaplar. Öneri: çubuktaki yazı büyümesi yüzde 200'de durdurulsun, daha büyük ayarda basılı tutulan sekmenin adı ekranın ortasında büyük gösterilsin (iOS sekme çubuğu böyle davranır). Uygulanmadı.

## Plus ve Pro

Ekran yalnızca üç yerden açılır: Ayarlar'daki plan kartı ve bulunan örüntünün kartı (Pro yokken) `/plans` yolunu, özel etiket sınırı `/plus` yolunu açar. İkisi aynı ekrandır, `/plus` Plus sekmesiyle başlar. Açılışta, karşılamada ya da kayıttan sonra açılmaz. `paywall_test.dart` yolu çağıran dosyaları listeyle karşılaştırır. Koşullar taslağı `/settings/terms` yolundadır. Ayrıntı: `docs/paywall.md`.

## Yer tutucuyu değiştirmek

1. `lib/features/{ozellik}/..._screen.dart` içindeki `PlaceholderScreen` yerine gerçek ekranı yaz. Sınıf adı ve parametreler aynı kalırsa `lib/app` değişmez.
2. Sekme ekranı kendi `Scaffold`'unu kurar, sekme çubuğunu kurmaz.
3. Geri ve kapat düğmesi `Navigator.maybePop(context)` çağırır.
4. Günlüğü okuyan sağlayıcı `dependencies: [diaryProvider]` yazar.
5. Yeni ekran gerekiyorsa `AppRoute`'a eklenir.

## Sonraki ekran görevlerine

- **Yeniden okuma:** `Bugün` görünür olunca günlüğü yeniden okur (`TickerMode`, `docs/today.md`). Başka sekmede ya da üstteki ekranda yapılan kayıt için ayrıca haber vermek gerekmez.
- **Çift dokunma:** art arda iki `push` aynı ekranı iki kez açar. Gerçek ekranlarda buna izin verilmez. Öneri, uygulanmadı: `lib/app` içinde ortak bir `openScreen(context, yol)`. Çağıran ekran artık en üstte değilse (`ModalRoute.of(context)?.isCurrent` `false`) bir şey yapmaz. Yeni ekran bir sonraki karede geldiği için aynı karedeki ikinci dokunma ayrıca engellenir, örneğin ilk `push` bitene kadar açık kalan bir işaretle.
- **Olmayan regl:** `/period/:period` satırı açık günlükte bulunmayabilir. Ekran genel bir "bulunamadı" metni ve geri düğmesi gösterir. Metin iki günlükte aynıdır, kaydın başka yerde olabileceğini söylemez, numarayı göstermez.
- **Olmayan örüntü ve rehber yazısı:** aynı kural geçerlidir. Yönlendirici yalnızca biçime bakar.
