# Örüntü motoru

| Dosya | İçerik |
| --- | --- |
| `lib/domain/patterns.dart` | Kurallar, gruplar, çıktı türleri, `findPatterns` |
| `lib/domain/pattern_statistics.dart` | Permütasyon testi ve Benjamini-Hochberg |
| `lib/services/patterns/pattern_service.dart` | `computePatterns`: okur, ayrı isolate'te hesaplar |

Motor saf işlevdir, ağ ve model kullanmaz. Aynı kayıtlar hep aynı sonucu verir. Çıktı bir eğilimdir, neden anlatmaz. Ekran metni de böyle olmalıdır.

## Etkenler ve sonuçlar

| Etken | Gruplar |
| --- | --- |
| Uyku | 6 saatten az; 6 ile 7,5 saat (iki uç dahil); 7,5 saatten fazla |
| Döngü günü | Regl günleri; reglden önceki son 7 gün; ikisinin arası |
| İlaç (her biri ayrı) | Alındı; alınmadı |
| Etiket (her biri ayrı) | Var; yok |

Sonuçlar ağrı (0 ile 5), ruh hali (1 ile 5) ve şiddeti olan her etikettir (0 ile 3). Yalnızca var ya da yok diye kaydedilen etiket sonuç olmaz, etken olur. Etiket kendisiyle karşılaştırılmaz. Uyku dışında her çifte iki kez bakılır: aynı gün ve takvimdeki ertesi gün.

**Döngü günü.** Yalnızca kayıtlı regller kullanılır, döngü uzunluğu varsayılmaz.

- Reglin ilk ve son günü arasındaki her gün regl günüdür. Ara kanama kendi başına regl olmadığı için burada da sayılmaz.
- Reglden önceki 7 gün geriye doğru sayılır, çünkü düzensiz döngüde öne doğru sayılan gün numarası her döngüde başka bir yere düşer. 7 bir seçimdir (`daysBeforePeriod`).
- Son reglden sonraki günler hesaba girmez. Sonraki regl kaydedilmeden o günün regl öncesi olup olmadığı bilinmez. İlk reglden önceki günler de girmez.
- `Tahmine katma` işareti ve uzun döngü yanıtı burada etkisizdir, ikisi yalnızca tahmin içindir.

**Uyku gecesi.** Bir güne yazılan uyku, o günün sabahında biten geceye aittir. 23 Aralık kaydındaki uyku, 22 Aralık'ı 23 Aralık'a bağlayan gecedir. "Gecenin ertesi günü" bu yüzden kaydın kendi günüdür: 23 Aralık uykusu 23 Aralık ağrısıyla karşılaştırılır. Uyku yalnızca böyle karşılaştırılır ve `PatternLag.nextDay` ile döner, `sameDay` yoktur. Bir gün sonraki kayıt (24 Aralık) geceden iki takvim günü sonradır, hesaba girmez. Öbür etkenlerde `sameDay` aynı kayıt, `nextDay` takvimdeki sonraki gündür.

## Kayıt yok ile yok aynı değildir

Ağrı, ruh hali ya da uykudan en az biri yazılmış gün **doldurulmuş** sayılır. Bu üç alan yalnızca kayıt ekranındadır, etiketler ve ilaçlar da aynı ekranda durur. Kanama, not ya da hızlı etiket günü doldurmaz.

| Gün | Satırı olmayan belirti | Satırı olmayan ilaç ya da tetikleyici |
| --- | --- | --- |
| Doldurulmuş | 0 | "Alınmadı", "yok" |
| Doldurulmamış, "belirti yok" seçilmiş (`DayLog.noSymptoms`, `docs/labels.md`) | 0 | Bilinmiyor |
| Öbür günler | Bilinmiyor | Bilinmiyor |

Belirti etiketi, grubu `trigger` olmayan her etikettir (`isSymptomGroup`), kullanıcının kendi etiketi de böyledir. Doldurulmamış günün etiket ve ilaç kayıtları da hesaba girmez. İlaç ve tetikleyici kuralını RG-70 değiştirmedi: "ilaç almadım" diyen bir alan yoktur, "belirti yok" seçimi de bunu söylemez.

**Kural geçicidir.** Kalıcısına RG-69'da insan karar verecek.

**Denenip bırakılan kural.** "Belirti yok" seçilmemişse 0, yalnızca o gün başka bir belirti yazılmışsa sayılıyordu. O zaman A'nın olmadığı günler B'nin olduğu günlerden seçilir ve ilgisiz iki belirti ters ilişkili görünür (aşağıda ölçüldü).

Her etken ve sonuç için:

