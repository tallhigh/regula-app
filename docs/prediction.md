# Döngü hesabı ve tahmin aralığı

Kod `lib/domain/cycle.dart` ve `lib/domain/prediction.dart` içindedir. Saf işlevdir: regl listesini, bugünü ve uzun döngü yanıtlarını alır, sonucu tür olarak döndürür. Veritabanını, ayarları ve metinleri bilmez.

Çıktı her zaman bir aralıktır. Tek gün, orta nokta veya "en olası gün" yoktur. Aralık geçmiş kayıtlardaki eğilimi anlatır. Sağlık durumu hakkında bir şey söylemez.

## Kurallar

**Döngü.** Bir reglin ilk gününden sonrakinin ilk gününe kadar geçen gündür. Son regl ile başlayan döngü sürüyordur, uzunluğu yoktur ve hesaba girmez. Son reglin ilk günü döngünün 1. günüdür.

**Aralık.** Uzunluklar küçükten büyüğe sıralanır. `n` değer için yüzdeliğin konumu `p × (n − 1)` olur, ilk değerin konumu 0'dır. Konum iki değerin arasındaysa doğrusal ara değer alınır. 20. yüzdelik aşağı, 80. yüzdelik yukarı yuvarlanır. İki sayı son reglin ilk gününe eklenir. Hesap tam sayıyla yapılır, çünkü ondalık hatası sınırı bir gün kaydırabilir.

Örnek: 34, 41, 29, 47, 36, 38 sıralanınca 29, 34, 36, 38, 41, 47 olur. Konumlar 0,2 × 5 = 1 ve 0,8 × 5 = 4, değerler 34 ve 41 gündür. Son regl 24 Kasım 2026 ise aralık 28 Aralık 2026 ile 4 Ocak 2027 olur. 22 Aralık döngünün 29. günüdür.

**En az 3 gün.** Genişlik, ilk ve son gün dahil gün sayısıdır (`bitiş − başlangıç + 1`), çünkü takvimde görünen odur. Daha dar aralık iki yandan birer gün büyür. Hep 30 gün süren döngüde aralık 29 ile 31 gündür. İki günlük aralık dört güne çıkar: tek yana eklemek için bir neden yoktur.

**En az 3 döngü.** Daha azında aralık yoktur. Çıktı kaç döngü olduğunu ve kaç gerektiğini söyler.

**`Tahmine katma`.** İşaret regldedir. Yalnızca işaretli reglle başlayan döngü çıkar: o reglin ilk gününden sonraki reglin ilk gününe kadar. İşaretli reglle biten, yani bir önceki döngü hesapta kalır. Son regl işaretliyse başlattığı döngü sürüyordur, o an hiçbir uzunluk çıkmaz. Aralık yine onun ilk gününden sayılır, çünkü o gün gerçekten başlamıştır.

Sonucu: uzun bir aradan sonraki ilk regli işaretlemek aradaki uzun döngüyü çıkarmaz, çünkü o döngü işaretli reglle biter. 90 günü aşıyorsa kullanıcıya sorulur. 90 gün ya da daha kısaysa hesaba girer.

Bir işaret tek döngü çıkarır, tasarımdaki "alışılmadık bir döngüyse" metni de tek döngüden söz eder. Davranış yalnızca `cycle.dart` içindeki `_isExcluded` işlevindedir.

**Son 12.** İşaretli ve katılmayan döngüler çıktıktan sonra sayılır. Böylece bir işaret, hesaptaki döngü sayısını azaltmaz. Bedeli: çok işaret varsa daha eski döngüler hesaba girer.

**90 günü aşan döngü.** 90 gün aşmış sayılmaz, 91 gün sayılır. Yanıt yoksa döngü hesaba katılmaz ve `unansweredLongCycles` içinde döner. Unutulmuş bir kayıt da böyle görünür ve aralığı çok genişletebilir. Yanıt `kat` ise döngü öbürleri gibi sayılır.

- Yanıt döngünün iki tarihine bağlıdır. Tarih değişirse yeniden sorulur.
- `Tahmine katma` işareti yanıttan üstündür. İşaretli reglin başlattığı döngü için soru çıkmaz.
- Yanıtı aralığı değiştiremeyecek kadar eski döngü için soru çıkmaz.
- Süren döngü için soru çıkmaz.

