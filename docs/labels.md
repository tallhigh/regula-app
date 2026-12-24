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

## "Belirti yok"

`DayLog.noSymptoms`, sütunu `day_logs.no_symptoms`.

| Değer | Anlamı |
| --- | --- |
| `true` (1) | Kullanıcı o gün için "belirti yok" seçti |
| `null` | Dokunulmadı. Belirtiler hakkında bir şey bilinmiyor, etiket varsa etiket geçerlidir |

`false` yoktur. `DayLog` onu `null` yapar, tablo kısıtı reddeder. Seçimi kaldırmak `copyWith(noSymptoms: () => null)` ile yapılır. Seçim tek başına bir gün kaydıdır.

Bir günde hem bu seçim hem belirti etiketi olamaz. Belirtiyi etiketin grubu belirler: `trigger` dışındaki her grup belirtidir (`isSymptomGroup`), anahtara bakılmaz. Kullanıcının kendi etiketi şimdilik hep `custom` grubundadır, yani belirtidir. Etiket eklerken grup seçmek ayrı bir iştir, yazılmadı. `trigger` grubundaki etiket kimin olursa olsun tetikleyici sayılır. Tetikleyici ile seçim birlikte durabilir. Kuralı veritabanı yöntemleri korur, SQLite kısıtı değildir:

- `saveDayLabel` belirti yazınca seçimi `null` yapar. Günün öbür değerleri kalır. Etiketi kaldırmak seçimi kendiliğinden geri getirmez. Ama etiketten önce okunmuş eski bir `DayLog` kopyası etiket kaldırıldıktan sonra kaydedilirse seçim yeniden yazılır, çünkü veritabanı kopyanın eski olduğunu bilemez.
- `saveDayLog` belirti etiketi olan günde seçimi saklamaz, `null` yazar. Etiket silinmez, hata da dönmez. Böylece ekrandaki eski bir kopya kaydedilince kanama gibi değerler kaybolmaz.
- Yeni sürüm hazır bir tetikleyiciyi belirti grubuna taşırsa `updateLabelCatalog` o etiketin yazıldığı günlerde seçimi kaldırır. Kullanıcı etiketinin grubunu değiştiren bir yöntem yoktur, eklenirse aynısını yapmalıdır.

Kayıt ekranı (RG-17) etiketli günde "belirti yok" seçtirecekse önce etiketleri `removeDayLabel` ile kaldırmalı, sonra seçimi kaydetmelidir. Etiket ekledikten, kaldırdıktan ya da günü kaydettikten sonra elindeki `DayLog` kopyasını atıp günü yeniden okumalıdır, yoksa kaldırılmış bir seçimi geri yazar.

Yedek ve CSV bu alanı da taşımalıdır. Geri yükleme `saveDayLog` ve `saveDayLabel` kullanmalı ya da kuralı kendisi denetlemelidir.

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

## Konuları sonradan değiştirmek

`changeTrackingTopics(konular)` yeni seçimi saklar.

- Önceden seçili olmayan konunun varsayılan etiketlerinin hepsi açılır.
- 14 sınırı yalnızca ilk kurulum içindir, burada aşılabilir. Yoksa 14 etiketi açık olan kişi yeni konu seçince hiçbir şey görmezdi.
- Hiçbir etiket kapanmaz. Bırakılan konunun etiketleri ve bütün kayıtlar olduğu gibi kalır.
- Aynı seçimle yinelenen çağrı bir şey değiştirmez, elle kapatılan etiket kapalı kalır.
- Karşılama bitmediyse `setUpLabels` gibi davranır.

Bilinen sınır: etiketi kullanıcının mı kapattığı, yoksa hiç mi açılmadığı saklanmaz. Bu yüzden elle kapatılmış bir etiket, onu içeren yeni bir konu seçilince ya da konu bırakılıp yeniden seçilince açılır.

## Hızlı üç etiket

1. Bugün dahil son 30 günde kullanılan açık etiketler, en çok günde kullanılandan başlayarak. Eşitlikte ekran sırası geçerlidir: katalog sırası, sonra özel etiketler eklenme sırasıyla.
2. Üçten azsa konuların açık varsayılanları, yukarıdaki sırayla.
3. Varsayılanların hepsi kapalıysa öbür açık etiketler, ekran sırasıyla.

Kapalı etiket hiç çıkmaz. Gelecek tarihli kayıt sayılmaz. Üçten az açık etiket varsa liste kısa kalır.

## Özel etiket

