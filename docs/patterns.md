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

Sonuçlar ağrı (0 ile 5), ruh hali (1 ile 5) ve şiddeti olan her etikettir (0 ile 3). Yalnızca var ya da yok diye kaydedilen etiket sonuç olmaz, etken olur. Etiket kendisiyle karşılaştırılmaz. Her çift iki kez bakılır: aynı gün ve takvimdeki ertesi gün.

**Döngü günü.** Yalnızca kayıtlı regller kullanılır, döngü uzunluğu varsayılmaz.

- Reglin ilk ve son günü arasındaki her gün regl günüdür. Ara kanama kendi başına regl olmadığı için burada da sayılmaz.
- Reglden önceki 7 gün geriye doğru sayılır, çünkü düzensiz döngüde öne doğru sayılan gün numarası her döngüde başka bir yere düşer. 7 bir seçimdir (`daysBeforePeriod`).
- Son reglden sonraki günler hesaba girmez. Sonraki regl kaydedilmeden o günün regl öncesi olup olmadığı bilinmez. İlk reglden önceki günler de girmez.
- `Tahmine katma` işareti ve uzun döngü yanıtı burada etkisizdir, ikisi yalnızca tahmin içindir.

## Kayıt yok ile yok aynı değildir

Günlükte "kramp yok" ya da "ilaç alınmadı" diye bir kayıt bulunmaz, yalnızca satır yoktur. Sıfır şöyle çıkarılır:

- Ağrı, ruh hali ya da uykudan en az biri yazılmış gün **doldurulmuş** sayılır. Bu üç alan yalnızca kayıt ekranındadır, etiketler ve ilaçlar da aynı ekranda durur. Doldurulmuş günde satırı olmayan etiket "yok" (0), ilaç "alınmadı" sayılır.
- Kanama, not ya da hızlı etiket günü doldurmaz. Böyle bir gün hesaba hiç girmez, o günkü etiketler de girmez. Yalnızca var olanlar alınsaydı günler belirtiye göre seçilmiş olurdu.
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

**Aile.** Düzeltme, günlüğün yeterli günü olan bütün karşılaştırmaları üzerinde bir kez yapılır: bütün etkenler, bütün sonuçlar, iki gün. Her etkene ayrı aile kurulsaydı etken arttıkça yanlış bulma olasılığı da artardı. Aileden yalnızca değerler nasıl dağıtılırsa dağıtılsın 0,8 ya da 0,5 farkına ulaşamayacak çiftler çıkar. Bu denetim hangi değerin hangi grupta olduğuna bakmaz, bu yüzden testi bozmaz.

**Hız.** Dağıtım günleri tek tek karıştırmaz, grup ve değer sayılarını aynı olasılıkla doğrudan çeker (hipergeometrik). p'nin 0,05'i aşacağı kesinleşince test durur. İkisi de sonucu değiştirmez, testler bunu denetler.

## Çıktı

`Pattern`: etken, sonuç, `lag` (aynı gün ya da ertesi gün), `titleKey` (`patternSleepPain` gibi, 4 etken × 3 sonuç), grupların anahtarı, gün sayısı ve yuvarlanmamış ortalaması. Etiketin ve ilacın adı kimlikten bulunur. Örüntüler en büyük farktan küçüğe sıralıdır. Aynı çift iki `lag` için de dönebilir.

Sonuç sağlık verisidir: saklanmaz, loga yazılmaz. Yalnızca okuduğu günlüğe aittir.

**Ekran görevi için.** Hesap sürerken uygulama kilitlenebilir ya da başka bir günlük açılabilir. Hesap ayrı isolate'te biter ve sonucu yine gelir. Ekran, sonucu göstermeden önce oturumun hesabı başlatan oturum olduğunu denetler, değilse sonucu atar. Yoksa bir günlüğün örüntüsü öbüründe görünür (değişmez kural 7). Önceden gösterilen sonuç da kilitlenince bırakılır.

**Okuma ve kapanış.** `readPatternRecords` notları, etiket ve ilaç adlarını, dozu okumaz. Günlük okuma sürerken kapanırsa `close` çalışan sorgunun bitmesini bekler, okuma `DatabaseFailure` ile sonlanır. Okuma bittiyse hesap sürer ve sonuç döner, onu atmak ekranın işidir.

## Ölçümler

Günlükler üretilmiştir. Süreler geliştirme bilgisayarındadır, telefonda ölçülmedi.

| Günlükler | Örüntü bulunan |
| --- | --- |
| İlişkisiz, günler birbirinden bağımsız, 200 (takımdaki test) | %2,0 |
| Aynısı, başka tohumlarla 2000 | %1,6 |
| Her gün öncekine 0,3 benzer, 400 | %4,8 |
| 0,5 benzer, 400 | %9,3 |
| 0,7 benzer, 400 | %32,3 |
| 0,9 benzer, 400 | %87,8 |

"Benzer", art arda iki günün değerleri arasındaki korelasyondur.

## Bilinen sınırlar

`İnsan kararı bekliyor` yazan maddelerde kural bilerek değiştirilmedi.

- **Birbirine benzeyen günler. İnsan kararı bekliyor.** Permütasyon testi günleri bağımsız sayar. Gerçek ağrı, uyku ve ruh hali günlerce sürebilir. O zaman ilişkisiz iki şey de örüntü gibi görünür. Bağımsız kontrol, ilişki içermeyen gerçekçi 180 günlük günlüklerin %69,5'inde örüntü buldu. Günler 14 günlük bloklar halinde dağıtılınca oran %27,5 oldu, yani blok tek başına yetmiyor. Yukarıdaki tablo daha yalın bir üreteçle ölçülmüştür.
- **"Dolu gün" yanlış sıfır üretebilir. İnsan kararı bekliyor.** Yalnızca uykusunu yazıp belirtilere bakmayan kişinin o günkü bütün belirtileri 0, ilaçları "alınmadı" sayılır. Gerçekte bilinmiyordur. Bu, ortalamaları düşürür ve kayıt alışkanlığını örüntü gibi gösterebilir.
- **Uyku gününün anlamı tanımsız. İnsan kararı bekliyor.** Bir güne yazılan uykunun o güne uyanılan gece mi, o günün akşamı başlayan gece mi olduğu hiçbir yerde yazmaz. "Ertesi gün" karşılaştırmasının anlamı buna bağlıdır: ilkinde uykunun üzerinden bir gün geçmiştir, ikincisinde hemen sonraki gündür.
- **90 günden uzun döngü. İnsan kararı bekliyor.** Ortadaki günler de "arası" grubuna girer. Arada kaydı unutulmuş bir regl varsa onun günleri ve öncesindeki günler yanlış gruptadır.
- **Çok karşılaştırma. İnsan kararı bekliyor.** 2000 tekrarla en küçük p 1/2001'dir. Ailede 100'den çok karşılaştırma varsa tek başına duran bir örüntü, ne kadar belirgin olursa olsun düzeltmeden geçemez. Tasarımdaki uyku ve ağrı ilişkisi 180 günlük üretilmiş günlüklere konunca:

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
