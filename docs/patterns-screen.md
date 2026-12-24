# Örüntüler ekranı

Kod: `lib/features/patterns`. Tasarım: `Patterns`, `Patterns-Empty` ve karanlık halleri. Motorun kuralları `docs/patterns.md` dosyasındadır, bu ekran motora henüz bağlı değildir.

| Dosya | İçerik |
| --- | --- |
| `patterns_screen.dart` | Okuma, örüntü araması, gün değişimi, gezinme |
| `patterns_data.dart` | Günlükten okunan her şey |
| `patterns_view.dart`, `patterns_cards.dart` | Görünüm. Bir şey saklamaz ve yazmaz. |
| `found_patterns.dart` | Bulunan örüntünün türü ve motorun bağlanacağı sağlayıcı |
| `found_pattern_card.dart` | Pro satırı. Yetkiye bakan tek dosya. |
| `review_request.dart` | Mağaza puanının ne zaman istenebileceği. Hiçbir yerden çağrılmaz. |

## Haller

| Hal | Görünen |
| --- | --- |
| Başlamış regl yok | Boş cetvel, `Cetvelin ilk kaydınla başlar`, ilerleme, iki düğme |
| 0 ya da 1 tamamlanmış döngü | `İlk döngün sürüyor` ya da `İkinci döngün sürüyor`, ilerleme, iki düğme |
| 2 ve daha çok döngü | En kısa ve en uzun döngü, son 6 döngünün cetvelleri, ayın belirtileri |
| Aynısı, 14 günden az belirti kaydı | Ek olarak gün ilerlemesi ve `Bugünü kaydet` |
| Ayın ilk 7 günü | En üstte önceki ayın özeti. O ay hiç kayıt yoksa özet de yoktur. |
| Yükleniyor, okunamadı | Bugün ekranındaki gibi |

- Ekran geçmişi gösterir. Başlık ve cetveller `Tahmine katma` işaretine ve uzun döngü yanıtına bakmaz, bu yüzden buradaki en uzun döngü Bugün ekranındaki nedende geçmeyebilir.
- Tahmin, aralık ve gelecek gün bu ekranda yoktur.
- 0 ve 1 döngüde ayın belirtileri 14 günlük kayıttan sonra görünür.
- Belirti günü: belirti etiketi, ağrı ya da ruh hali yazılmış gün (`countSymptomDays`). Tetikleyici, uyku ve kanama sayılmaz. Motorun `doldurulmuş gün` kuralı başkadır ve değişebilir, yani 14/14 bir örüntü sözü değildir.

## Ayın belirtileri

Kaydı olan her belirtinin gün sayısı, etiket ekranının sırasıyla. Kaydı olmayan belirti yazılmaz, `0 gün` denmez. Başlığın yanındaki sayı, ayda herhangi bir kaydı olan gün sayısıdır. `Bu ay kayıt yok` ile `Bu ay belirti kaydı yok` ayrı hallerdir. Özette de kanama kaydı yoksa `Kayıt yok`, yalnızca `Yok` yazılmışsa `Yok` görünür.

## Uzun döngü

`CycleRulerStack` bütün satırlara aynı ölçeği verir.

- En uzun döngü 63 günü aşmıyorsa genişliği o doldurur, tasarımdaki gibi.
- Aşıyorsa alt satırda devam eder. Satır 42 ile 63 gün arasında, tam haftadır. Ölçeği öteki döngüler belirler, bir satır kazandıracaksa biraz büyür. 90 günlük döngü ötekilerin yanında 49 ve 41 günlük iki satır olur.
- Bir gün hiçbir zaman 3 noktadan dar olmaz. Yer yetmezse tarih ve uzunluk cetvelin üstüne geçer.
- 182 günden uzun döngü Bugün ekranındaki gibi çizilmez. Tarihi ve uzunluğu kalır.
- Bu sayılar yalnızca çizim ölçüsüdür, döngü uzunluğu varsayımı değildir.

Noktanın büyüklüğü o günün en güçlü belirtisidir, düzeyi yazılmamışsa en küçüğüdür.

## Pro satırı

- Yalnızca `findPatternsProvider` bir örüntü döndürürse görünür. Varsayılanı boş liste döndürür, yayında uydurma örüntü görünmez. Bulanık önizleme ya da "bulunmadı" metni yoktur.
- Pro olmayan kullanıcı da hangi iki şeyin birlikte değiştiğini ve kaç günlük kayda dayandığını okur. Dokununca `Plus ve Pro` açılır. Pro olan ayrıntıya gider.
- Metin yön ve neden söylemez: `Kayıtlarında bir eğilim var: uyku ve ağrı`.
- İlk örüntü adıyla, ötekiler sayıyla yazılır.
- Arama ekranın kalanını bekletmez. Hata verirse satır görünmez.

### Motoru bağlamak

1. `main.dart` içindeki `ProviderContainer`'a `findPatternsProvider.overrideWithValue(...)` ekle. `lib/features` ve `lib/app`, `lib/services/patterns` klasörünü içe aktaramaz (`role_access_test.dart`).
2. İşlev `computePatterns` çağırır ve `PatternReport.patterns` listesini `FoundPattern` yapar. `factor` ve `outcome` birer `PatternSubject` olur, etiketin ve ilacın kaydı kimliğinden okunur, `Pattern.days` ise `days` olur.
3. Aynı çift iki `lag` için de dönebilir. Listeye bir kez girmelidir, yoksa sayı yanlış olur.
4. `number`, `/patterns/:pattern` yolundaki sayıdır. Ayrıntı ekranı aynı sayıdan aynı örüntüyü bulabilmelidir.

Oturum değişince süren aramanın sonucu atılır: kilit, ekranı ve durumunu kaldırır, sonuç eski duruma gelir ve orada kalır. `patterns_test.dart` bunu ikinci bir günlükle sınar.

## Mağaza puanı

`mayRequestReview` kuralı: ilk aylık özet açıldıktan ya da ilk PDF paylaşıldıktan sonra, son 365 günde en çok 3 kez, ağrısı 4 ve üstü yazılmış günde hiç. Çağrı bağlı değildir, paket ve platform kodu yoktur.

Bağlanınca saklanması gerekenler, hiçbiri şu an saklanmaz:

- Bir aylık özet açıldı mı
- Bir PDF paylaşıldı mı
- Son 3 isteğin günü

**İnsan kararı bekliyor:** bunlar cihazda mı günlükte mi durmalı. Cihazda dururlarsa bir günlükte açılan özet öbüründe istek çıkarabilir. Günlükte dururlarsa yıllık sınır günlük başına sayılır.