- Baştaki ve sondaki boşluk silinir, aradaki boşluklar teke iner.
- Görünmeyen karakterler adın her yerinden silinir: kontrol, sıfır genişlikli ve yön değiştiren karakterler, boş çizilen harfler. Görünür bir şey kalmazsa ad boş sayılır.
- Birleştirici (U+200D) harf ya da emoji arasında kalır, çünkü emoji birleşimleri ve Hintçe onunla yazılır. Kelimenin kenarında silinir. Karşılaştırmada yok sayılır. Ayırıcı (U+200C) her yerde silinir, Farsça ve Hintçede bazı kelimelerin görünüşü bu yüzden biraz değişebilir.
- Ad 1 ile 30 karakterdir (Unicode kod noktası). Etiket ekranındaki satıra yaklaşık bu kadar sığar.
- Başka bir özel etiketin ya da uygulamanın herhangi bir dilindeki hazır etiketin adı kullanılamaz (`builtInLabelNames`). Yeni dil eklenince liste kendiliğinden büyür. Kapalı etiketler de sayılır. Büyük ve küçük harf aynıdır, `I`, `ı`, `İ`, `i` hem Türkçe hem öbür dillerin kuralıyla karşılaştırılır.
- Uygulama güncellenip yeni bir çeviri ya da hazır etiket gelirse eski bir özel etiketle aynı adı taşıyabilir. İkisi ayrı kalır.
- Ekranlar `lib/features/labels` içindeki `addCustomLabel` ve `renameCustomLabel` işlevlerini çağırır. Sonuç bir türdür, metni ekran seçer.
- Sınır, ad denetimi ve yazma tek işlemdedir. Aynı anda gelen çağrılar sınırı aşamaz, aynı adı iki kez yazamaz. Veritabanı yetkiyi bilmez, sınırı sayı olarak alır. Önce sınıra, sonra ada bakılır.
- Sınıra yalnızca `addCustomLabel` bakar. Kapalı özel etiket de sayılır. Yetki düşünce var olanların hepsi çalışmaya devam eder.
- Yeni ad geçmiş günlerde de görünür.
- Sınır günlük başına sayılır. Ekran yalnızca açık günlüğün etiketlerini okur, öteki günlüğün sayısı ya da sınır durumu hiçbir yerde görünmez.

Bilinen sınırlar, ikisi de testle sabittir:

- Birleşik ve ayrık yazılmış harfler (`é` ile `e` + U+0301) farklı ad sayılır. Dart'ta yerleşik Unicode normalleştirmesi yoktur, paket gerekir.
- 30 sınırı ekranda görünen karakteri değil kod noktasını sayar. Birleşik bir emoji birkaç karakter tutar. Görünen karakteri saymak `characters` paketini doğrudan bağımlılık yapmayı ister.

### Silme

`deleteCustomLabel` özel etiketi kayıtlarıyla birlikte, tek işlemde siler. Yetkiye bakmaz, silme her zaman serbesttir. Ücretsiz planda sınırda yer açılır.

- `recordedDays`, kullanıcının silinmesini kabul ettiği gün sayısıdır (`countLabelDays`). Etiket daha çok günde kayıtlıysa hiçbir şey yazılmaz, `LabelHasRecords` döner ve ekran yeni sayıyla bir kez daha sorar. Verilmezse 0 sayılır, yani kaydı olan etiket silinmez.
- Geri alma yoktur, soru bunu söyler.
- Hazır etiket silinmez. Hazır ya da var olmayan etiket için çağrı `invalidInput` hatasıdır.
- Aynı anda kayıt yazılırsa ikisinden yalnızca biri olur.

## Sıra

`arrangeLabels(ids)` bir grubun etiketlerini verilen sıraya dizer. Etiket grubundan çıkamaz, gruplar yer değiştirmez.

- Özel etiketlerin sırası yalnızca `position` sütunundadır.
- Hazır etiketlerin sırası ayrıca `label_order` ayarında anahtar olarak durur, çünkü katalog her açılışta yeniden yazılır. Sırası değiştirilmiş gruba yeni sürümle gelen etiket grubun sonuna eklenir.
- Hızlı etiketlerdeki eşitlik ve Örüntüler listesi bu sırayı kullanır. Kullanım sayısı önce gelir.

## Etiketler ekranı

Kod: `lib/features/labels`. Tasarım: `Labels`, `Dark-Labels`. Yol: `/labels`.

| Dosya | İçerik |
| --- | --- |
| `labels_screen.dart` | Okuma, yazma, sorular |
| `labels_view.dart` | Görünüm ve arama. Bir şey saklamaz ve yazmaz. |
| `label_form.dart` | Ekleme ve yeniden adlandırma penceresi |
| `add_custom_label.dart` | Yeni etiket ve sınır satırı. Yetkiyi bilen tek etiket dosyası. |

- **Anahtar:** hemen görünür, yazmalar sırayla yapılır. Yazılamazsa saklanan hal geri gelir ve `Kaydedilemedi` yazar. Kapatmak kayıt silmez.
- **Arama:** ekrandaki adın herhangi bir yerinde arar. Türkçe ve Azerbaycan dilinde `I` yalnızca `ı`, `İ` yalnızca `i` ile eşleşir. Öbür dillerde adın dili bilinmediği için iki kural birden geçerlidir. Ad çakışması denetimi her dilde iki kurala da bakar.
- **Düzenle:** ilk grubun yanındaki bağlantı anahtarların yerine yukarı, aşağı ve özel etiketlerde kalem düğmesi koyar. Tasarımda sıralama, yeniden adlandırma ve silme yolu yoktur. Arama sürerken taşıma düğmeleri görünmez.
- **Yeni etiket:** ad ve kayıt türü. Tür sonra değişmez, çünkü eski kayıtlar ona bağlıdır.
- **Silme sorusu:** kaç gündeki kaydın silineceğini söyler, önce `Gizle` önerir. `Gizle` etiketi kapatır. Zaten kapalı etikette `Gizle` çıkmaz.
- **Sınır:** ücretsiz planda satır altta durur. `+` düğmesi yer yoksa ekleme penceresi yerine `Sınırı kaldır` sorusunu açar. Abonelik bittiyse satır, var olan etiketlerin çalıştığını söyler.
- **Uzun ad:** satır kaydırılır, kesilmez. Ekrandan en çok 30 karakter girilir. Testler 40 karakterlik adı doğrudan günlüğe yazarak dener.

Etiket adı sağlık verisidir. Loga, hata metnine ve `toString` çıktısına girmez.
