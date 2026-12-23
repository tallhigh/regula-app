# Etiketler

Hazır etiketlerin tamamı `lib/domain/label_catalog.dart` içindedir: anahtar, grup, tür, ekran sırası ve hangi konuda açık geldiği. Adları ARB dosyalarındadır (`labelCramps`, `labelGroupPain`). Anahtarı metne yalnızca `lib/features/labels/label_texts.dart` çevirir. Günlükte anahtar durur, ad durmaz.

## Türler

| Tür | Şiddet | Süre |
| --- | --- | --- |
| `presence` (var veya yok) | boş | boş |
| `severity` (şiddet) | zorunlu, 1 ile 3 | boş |
| `severityAndDuration` (şiddet ve süre) | zorunlu, 1 ile 3 | isteğe bağlı, en çok 1440 dakika |
| `duration` | boş | isteğe bağlı |

Süre `null` ise yazılmamıştır, sıfır değildir. `duration` türünü tasarım ve katalog kullanmaz.

Türe uymayan kayıt `invalidInput` hatası verir. Bu denetim `saveDayLabel` içindedir, SQLite kısıtı değildir. Yedekten geri yükleme bu yöntemi kullanmalı ya da `LabelKind.allows` ile denetlemelidir.

## Kataloğu değiştirmek

- Yeni etiket: `BuiltInLabel` değerini grubunun içine ekle, iki ARB dosyasına adını yaz, `test/domain/label_catalog_test.dart` listesine satır ekle.
- Var olan anahtar silinmez, adı ve türü değişmez. Eski kayıtlar ikisine de bağlıdır. Çevirisi ve grubu değişebilir.
- Sürümün tanımadığı bir anahtar günlükte kalırsa kayıtları silinmez. `labelText` onun için `null` döner, liste onu göstermez.

## Açık gelen etiketler

Karşılamada seçilen konular belirler. En çok 14 etiket açık gelir.

1. Her konunun önem sırasına dizilmiş bir listesi vardır (`TrackingTopic.defaults`).
2. Konular karşılama ekranındaki sırayla dolaşılır. Her konu sırası gelince listesinden henüz eklenmemiş ilk etiketi ekler.
3. 14 etiket olunca ya da listeler bitince durur.

Seçme sırası sonucu değiştirmez. Konu seçilmezse ya da yalnızca `İlaç ve takviye` seçilirse `Regl ve düzensiz döngü` listesi kullanılır. İlaçlar etiket değildir.

PCOS, PMDD, Endometriozis ve Migren konuları tek başına seçilince aynı adlı grubun tamamı açılır. Birden çok konuda 14 sınırı yüzünden grubun bir bölümü kapalı kalabilir.

## Günlüğe yazma

- `setUpLabels(konular)`: karşılama bitince, her günlük için bir kez. Kataloğun tamamını yazar, konuları `tracking_topics` ayarında saklar.
- `updateLabelCatalog()`: günlük her açıldığında. Yeni sürümle gelen etiketi kapalı ekler. Kullanıcının seçimine dokunmaz. Karşılama bitmediyse bir şey yapmaz.

İkisi de yinelenebilir. Sahte günlük ayrı bir veritabanıdır, onun için de `setUpLabels` çağrılmalıdır. Yoksa etiket listesi boş kalır ve iki günlük birbirinden ayırt edilir.

Kapatılan etiketin geçmiş kayıtları okunur, eski günde düzenlenebilir.

## Hızlı üç etiket

1. Bugün dahil son 30 günde kullanılan açık etiketler, en çok günde kullanılandan başlayarak. Eşitlikte ekran sırası geçerlidir: katalog sırası, sonra özel etiketler eklenme sırasıyla.
2. Üçten azsa konuların açık varsayılanları, yukarıdaki sırayla.
3. Varsayılanların hepsi kapalıysa öbür açık etiketler, ekran sırasıyla.

Kapalı etiket hiç çıkmaz. Gelecek tarihli kayıt sayılmaz. Üçten az açık etiket varsa liste kısa kalır.

## Özel etiket

- Baştaki ve sondaki boşluk silinir, aradaki boşluklar teke iner.
- Ad 1 ile 30 karakterdir (Unicode kod noktası). Etiket ekranındaki satıra yaklaşık bu kadar sığar.
- Başka bir özel etiketin ya da seçili dildeki bir hazır etiketin adı kullanılamaz. Kapalı etiketler de sayılır. Büyük ve küçük harf aynıdır, `I`, `ı`, `İ`, `i` hem Türkçe hem öbür dillerin kuralıyla karşılaştırılır.
- Dil sonradan değişince özel etiketin adı hazır bir etiketle aynı olabilir. İkisi ayrı kalır.
- Ekranlar `lib/features/labels` içindeki `addCustomLabel` ve `renameCustomLabel` işlevlerini çağırır. Sonuç bir türdür, metni ekran seçer.
- Sınıra yalnızca `addCustomLabel` bakar. Kapalı özel etiket de sayılır. Yetki düşünce var olanların hepsi çalışmaya devam eder.
- Yeni ad geçmiş günlerde de görünür.
- Silme ve sıra değiştirme tasarımda yoktur, yazılmadı.

> Karar bekliyor: silme olmadığı için ücretsiz planda üç özel etiketi dolduran kişi bir daha yenisini ekleyemez, yalnızca adını değiştirebilir.

Etiket adı sağlık verisidir. Loga, hata metnine ve `toString` çıktısına girmez.