- Etiket ya da ilaç ilk kaydından önce "yok" sayılmaz. Kapatılmışsa son kaydından sonra da sayılmaz. O günlerde ekranda olmayabilirdi.
- Uyku, ağrı ve ruh halinde `null` olan gün o karşılaştırmaya girmez.
- Bugünden sonraki kayıtlar okunmaz.

## Yeterli gün

En az 14 eşleşen gün ve her grupta en az 5 gün gerekir. Altındaysa `PatternProgress` döner:

- `matchedDays`: `8/14` içindeki 8. Bir grup küçük kaldıysa 14 ya da daha çok olabilir. Ekran o zaman `20/14` yazmamalı, eksik grubu `groupDays` ile anlatmalıdır.
- `missingDays`: yetebilecek en az gün sayısı.

Hiç eşleşen günü olmayan çift dönmez. Üç grubun her biri 5 gün ister: hiç 6 saatten az uyumayan kişide uyku karşılaştırılmaz.

## Örüntü sayılma

1. İki grubun ortalaması arasındaki en büyük fark ağrı ve ruh halinde en az 0,8, belirtide en az 0,5 puandır. Hesap tam sayıyla yapılır, tam 0,8 sayılır.
2. Permütasyon testi: günler gruplara 2000 kez rastgele dağıtılır, tohum sabittir. p = (1 + en az bu kadar ayrışan dağıtım) / 2001. Ayrışma, gruplar arası kareler toplamıdır. Böylece üç grup tek testle sınanır.
3. Benjamini-Hochberg düzeltmesinden sonra p 0,05'ten küçüktür.

**Aile.** Düzeltme, günlüğün yeterli günü olan bütün karşılaştırmaları üzerinde bir kez yapılır: bütün etkenler, bütün sonuçlar, bütün günler. Her etkene ayrı aile kurulsaydı etken arttıkça yanlış bulma olasılığı da artardı. Aileden yalnızca değerler nasıl dağıtılırsa dağıtılsın 0,8 ya da 0,5 farkına ulaşamayacak çiftler çıkar. Bu denetim hangi değerin hangi grupta olduğuna bakmaz, bu yüzden testi bozmaz.

**Hız.** Dağıtım günleri tek tek karıştırmaz, grup ve değer sayılarını aynı olasılıkla doğrudan çeker (hipergeometrik). p'nin 0,05'i aşacağı kesinleşince test durur. İkisi de sonucu değiştirmez, testler bunu denetler.

## Çıktı

`Pattern`: etken, sonuç, `lag` (aynı gün ya da ertesi gün, uykuda hep ertesi gün), `titleKey` (`patternSleepPain` gibi, 4 etken × 3 sonuç), grupların anahtarı, gün sayısı ve yuvarlanmamış ortalaması. Etiketin ve ilacın adı kimlikten bulunur. Örüntüler en büyük farktan küçüğe sıralıdır. Uyku dışında aynı çift iki `lag` için de dönebilir.

Sonuç sağlık verisidir: saklanmaz, loga yazılmaz. Yalnızca okuduğu günlüğe aittir.

**Ekran görevi için.** Hesap sürerken uygulama kilitlenebilir ya da başka bir günlük açılabilir. Hesap ayrı isolate'te biter ve sonucu yine gelir. Ekran, sonucu göstermeden önce oturumun hesabı başlatan oturum olduğunu denetler, değilse sonucu atar. Yoksa bir günlüğün örüntüsü öbüründe görünür (değişmez kural 7). Önceden gösterilen sonuç da kilitlenince bırakılır.

**Okuma ve kapanış.** `readPatternRecords` notları, etiket ve ilaç adlarını, dozu okumaz. Günlük okuma sürerken kapanırsa `close` çalışan sorgunun bitmesini bekler, okuma `DatabaseFailure` ile sonlanır. Okuma bittiyse hesap sürer ve sonuç döner, onu atmak ekranın işidir.

## Ölçümler

Günlükler üretilmiştir. Süreler geliştirme bilgisayarındadır, telefonda ölçülmedi. Tablolar RG-70 kurallarıyla ölçüldü.

| Günlükler | Örüntü bulunan |
| --- | --- |
| İlişkisiz, günler birbirinden bağımsız, 200 (takımdaki test) | %2,0 |
| Aynısı, başka tohumlarla 2000 | %1,6 |
| Her gün öncekine 0,3 benzer, 400 | %4,5 |
| 0,5 benzer, 400 | %9,3 |
| 0,7 benzer, 400 | %30,3 |
| 0,9 benzer, 400 | %86,0 |

"Benzer", art arda iki günün değerleri arasındaki korelasyondur.