**Yanıtın saklanması.** Yanıt günlüğün içinde, `long_cycle_answers` tablosundadır: `start`, `next_start` ve `answer` (`include` ya da `exclude`). Yanıtsız döngünün satırı yoktur. Ekranlar `RegulaDatabase` yöntemlerini kullanır, tabloya erişmez.

- `saveLongCycleAnswer(döngü, yanıt)` yazar ya da eskisini değiştirir. Günlükte öyle bir döngü yoksa ya da 90 günü aşmıyorsa `invalidInput` hatası verir. Soru ekrandayken tarih değişmişse de böyle olur, ekran yeniden okur.
- `readLongCycleAnswers()` motorun beklediği haritayı döndürür.
- Regl değiştiren her işlem, iki tarihi artık art arda iki reglin ilk günü olmayan yanıtları aynı işlemde (transaction) siler. Silme, taşıma, birleşme, bölünme ve araya giren regl bunun içindedir.
- Yanıt düşecekse önce sorulur: `ConfirmationNeeded.endedCycles` biten döngüleri verir (`cyclesEndedBy`). Not, `Tahmine katma` ve birleşme ile aynı sorudadır. Onay beklenirken bir şey silinmez, hayır denirse hiçbir şey yazılmaz.
- Tarihler sonradan eski haline dönse de silinen yanıt geri gelmez, soru yeniden çıkar.
- `Tahmine katma` işareti yanıtı silmez. İşaret kalkınca yanıt yeniden geçerlidir.
- Yanıt da sağlık verisidir. Loga, hata metnine ve `toString` çıktısına girmez.

**Ekranda kullanım.** `readPeriods()` bütün reglleri eskiden yeniye verir. Sonuç olduğu gibi motora gider:

```dart
final prediction = predictIfEnabled(
  enabled: predictionsOn,
  periods: await diary.readPeriods(),
  today: today,
  longCycleAnswers: await diary.readLongCycleAnswers(),
);
// Sorulacak döngüler: prediction?.unansweredLongCycles
await diary.saveLongCycleAnswer(cycle, LongCycleAnswer.include);
```

Regl ya da yanıt değişince ikisi de yeniden okunur. İki okuma arasında bir tarih değişirse eski döngünün yanıtı hiçbir döngüyle eşleşmez ve yok sayılır.

**Geliştirme cihazları.** Uygulama yayınlanmadığı için tablo geçiş kodu olmadan eklendi, şema sürümü 1'de kaldı. Bu tablodan önce oluşturulmuş günlük dosyasında tablo yoktur ve regl yazmak hata verir. Böyle bir cihazda uygulama verisi silinmelidir. Yayından sonra her şema değişikliği geçiş kodu ister.

**Gelecek tarihli regl.** Bugünden sonra başlayan regl yok sayılır. Henüz olmamış bir başlangıç ne uzunluk verir ne de aralığın başı olur. Kaydın kendisi değişmez.

**Durum.** Aralık başlamadı (ilk ve son gününe kaç gün var), bugün aralığın içinde, ya da aralık kaç gün önce bitti. Aralığın ilk ve son günü içeridedir. Bittikten sonraki ilk gün 1 sayılır.

Aralık başlamadıysa ekran iki sayıyı birlikte gösterir, tek sayı göstermez: "6 ile 13 gün sonra". Yalnızca "6 gün kaldı" tek bir tarih gibi okunur.

**Tahmin kapalı.** Ekranlar `predictIfEnabled` işlevini kullanır. `lib/` içinde motoru doğrudan çağıran kodu bir test bulur. Ayar kapalıyken motor çağrılmaz, sonuç `null` olur. Döngü günü (`cycleDay`) tahmin değildir ve kapalıyken de görünür.

## Regl günleri ve ara kanama

Reglleri gün kayıtları belirler. Kurallar `lib/domain/period_rules.dart` içindedir, kayıtların giriliş sırası sonucu değiştirmez.

- Hafif, Orta ve Yoğun kanama regl günüdür. Elle girilen gün de düzey yazılana kadar regl günüdür.
- İki regl günü arasında en çok bir kanamasız gün varsa ikisi aynı regldir. Yan yana iki kanamasız gün regli böler. Kayıt olmayan gün ile "yok" yazılan gün burada aynıdır.
- `Leke` regl başlatmaz. Başlamış regle en çok bir gün arayla katılır, onu uzatır ve iki regli birleştirebilir. Elle girilen günde öbür düzeyler gibi sayılır.

