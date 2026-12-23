# Gezinme

Kod: `lib/app/{routes,router,main_shell,onboarding}.dart`. Oturum ve kilit: `docs/session.md`.

## Yol listesi

`AppRoute` (`lib/app/routes.dart`) tek kaynaktır. Yönlendirici tablosunu bu listeden kurar, `router.dart` içindeki `switch` her yola bir ekran ister. Test, tablodaki yollarla listeyi karşılaştırır.

| Yer (`RoutePlace`) | Davranış | Açma |
| --- | --- | --- |
| `tab` | Beş sekmenin ilk ekranı | `context.go` |
| `inTab` | Sekmenin içinde. Sekme çubuğu görünür, sekme ekranı hatırlar. | `context.go` |
| `covering` | Sekme çubuğunu örter. Kapanınca gelinen sekme ve geçmişi durur. | `context.push` |
| `welcome` | Karşılama. Bitince tabloda yoktur. | `context.go` |

- Günlük kayıt, Regl düzenle, Plus ve Pro sekmeleri örter. Etiketler, Doktor raporu ve önizlemesi de örter, çünkü bunlara birden çok yerden gelinir (Ayarlar ve Günlük kayıt, Ayarlar ve Örüntüler).
- Yol yalnızca gün (`2026-12-23`), satır numarası ya da rehber dosyasının adını taşır. Örüntünün adı yola yazılmaz. Parametreli yollar `AppRoute.logOf(day)` gibi işlevlerle kurulur.
- Okunamayan parametre ve bilinmeyen yol Bugün'e gider.
- `debugLogDiagnostics` kapalı kalır, çünkü yollar gün taşır.

## Hangi tablo

| Durum | Tablo |
| --- | --- |
| Açılıyor, siliniyor, hata | Yalnızca bekleme ekranı |
| Kilitli | Yalnızca kilit ekranı |
| Açık, karşılama bitmedi | Yalnızca karşılama adımları |
| Açık | Diğer bütün ekranlar |

Kilitliyken öteki ekranlar tabloda yoktur, bu yüzden yönlendirme kuralı atlanamaz. Kilit karşılamadan önce gelir. Kilit ekranının ayrı bir yolu yoktur.

Her açılışta ve kilitte yönlendirici, kök gezgin ve sekmeler yeni `GlobalKey` ile kurulur. Eski anahtar kullanılırsa Flutter eski ekranları yeni ağaca taşıyabilir. Yolları tutan sağlayıcılar bu yüzden `_rootKeyProvider`'ı izler.

## Karşılama

`onboardingDoneProvider` (`lib/app/onboarding.dart`) cihaz düzeyindedir. Günlük başına olsaydı ikinci günlük PIN'den hemen sonra karşılama gösterir ve kendini belli ederdi. Saklama RG-15'in işidir. O zamana kadar değer `true` döner, çünkü yer tutucu adımların bitiş düğmesi yoktur.

## Bildirim ve widget bağlantısı

- Kilitliyken gelen bağlantı kilit ekranında kalır ve unutulur. Kilit açılınca Bugün gelir.
- Uygulamayı başlatan bağlantı da kullanılmaz, uygulama her zaman Bugün ile açılır.
- Günlük açıkken gelen bağlantı hedefe gider. Örten ekranın altında Bugün olur.
- Bağlantı günlük bilgisi taşımaz.

## Geri

- Android: örten ekran, sekmenin içindeki ekranlar, Bugün, uygulamadan çıkış.
- iOS: kenardan kaydırma üstte açılan ekranı kapatır. Sekmenin ilk ekranında ve kilit ekranında bir şey yapmaz.
- Kilit ekranının altında ekran yoktur. Android geri tuşu uygulamadan çıkar.
- Sağdan sola dilde sekme sırası, geri oku ve kaydırma kenarı aynalanır.

## Sekme çubuğu

`RegulaTabBar`. Seçili sekme kalın çizgi ve kalın yazıyla da ayrılır. Uzun ad önce ötekilerin boş yerini kullanır, yetmezse sekmeler alt satıra geçer.

## Yer tutucuyu değiştirmek

1. `lib/features/{ozellik}/..._screen.dart` içindeki `PlaceholderScreen` yerine gerçek ekranı yaz. Sınıf adı ve parametreler aynı kalırsa `lib/app` değişmez.
2. Sekme ekranı kendi `Scaffold`'unu kurar, sekme çubuğunu kurmaz.
3. Geri ve kapat düğmesi `Navigator.maybePop(context)` çağırır.
4. Günlüğü okuyan sağlayıcı `dependencies: [diaryProvider]` yazar.
5. Yeni ekran gerekiyorsa `AppRoute`'a eklenir.
