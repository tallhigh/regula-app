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

**Belirti.** Belirti etiketi, tetikleyiciler dışındaki her etikettir (`isSymptomKey`). Kullanıcının kendi etiketi de belirti sayılır. Satırı olmayan belirti yalnızca iki durumda "yok" (0) sayılır:

- Kullanıcı o gün "belirti yok" dedi (`DayLog.noSymptoms`, `docs/labels.md`).
- O gün başka bir belirti etiketi kayıtlı.

Öbür günlerde belirti bilinmiyordur ve gün o belirtinin karşılaştırmalarına girmez. Yalnızca uyku, ruh hali ya da ağrı yazmak belirtiler hakkında bir şey söylemez. Yalnızca belirti etiketi olan gün, hızlı etiketle yazılmış olsa da hesaba girer.

**İlaç ve tetikleyici.** Ağrı, ruh hali ya da uykudan en az biri yazılmış gün **doldurulmuş** sayılır. Doldurulmuş günde satırı olmayan ilaç "alınmadı", satırı olmayan tetikleyici "yok" sayılır. Doldurulmamış günde ikisi de bilinmiyordur, o günkü kayıtları da hesaba girmez. RG-70 bunu değiştirmedi: "ilaç almadım" ya da "tetikleyici yok" diyen bir alan yoktur ve "belirti yok" seçimi bunları söylemez. Yalnızca yazılanlar alınsaydı "alınmadı" grubu boş kalır, ilaç hiç karşılaştırılamazdı.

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

Günlükler üretilmiştir. Süreler geliştirme bilgisayarındadır, telefonda ölçülmedi. Tablo RG-70 kurallarıyla ölçüldü, üretilen günlükte etiketsiz her dolu gün "belirti yok" seçilmiştir.

| Günlükler | Örüntü bulunan |
| --- | --- |
| İlişkisiz, günler birbirinden bağımsız, 200 (takımdaki test) | %2,0 |
| Aynısı, başka tohumlarla 2000 | %1,6 |
| Her gün öncekine 0,3 benzer, 400 | %4,3 |
| 0,5 benzer, 400 | %9,3 |
| 0,7 benzer, 400 | %30,5 |
| 0,9 benzer, 400 | %86,0 |

"Benzer", art arda iki günün değerleri arasındaki korelasyondur.

## Bilinen sınırlar

`İnsan kararı bekliyor` yazan maddelerde kural bilerek değiştirilmedi.

- **Birbirine benzeyen günler. İnsan kararı bekliyor.** Permütasyon testi günleri bağımsız sayar. Gerçek ağrı, uyku ve ruh hali günlerce sürebilir. O zaman ilişkisiz iki şey de örüntü gibi görünür. Bağımsız kontrol (RG-70 öncesi), ilişki içermeyen gerçekçi 180 günlük günlüklerin %69,5'inde örüntü buldu. Günler 14 günlük bloklar halinde dağıtılınca oran %27,5 oldu, yani blok tek başına yetmiyor. Yukarıdaki tablo daha yalın bir üreteçle ölçülmüştür.
- **"Alınmadı" yanlış olabilir. İnsan kararı bekliyor.** Yalnızca uykusunu yazan kişinin o günkü ilaçları "alınmadı", tetikleyicileri "yok" sayılır. Gerçekte bilinmiyordur. Belirtiler için bu RG-70 ile düzeldi.
- **Belirtili günler daha kolay girer.** Belirti yazmak tek dokunuştur, "belirti yok" ayrıca seçilir. Belirtisiz günü boş bırakan kişide "yok" günleri eksik kalır, ortalamalar yükselir.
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