İlgisiz belirtiler: 180 gün, her belirti her gün %30 olasılıkla, uyku ve ağrı yok, 200 günlük. Doldurulan günler rastgeledir. "Seçim", belirtisiz günlerin kaçında "belirti yok" dendiğidir. Sayılar örüntü bulunan günlük oranıdır.

| Belirti | Doldurulan gün | Seçim | Şimdiki kural | RG-70 öncesi | Bırakılan kural |
| --- | --- | --- | --- | --- | --- |
| 2 | Hiç | Hiç | %0 | %0 | %100 |
| 3 | Hiç | Yarısı | %0 | %0 | %14 |
| 3 | Hepsi | Hiç | %2 | %2 | %90,5 |
| 3 | Hepsi | Yarısı | %2 | %2 | %9,5 |
| 3 | Hepsi | Hepsi | %2 | %2 | %2 |
| 3 | %80 | Hepsi | %2,5 | %3 | %3 |
| 3 | Yarısı | Hiç | %3 | %3 | %90,5 |
| 3 | Yarısı | Yarısı | **%6** | %3 | %8,5 |
| 3 | Yarısı | Hepsi | **%14** | %3 | %2,5 |
| 3 | %20 | Hepsi | **%38,5** | %4 | %4,5 |

## Bilinen sınırlar

`İnsan kararı bekliyor` yazan maddelerde kural bilerek değiştirilmedi.

- **Birbirine benzeyen günler. İnsan kararı bekliyor.** Permütasyon testi günleri bağımsız sayar. Gerçek ağrı, uyku ve ruh hali günlerce sürebilir. O zaman ilişkisiz iki şey de örüntü gibi görünür. Bağımsız kontrol (RG-70 öncesi), ilişki içermeyen gerçekçi 180 günlük günlüklerin %69,5'inde örüntü buldu. Günler 14 günlük bloklar halinde dağıtılınca oran %27,5 oldu, yani blok tek başına yetmiyor. Yukarıdaki tablo daha yalın bir üreteçle ölçülmüştür.
- **"Dolu gün" yanlış sıfır üretebilir. İnsan kararı bekliyor (RG-69).** Yalnızca uykusunu yazıp belirtilere bakmayan kişinin o günkü bütün belirtileri 0, ilaçları "alınmadı" sayılır. Gerçekte bilinmiyordur.
- **"Belirti yok" doldurulmamış günde sahte örüntü üretebilir. İnsan kararı bekliyor (RG-69).** Doldurulmamış günlerden yalnızca belirtisiz olanlar hesaba girer, belirti yazılmış olanlar girmez. Eklenen günlerde bütün belirtiler birlikte 0'dır, bu yüzden ilgisiz belirtiler birlikte artıyor görünür. Yukarıdaki tabloda kalın satırlar budur.
- **90 günden uzun döngü. İnsan kararı bekliyor.** Ortadaki günler de "arası" grubuna girer. Arada kaydı unutulmuş bir regl varsa onun günleri ve öncesindeki günler yanlış gruptadır.
- **Çok karşılaştırma. İnsan kararı bekliyor.** 2000 tekrarla en küçük p 1/2001'dir. Ailede 100'den çok karşılaştırma varsa tek başına duran bir örüntü, ne kadar belirgin olursa olsun düzeltmeden geçemez. Aşağıdaki sayılar RG-70 öncesindendir, uyku o zaman iki kez karşılaştırılıyordu. Tasarımdaki uyku ve ağrı ilişkisi 180 günlük üretilmiş günlüklere konunca:

  | Belirti etiketi | Ortalama karşılaştırma | 2000 tekrar | 20 000 tekrar |
  | --- | --- | --- | --- |
  | 0 | 21 | 35/60 | 35/60 |
  | 2 | 53 | 32/60 | 38/60 |
  | 4 | 102 | 17/60 | 34/60 |
  | 6 | 166 | 1/60 | 27/60 |
  | 8 | 247 | 0/60 | 28/60 |
  | 12 | 453 | 0/60 | 25/60 |

  20 000 tekrarda bağımsız günlerde örüntü bulunan günlük oranı %3,1 olur, süre yaklaşık on katına çıkar.
- **Başka etkenler.** Etkenler ayrı ayrı sınanır. İki belirti yalnızca ikisi de regl günlerinde arttığı için birlikte görünebilir.
- **Yön.** Aynı gün karşılaştırması sıra göstermez. Ağrı olduğu için alınan ilaç, ağrılı günlerle birlikte görünür. Metin bunu ilacın sonucu gibi anlatmamalıdır.