**Birleşme.** İki ayrı regl birleşecekse her zaman sorulur, notları olmasa da. Kural `joinedPeriods` içindedir, sonuç `ConfirmationNeeded.merged` olur.

- Günlükteki iki regl bir günle ya da `Leke` günleriyle birleşiyorsa sorulur.
- Yeni girilen regl günlükteki bir regle bağlanıyorsa sorulur. Tek bir günün kanaması, regle en çok bir boş gün arayla yazılıyorsa o regli uzatır ve sorulmaz. Daha uzaktan, yalnızca `Leke` günleri üzerinden bağlanıyorsa ayrı bir regldir ve sorulur. Bu durumda grupta tek regl vardır.
- Tek bir reglin `Leke` gününe doğru uzaması birleşme değildir.

**Ara kanama.** Kullanıcının regl saymadığı kanamadır. Bir eğilim ya da neden anlatmaz, yalnızca kullanıcının seçimini saklar. `DayLog.notPeriod` alanında, `day_logs.not_period` sütununda durur (0 ya da 1, varsayılan 0). 0, kararı kuralların verdiği anlamına gelir.

- Düzey olduğu gibi saklanır. Kurallar o günü "yok" gibi görür: regller, işaretli günlere "yok" yazılmış günlüğün reglleriyle aynıdır.
- İşaretli gün regl başlatmaz, bitirmez, uzatmaz ve iki regli birleştirmez. Bir reglin tarihleri arasında yalnızca ortadaki tek gün olarak kalabilir. Tek gün regli bölseydi kanamanın devamı yeni döngü başlangıcı sayılır ve aralık kayardı.
- `Leke` ile işaretli `Leke` aynı değildir. İlki başlamış regli uzatır, ikincisi uzatmaz.
- Kanama kaydı yoksa ya da "yok" ise işaret de yoktur. `DayLog` onu kendisi kaldırır, tablo da kabul etmez.
- İşaret konunca ya da kalkınca regller aynı işlemde yeniden kurulur. Bir reglin notu, `Tahmine katma` işareti ya da uzun döngü yanıtı kaybolacaksa veya iki regl birleşecekse önce onay istenir.
- Elle girilen ya da uzatılan regl, işaretli gün yüzünden kısalacak ya da bölünecekse onay istenir. Günler `ConfirmationNeeded.unflaggedDays` içindedir. Onaydan sonra yalnızca işaret kalkar, düzey kalır. Ortadaki tek işaretli gün için onay istenmez, işareti de kalır.
- Regl silinince ya da kısalınca işaretli günün kaydı değişmez.
- Motor yalnızca reglleri okur. Bu yüzden ara kanama döngü başlatmaz, uzun döngüyü bölmez ve aralığı değiştirmez.
- Kanama günü sayılırken ara kanama da `Leke` gibi sayılır.

**Ekranda kullanım.** `saveDayLog` günün bütün kaydını değiştirir. Yalnızca ağrıyı kaydetmek için yeni bir `DayLog` kuran ekran işareti düşürür, o gün de regl olabilir. Ekran saklanan kayıttan başlar ve `copyWith` kullanır:

```dart
// Ara kanama yazmak
await diary.saveDayLog(
  DayLog(day: day, bleeding: Bleeding.light, notPeriod: true),
);
// Okumak ve öbür değerleri koruyarak ağrıyı değiştirmek
final month = await diary.readMonth(day.year, day.month);
final log = month.dayLogs.where((l) => l.day == day).firstOrNull;
await diary.saveDayLog((log ?? DayLog(day: day)).copyWith(pain: () => 2));
```

`copyWith` içinde verilmeyen değer kalır, `() => null` değeri "kayıt yok" yapar.

**Geliştirme cihazları.** Sütun geçiş kodu olmadan eklendi, şema sürümü 1'de kaldı. Daha eski günlük dosyası olan cihazda uygulama verisi silinmelidir.

## Geriye dönük ölçüm

Veri gerçek kişilerden gelmez. Üç profil tohumlu bir üreteçle üretilir. Her reglin ilk gününde yalnızca o güne kadarki regllerle aralık kurulur, sonra sonraki reglin gerçek başlangıcına bakılır. Oranlar aralık verilen adımlara göredir. Genişlik ilk ve son gün dahil gün sayısıdır.

"Aralık bitti" durumu, aralığın son gününden sonra yeni regl başlamadan geçen tam günlerle sayılır. Regl aralık bittikten hemen sonraki gün başlarsa durum görülmemiş sayılır. Bu yüzden oranı "aralıktan sonra" oranından küçük olabilir.

Profillerde işaretli regl yoktur. Bu yüzden tablo `Tahmine katma` kuralını ölçmez: kural iki döngü yerine tek döngü çıkaracak biçimde değişince sayıların hiçbiri değişmedi.

Aşağıdaki bölümü `dart tool/prediction_backtest.dart` yazar. Elle değiştirilmez, `test/domain/prediction_backtest_test.dart` belgeyi çıktıyla karşılaştırır.

<!-- olcum:basla -->

Her profil 40 kişi, kişi başına 25 döngü, toplam 1000 adım.

| Profil | Üretim kuralı | Tohum |
| --- | --- | --- |
| Düzenli | ortalama 30, sapma 1,5 gün | 11 |
| Düzensiz | ortalama 38, sapma 7 gün; dört döngüden birine 0 ile 90 gün arası ek (`90 × u²`) | 22 |
| Uzayan | 30 günden başlar, her döngüde 1,2 gün uzar, sapma 2 gün | 33 |

| Profil | 90 günü aşan döngüler | Aralığa düştü | Aralıktan önce | Aralıktan sonra | Ortalama genişlik | Aralık verilen adım | Aralık verilemeyen adım |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Düzenli | yok | %72,4 | %15,1 | %12,5 | 3,6 gün | 880 | 120 |
| Düzensiz | 58 döngü, yanıtsız | %50,5 | %21,3 | %28,3 | 14,3 gün | 874 | 126 |
| Düzensiz | 58 döngü, yanıt "kat" | %52,3 | %23,1 | %24,7 | 19,6 gün | 880 | 120 |
| Uzayan | yok | %14,0 | %0,1 | %85,9 | 8,2 gün | 880 | 120 |

"Aralık bitti" durumu:

| Profil | 90 günü aşan döngüler | Durumun görüldüğü döngüler | Görülünce ortalama süre | Görülenlerde 7 günden uzun süren |
| --- | --- | --- | --- | --- |
| Düzenli | yok | %3,1 | 1,1 gün | %0,0 |
| Düzensiz | 58 döngü, yanıtsız | %26,4 | 23,5 gün | %63,6 |
| Düzensiz | 58 döngü, yanıt "kat" | %22,7 | 23,4 gün | %63,5 |
| Uzayan | yok | %74,2 | 3,0 gün | %0,8 |

<!-- olcum:bitti -->

## Sonuç nasıl okunur

- 20. ile 80. yüzdelik arası, geçmiş döngülerin kabaca beşte üçünü kapsar. Bu yüzden aralık bir söz değildir, ekrandaki metin de öyle olmalıdır.
- Düzenli profilde oranı yuvarlama ve en az 3 gün kuralı yükseltir.
- Düzensiz profilde aralık geniştir ve yine de döngülerin önemli bir bölümü dışarıda kalır. Uzun döngüleri katmak aralığı genişletir, oranı az değiştirir.
- Uzayan profilde aralık geriden gelir: son 12 döngünün çoğu bugünkünden kısadır. Sonraki regl çoğu zaman aralık bittikten sonra başlar. Kural bu eğilimi hesaba katmaz.
- Düzensiz profilde "aralık bitti" durumu haftalarca sürebilir. Uzayan profilde kısa sürer ama döngülerin çoğunda görülür. Bu durum olağan bir ekrandır, hata ya da uyarı ekranı değildir. Metin kaç gün önce bittiğini söyler, suçlamaz, korkutmaz ve neden aramaz. Geçen gün sayısı arttıkça ton değişmez.
- Oranlar bu üretilmiş profiller içindir. Gerçek kullanıcılar için ölçülmüş bir oran değildir ve uygulamada gösterilmez.
